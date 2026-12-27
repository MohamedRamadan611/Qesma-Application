package app.qesma.service;

import app.qesma.engine.ItemizedCalculator;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

/**
 * The create/preview-expense request body (spec 8.4). Wrapper types so a missing field is detected and reported
 * as a validation error rather than silently becoming 0. Bound directly from JSON; it has no fields a client
 * could use to set ids, owner, version or derived amounts.
 *
 * @param splitType            EQUAL, EXACT, ITEMIZED or SHARES
 * @param totalMinor           required for EQUAL/EXACT; for ITEMIZED optional (the engine computes it) and, when
 *                             given, must equal the computed total
 * @param participantMemberIds EQUAL only; null means "all current members" (resolved and stored explicitly)
 * @param shares               EXACT only
 * @param items                ITEMIZED only
 * @param service              ITEMIZED only; absent = no service charge
 * @param tax                  ITEMIZED only; absent = no tax
 * @param adjustmentMinor      ITEMIZED only; signed, absent = 0
 * @param category             optional expense category; absent = OTHER
 * @param paidFromPool         optional; true only when the group has a treasurer who is the single payer (BSA1)
 * @param discount             ITEMIZED only; absent = no discount (BSA2, A171)
 * @param deliveryMinor        ITEMIZED only; absent = no delivery (A180): outside discount, service and tax
 * @param shareParticipants    SHARES only (A185): units 1..100 per member, optional presence inside the period
 * @param periodFrom           SHARES only, optional (A186): inclusive, both bounds or neither, at most 366 days,
 *                             independent of {@code expenseDate}
 * @param periodTo             SHARES only, optional (A186)
 */
public record ExpenseCommand(String title, LocalDate expenseDate, String splitType, Long totalMinor,
                             List<PayerInput> payers, List<UUID> participantMemberIds, List<ShareInput> shares,
                             List<ItemInput> items, ServiceInput service, TaxInput tax, Long adjustmentMinor,
                             String category, Boolean paidFromPool, DiscountInput discount, Long deliveryMinor,
                             List<ShareParticipantInput> shareParticipants, LocalDate periodFrom, LocalDate periodTo) {

    /** Without the SHARES fields (BSA3). */
    public ExpenseCommand(String title, LocalDate expenseDate, String splitType, Long totalMinor,
                          List<PayerInput> payers, List<UUID> participantMemberIds, List<ShareInput> shares,
                          List<ItemInput> items, ServiceInput service, TaxInput tax, Long adjustmentMinor,
                          String category, Boolean paidFromPool, DiscountInput discount, Long deliveryMinor) {
        this(title, expenseDate, splitType, totalMinor, payers, participantMemberIds, shares, items, service, tax,
                adjustmentMinor, category, paidFromPool, discount, deliveryMinor, null, null, null);
    }

    /** Without the delivery charge. */
    public ExpenseCommand(String title, LocalDate expenseDate, String splitType, Long totalMinor,
                          List<PayerInput> payers, List<UUID> participantMemberIds, List<ShareInput> shares,
                          List<ItemInput> items, ServiceInput service, TaxInput tax, Long adjustmentMinor,
                          String category, Boolean paidFromPool, DiscountInput discount) {
        this(title, expenseDate, splitType, totalMinor, payers, participantMemberIds, shares, items, service, tax,
                adjustmentMinor, category, paidFromPool, discount, null);
    }

    /** Without the BSA2 discount. */
    public ExpenseCommand(String title, LocalDate expenseDate, String splitType, Long totalMinor,
                          List<PayerInput> payers, List<UUID> participantMemberIds, List<ShareInput> shares,
                          List<ItemInput> items, ServiceInput service, TaxInput tax, Long adjustmentMinor,
                          String category, Boolean paidFromPool) {
        this(title, expenseDate, splitType, totalMinor, payers, participantMemberIds, shares, items, service, tax,
                adjustmentMinor, category, paidFromPool, null);
    }

    /** Without category / paidFromPool (defaults OTHER and false). */
    public ExpenseCommand(String title, LocalDate expenseDate, String splitType, Long totalMinor,
                          List<PayerInput> payers, List<UUID> participantMemberIds, List<ShareInput> shares,
                          List<ItemInput> items, ServiceInput service, TaxInput tax, Long adjustmentMinor) {
        this(title, expenseDate, splitType, totalMinor, payers, participantMemberIds, shares, items, service, tax,
                adjustmentMinor, null, null);
    }

    /** EQUAL/EXACT shape (no itemized fields). */
    public ExpenseCommand(String title, LocalDate expenseDate, String splitType, Long totalMinor,
                          List<PayerInput> payers, List<UUID> participantMemberIds, List<ShareInput> shares) {
        this(title, expenseDate, splitType, totalMinor, payers, participantMemberIds, shares, null, null, null, null);
    }

    public record PayerInput(UUID memberId, Long amountMinor) {
    }

    public record ShareInput(UUID memberId, Long amountMinor) {
    }

    /**
     * One SHARES participant (A185-A186): {@code shareUnits} 1..100; {@code presentFrom}/{@code presentTo} only with a
     * period, each inside it, defaulting to the period bound.
     */
    public record ShareParticipantInput(UUID memberId, Integer shareUnits, LocalDate presentFrom, LocalDate presentTo) {
    }

    /**
     * One bill line: either legacy {@code amountMinor} (quantity 1) or {@code unitAmountMinor} with an optional
     * {@code quantity} 1..999 (default 1), never both (A172). {@code slicesPerUnit} (2..16) and {@code assigneeSlices}
     * are both set (split by slices) or both absent (split equally); the counts name exactly the assignees and add up
     * to {@code slicesPerUnit x quantity} (A212-A214).
     */
    public record ItemInput(String name, Long amountMinor, Long unitAmountMinor, Integer quantity,
                            List<UUID> assigneeMemberIds, Integer slicesPerUnit,
                            List<AssigneeSlicesInput> assigneeSlices) {

        /** Split equally. */
        public ItemInput(String name, Long amountMinor, Long unitAmountMinor, Integer quantity,
                         List<UUID> assigneeMemberIds) {
            this(name, amountMinor, unitAmountMinor, quantity, assigneeMemberIds, null, null);
        }

        /** Legacy line given by its amount. */
        public ItemInput(String name, Long amountMinor, List<UUID> assigneeMemberIds) {
            this(name, amountMinor, null, null, assigneeMemberIds);
        }

        /** The engine form of {@code assigneeSlices}; entries were null-checked by the validator. */
        List<ItemizedCalculator.AssigneeSlices> engineSlices() {
            return assigneeSlices == null ? null : assigneeSlices.stream()
                    .map(s -> new ItemizedCalculator.AssigneeSlices(s.memberId().toString(), s.slices())).toList();
        }
    }

    /** How many slices of the item one assignee had: a whole number, at least 1 (A212, A214). */
    public record AssigneeSlicesInput(UUID memberId, Integer slices) {
    }

    /** {@code bps} (0..10000) or {@code amountMinor} (>= 1), exactly one (A173). */
    public record ServiceInput(Integer bps, Long amountMinor) {

        public ServiceInput(Integer bps) {
            this(bps, null);
        }
    }

    /**
     * {@code bps} or {@code amountMinor}, exactly one (A173). {@code base} is SUBTOTAL or SUBTOTAL_PLUS_SERVICE; null
     * means SUBTOTAL_PLUS_SERVICE (Decision A1). In the amount form the base only sets the allocation weights.
     */
    public record TaxInput(Integer bps, Long amountMinor, String base) {

        public TaxInput(Integer bps, String base) {
            this(bps, null, base);
        }
    }

    /** One discount on the whole bill: {@code bps} (1..9999) or {@code amountMinor} (>= 1), exactly one (A171). */
    public record DiscountInput(Integer bps, Long amountMinor) {
    }
}
