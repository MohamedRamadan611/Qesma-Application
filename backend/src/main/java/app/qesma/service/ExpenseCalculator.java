package app.qesma.service;

import app.qesma.api.ApiException;
import app.qesma.api.ErrorCode;
import app.qesma.domain.Expense;
import app.qesma.domain.Member;
import app.qesma.engine.EngineErrorCode;
import app.qesma.engine.EngineException;
import app.qesma.engine.ItemizedCalculator;
import app.qesma.engine.Limits;
import app.qesma.engine.MemberRef;
import app.qesma.engine.Payer;
import app.qesma.engine.PayerValidator;
import app.qesma.engine.Share;
import app.qesma.engine.SharePeriod;
import app.qesma.engine.WeightedShare;
import app.qesma.engine.SplitCalculator;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;

/**
 * The single mapping + validation pipeline from a validated request to engine results. Create and preview both
 * go through {@link #compute}, so they cannot disagree on a number or a rule. No I/O, no persistence: every money
 * rule is delegated to the pure engine; this class only maps ids and engine errors.
 */
final class ExpenseCalculator {

    /**
     * Everything the engine decided about a request. Itemized fields are null for EQUAL/EXACT; for ITEMIZED a
     * charge whose two form fields ({@code *Bps}, {@code *AmountMinor}) are both null is off (its amount is then 0).
     */
    record Computation(String splitType, long totalMinor, Long subtotalMinor, Integer discountBps,
                       Long discountAmountMinor, long discountMinor, Integer serviceBps, Long serviceAmountMinor,
                       long serviceMinor, Integer taxBps, Long taxAmountMinor, String taxBase, long taxMinor,
                       long adjustmentMinor, List<ExpenseView.ShareView> shares, List<Payer> payers,
                       long deliveryMinor, java.time.LocalDate periodFrom, java.time.LocalDate periodTo) {

        /** Without the SHARES period. */
        Computation(String splitType, long totalMinor, Long subtotalMinor, Integer discountBps,
                    Long discountAmountMinor, long discountMinor, Integer serviceBps, Long serviceAmountMinor,
                    long serviceMinor, Integer taxBps, Long taxAmountMinor, String taxBase, long taxMinor,
                    long adjustmentMinor, List<ExpenseView.ShareView> shares, List<Payer> payers,
                    long deliveryMinor) {
            this(splitType, totalMinor, subtotalMinor, discountBps, discountAmountMinor, discountMinor, serviceBps,
                    serviceAmountMinor, serviceMinor, taxBps, taxAmountMinor, taxBase, taxMinor, adjustmentMinor,
                    shares, payers, deliveryMinor, null, null);
        }

        /** Without delivery (0). */
        Computation(String splitType, long totalMinor, Long subtotalMinor, Integer discountBps,
                    Long discountAmountMinor, long discountMinor, Integer serviceBps, Long serviceAmountMinor,
                    long serviceMinor, Integer taxBps, Long taxAmountMinor, String taxBase, long taxMinor,
                    long adjustmentMinor, List<ExpenseView.ShareView> shares, List<Payer> payers) {
            this(splitType, totalMinor, subtotalMinor, discountBps, discountAmountMinor, discountMinor, serviceBps,
                    serviceAmountMinor, serviceMinor, taxBps, taxAmountMinor, taxBase, taxMinor, adjustmentMinor,
                    shares, payers, 0);
        }

        boolean itemized() {
            return splitType.equals(Expense.ITEMIZED);
        }

        boolean hasDiscount() {
            return discountBps != null || discountAmountMinor != null;
        }

        boolean hasService() {
            return serviceBps != null || serviceAmountMinor != null;
        }

        boolean hasTax() {
            return taxBps != null || taxAmountMinor != null;
        }

        /** The stored charges of an ITEMIZED computation. */
        Expense.ItemizedCharges charges() {
            return new Expense.ItemizedCharges(subtotalMinor, discountBps, discountAmountMinor, discountMinor,
                    serviceBps, serviceAmountMinor, serviceMinor, taxBps, taxAmountMinor, taxBase, taxMinor,
                    adjustmentMinor, deliveryMinor);
        }
    }

    private ExpenseCalculator() {
    }

    /**
     * The members a new record may use: ACTIVE ones, plus LEFT ones the expense already contains ("kept", B12 A79).
     * {@code inactive} are the other LEFT members: known to the group but not usable, so {@code MEMBER_INACTIVE}.
     */
    private record Roster(Map<String, MemberRef> usable, java.util.Set<String> inactive) {
    }

    /** Create and preview: only ACTIVE members are usable. */
    static Computation compute(ExpenseValidator.Valid request, List<Member> members) {
        return compute(request, members, java.util.Set.of());
    }

    /**
     * Resolves the roster, runs the engine for the split type and returns the shares in member sort order. On update,
     * {@code keptMemberIds} are the members the stored expense already references: a LEFT one among them may stay,
     * but no LEFT member can be added.
     */
    static Computation compute(ExpenseValidator.Valid request, List<Member> members, java.util.Set<UUID> keptMemberIds) {
        Map<String, MemberRef> usable = new LinkedHashMap<>();
        java.util.Set<String> inactive = new java.util.HashSet<>();
        for (Member m : members) {
            boolean left = Member.STATUS_LEFT.equals(m.getStatus());
            if (left && !keptMemberIds.contains(m.getId())) {
                inactive.add(m.getId().toString());
            } else {
                usable.put(m.getId().toString(), new MemberRef(m.getId().toString(), m.getSortOrder()));
            }
        }
        Roster roster = new Roster(usable, inactive);
        List<Payer> payers = new ArrayList<>();
        for (ExpenseCommand.PayerInput p : request.payers()) {
            payers.add(new Payer(requireMember(roster, p.memberId()), p.amountMinor()));
        }
        try {
            Computation computed = switch (request.splitType()) {
                case Expense.EQUAL -> equal(request, roster, payers);
                case Expense.EXACT -> exact(request, roster, payers);
                case Expense.SHARES -> shares(request, roster, payers);
                default -> itemized(request, roster, payers);
            };
            // The engine computes an ITEMIZED total itself: it must respect the same cap as a stated one (CP2-001).
            if (!Limits.withinAmountLimit(computed.totalMinor())) {
                throw ApiException.validation("The bill total must be at most " + Limits.MAX_AMOUNT_MINOR);
            }
            return computed;
        } catch (EngineException e) {
            throw EngineErrors.toApi(e);
        }
    }

    /** Create: the payers must add up to the total, otherwise PAYERS_TOTAL_MISMATCH (or another 422). */
    static void requirePayersMatch(Computation c) {
        try {
            PayerValidator.validate(c.totalMinor(), c.payers());
        } catch (EngineException e) {
            throw EngineErrors.toApi(e);
        }
    }

    /** Preview: a mismatch (or no payers yet) is information for the UI, not an error. Other violations still fail. */
    static boolean payersMatch(Computation c) {
        if (c.payers().isEmpty()) {
            return false;
        }
        try {
            PayerValidator.validate(c.totalMinor(), c.payers());
            return true;
        } catch (EngineException e) {
            if (e.code() == EngineErrorCode.PAYERS_TOTAL_MISMATCH) {
                return false;
            }
            throw EngineErrors.toApi(e);
        }
    }

    private static Computation equal(ExpenseValidator.Valid request, Roster roster, List<Payer> payers) {
        List<MemberRef> participants = new ArrayList<>();
        if (request.participantMemberIds() == null) {
            participants.addAll(roster.usable().values());                       // "All": the usable members, a snapshot
        } else {
            for (UUID id : request.participantMemberIds()) {
                participants.add(roster.usable().get(requireMember(roster, id)));
            }
        }
        Map<String, Long> owed = SplitCalculator.equal(request.totalMinor(), participants);
        return plain(request, roster, owed, payers);
    }

    private static Computation exact(ExpenseValidator.Valid request, Roster roster, List<Payer> payers) {
        List<Share> shares = new ArrayList<>();
        for (ExpenseCommand.ShareInput s : request.shares()) {
            shares.add(new Share(requireMember(roster, s.memberId()), s.amountMinor()));
        }
        return plain(request, roster, SplitCalculator.exact(request.totalMinor(), shares), payers);
    }

    /** SHARES (A185-A186): members follow the EQUAL rules (usable roster); presence is already normalized. */
    private static Computation shares(ExpenseValidator.Valid request, Roster roster, List<Payer> payers) {
        List<WeightedShare> weighted = new ArrayList<>();
        Map<String, ExpenseCommand.ShareParticipantInput> byId = new LinkedHashMap<>();
        for (ExpenseCommand.ShareParticipantInput p : request.shareParticipants()) {
            String id = requireMember(roster, p.memberId());
            byId.put(id, p);
            weighted.add(new WeightedShare(id, roster.usable().get(id).sortOrder(), p.shareUnits(), p.presentFrom(),
                    p.presentTo()));
        }
        SharePeriod period = request.periodFrom() == null ? null
                : new SharePeriod(request.periodFrom(), request.periodTo());
        Map<String, Long> owed = SplitCalculator.shares(request.totalMinor(), weighted, period);
        List<ExpenseView.ShareView> shares = new ArrayList<>();
        owed.forEach((id, amount) -> {          // already in sortOrder order
            ExpenseCommand.ShareParticipantInput p = byId.get(id);
            shares.add(ExpenseView.ShareView.shares(UUID.fromString(id), amount, p.shareUnits(), p.presentFrom(),
                    p.presentTo()));
        });
        return new Computation(request.splitType(), request.totalMinor(), null, null, null, 0, null, null, 0, null,
                null, null, 0, 0, List.copyOf(shares), payers, 0, request.periodFrom(), request.periodTo());
    }

    private static Computation plain(ExpenseValidator.Valid request, Roster roster, Map<String, Long> owed,
                                     List<Payer> payers) {
        List<ExpenseView.ShareView> shares = owed.entrySet().stream()
                .sorted(Comparator.comparingInt(e -> roster.usable().get(e.getKey()).sortOrder()))
                .map(e -> new ExpenseView.ShareView(UUID.fromString(e.getKey()), e.getValue()))
                .toList();
        return new Computation(request.splitType(), request.totalMinor(), null, null, null, 0, null, null, 0, null,
                null, null, 0, 0, shares, payers);
    }

    private static Computation itemized(ExpenseValidator.Valid request, Roster roster, List<Payer> payers) {
        List<ItemizedCalculator.Item> items = new ArrayList<>();
        for (ExpenseCommand.ItemInput item : request.items()) {
            List<String> assignees = new ArrayList<>();
            for (UUID id : item.assigneeMemberIds()) {
                assignees.add(requireMember(roster, id));
            }
            items.add(ItemizedCalculator.Item.of(item.name(), null, item.unitAmountMinor() == null
                    ? item.amountMinor() : item.unitAmountMinor(), item.quantity(), assignees, item.slicesPerUnit(),
                    item.engineSlices()));
        }
        ItemizedCalculator.TaxSpec tax = !request.hasTax() ? null
                : new ItemizedCalculator.TaxSpec(spec(request.taxBps(), request.taxAmountMinor()),
                        ItemizedCalculator.TaxBase.valueOf(request.taxBase()));
        ItemizedCalculator.ItemizedResult r = ItemizedCalculator.calculate(new ItemizedCalculator.ItemizedInput(
                new ArrayList<>(roster.usable().values()), items,
                spec(request.discountBps(), request.discountAmountMinor()),
                spec(request.serviceBps(), request.serviceAmountMinor()), tax, request.adjustmentMinor(),
                request.deliveryMinor()));

        if (request.totalMinor() != 0 && request.totalMinor() != r.totalMinor()) {
            throw new ApiException(ErrorCode.SPLIT_TOTAL_MISMATCH, HttpStatus.UNPROCESSABLE_ENTITY,
                    "totalMinor does not match the computed bill total");
        }
        List<ExpenseView.ShareView> shares = r.members().stream()
                .map(m -> new ExpenseView.ShareView(UUID.fromString(m.memberId()), m.owedMinor(), m.itemsMinor(),
                        m.discountMinor(), m.serviceMinor(), m.taxMinor(), m.adjustmentMinor(), m.deliveryMinor()))
                .toList();
        return new Computation(Expense.ITEMIZED, r.totalMinor(), r.subtotalMinor(), request.discountBps(),
                request.discountAmountMinor(), r.discountMinor(), request.serviceBps(), request.serviceAmountMinor(),
                r.serviceMinor(), request.taxBps(), request.taxAmountMinor(), request.taxBase(), r.taxMinor(),
                r.adjustmentMinor(), shares, payers, r.deliveryMinor());
    }

    /** The validator already allowed at most one form; both null means the charge is off. */
    private static ItemizedCalculator.ChargeSpec spec(Integer bps, Long amountMinor) {
        return bps == null && amountMinor == null ? null : ItemizedCalculator.ChargeSpec.of(bps, amountMinor);
    }

    /** Spec 6 notes: every referenced member must belong to the expense's group. */
    private static String requireMember(Roster roster, UUID memberId) {
        String id = memberId.toString();
        if (roster.inactive().contains(id)) {
            throw MemberService.inactive();                                       // LEFT and not already in this expense
        }
        if (!roster.usable().containsKey(id)) {
            throw new ApiException(ErrorCode.MEMBER_NOT_IN_GROUP, HttpStatus.UNPROCESSABLE_ENTITY,
                    "A referenced member is not part of this group");
        }
        return id;
    }
}
