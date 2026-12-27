package app.qesma.service;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.stereotype.Component;

/**
 * Canonical hash of a create-expense request for idempotency (spec 8.3). Two requests that mean the same thing
 * hash the same: text is already trimmed/normalized, lists are sorted by member id, JSON keys have a fixed order.
 * The endpoint and group id are part of the input, so a key reused on another group or endpoint never matches.
 * An omitted participant list and an explicit one are different requests and hash differently.
 */
@Component
public class RequestHasher {

    private final ObjectMapper mapper;

    public RequestHasher(ObjectMapper mapper) {
        this.mapper = mapper;
    }

    String hash(String endpoint, UUID groupId, ExpenseValidator.Valid v) {
        Map<String, Object> canonical = new LinkedHashMap<>();
        canonical.put("endpoint", endpoint);
        canonical.put("groupId", groupId.toString());
        canonical.put("title", v.title());
        canonical.put("expenseDate", v.expenseDate().toString());
        canonical.put("splitType", v.splitType());
        canonical.put("totalMinor", v.totalMinor());
        // Only non-defaults are hashed, so a replay of a pre-BSA1 key keeps its hash.
        if (!ExpenseValidator.DEFAULT_CATEGORY.equals(v.category())) {
            canonical.put("category", v.category());
        }
        if (v.paidFromPool()) {
            canonical.put("paidFromPool", true);
        }
        canonical.put("payers", amounts(v.payers().stream()
                .map(p -> new Entry(p.memberId(), p.amountMinor())).toList()));
        canonical.put("participantMemberIds", v.participantMemberIds() == null ? null
                : v.participantMemberIds().stream().map(UUID::toString).sorted().toList());
        canonical.put("shares", v.shares() == null ? null : amounts(v.shares().stream()
                .map(s -> new Entry(s.memberId(), s.amountMinor())).toList()));
        if (v.items() != null) {
            // Item order is user-visible (it is stored), so it is part of the meaning; assignee order is not.
            // BSA2 (A175): amountMinor is the line amount, so {amountMinor: 500} and {unitAmountMinor: 500} are the
            // same request; quantity and the new charge forms are hashed only when not default, so a replay of a
            // pre-BSA2 key keeps its hash.
            canonical.put("items", v.items().stream().map(i -> {
                Map<String, Object> m = new LinkedHashMap<>();
                m.put("name", i.name());
                m.put("amountMinor", i.amountMinor());
                if (i.quantity() != null && i.quantity() != 1) {
                    m.put("quantity", i.quantity());
                }
                m.put("assigneeMemberIds", i.assigneeMemberIds().stream().map(UUID::toString).sorted().toList());
                // BSA5 (A212): hashed only when present, so a replay of a pre-BSA5 key keeps its hash; order is not meaning.
                if (i.assigneeSlices() != null) {
                    m.put("slicesPerUnit", i.slicesPerUnit());
                    m.put("assigneeSlices", i.assigneeSlices().stream()
                            .sorted(Comparator.comparing(s -> s.memberId().toString()))
                            .map(s -> {
                                Map<String, Object> e = new LinkedHashMap<>();
                                e.put("memberId", s.memberId().toString());
                                e.put("slices", s.slices());
                                return e;
                            }).toList());
                }
                return m;
            }).toList());
            canonical.put("serviceBps", v.serviceBps());
            canonical.put("taxBps", v.taxBps());
            canonical.put("taxBase", v.taxBase());
            canonical.put("adjustmentMinor", v.adjustmentMinor());
            putIfSet(canonical, "serviceAmountMinor", v.serviceAmountMinor());
            putIfSet(canonical, "taxAmountMinor", v.taxAmountMinor());
            putIfSet(canonical, "discountBps", v.discountBps());
            putIfSet(canonical, "discountAmountMinor", v.discountAmountMinor());
            // A180: hashed only when set, so a replay of a pre-delivery key keeps its hash.
            if (v.deliveryMinor() != 0) {
                canonical.put("deliveryMinor", v.deliveryMinor());
            }
        }
        if (v.shareParticipants() != null) {
            // A189 (BSA3): SHARES keys are added only when present, so a replay of a pre-BSA3 key keeps its hash.
            // Participant order is not meaning (the result is in sort order); presence is the normalized one, so an
            // omitted bound and the same date given explicitly are the same request.
            canonical.put("shareParticipants", v.shareParticipants().stream()
                    .sorted(Comparator.comparing(p -> p.memberId().toString()))
                    .map(p -> {
                        Map<String, Object> m = new LinkedHashMap<>();
                        m.put("memberId", p.memberId().toString());
                        m.put("shareUnits", p.shareUnits());
                        putIfSet(m, "presentFrom", p.presentFrom() == null ? null : p.presentFrom().toString());
                        putIfSet(m, "presentTo", p.presentTo() == null ? null : p.presentTo().toString());
                        return m;
                    }).toList());
        }
        putIfSet(canonical, "periodFrom", v.periodFrom() == null ? null : v.periodFrom().toString());
        putIfSet(canonical, "periodTo", v.periodTo() == null ? null : v.periodTo().toString());
        try {
            byte[] json = mapper.writeValueAsString(canonical).getBytes(StandardCharsets.UTF_8);
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(json));
        } catch (JsonProcessingException e) {
            throw new IllegalStateException("Could not canonicalize request", e);
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException("SHA-256 is required by the JVM specification", e);
        }
    }

    /** Canonical hash for other create endpoints: endpoint and group id first, then the already-normalized body. */
    String hash(String endpoint, UUID groupId, Map<String, Object> normalizedBody) {
        Map<String, Object> canonical = new LinkedHashMap<>();
        canonical.put("endpoint", endpoint);
        canonical.put("groupId", groupId.toString());
        canonical.putAll(normalizedBody);
        try {
            byte[] json = mapper.writeValueAsString(canonical).getBytes(StandardCharsets.UTF_8);
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(json));
        } catch (JsonProcessingException e) {
            throw new IllegalStateException("Could not canonicalize request", e);
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException("SHA-256 is required by the JVM specification", e);
        }
    }

    private record Entry(UUID memberId, long amountMinor) {
    }

    private static void putIfSet(Map<String, Object> canonical, String key, Object value) {
        if (value != null) {
            canonical.put(key, value);
        }
    }

    private static List<Map<String, Object>> amounts(List<Entry> entries) {
        List<Entry> sorted = new ArrayList<>(entries);
        sorted.sort(Comparator.comparing((Entry e) -> e.memberId().toString()).thenComparingLong(Entry::amountMinor));
        List<Map<String, Object>> out = new ArrayList<>();
        for (Entry e : sorted) {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("memberId", e.memberId().toString());
            m.put("amountMinor", e.amountMinor());
            out.add(m);
        }
        return out;
    }
}
