package app.qesma;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.http.HttpMethod.DELETE;
import static org.springframework.http.HttpMethod.GET;
import static org.springframework.http.HttpMethod.POST;

import com.fasterxml.jackson.databind.JsonNode;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MvcResult;

/**
 * ITEMIZED bills and the preview endpoint end to end on real PostgreSQL: spec vectors V5-V8 with the exact numbers
 * from spec section 10, preview == create, preview persists nothing, validation codes, replay, ownership isolation
 * and the schema constraints that tie charges and breakdowns together.
 */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles({"test", "fake-auth"})
class ItemizedExpensesIT extends AbstractApiIT {

    private static final String[] TABLES = {"expenses", "expense_payers", "expense_splits", "expense_items",
            "expense_item_assignees", "idempotency_keys"};

    /** [groupId, A, B, C] with A, B, C in sort order. */
    private List<String> abc(Session owner) throws Exception {
        String gid = createGroup(owner, "G " + UUID.randomUUID()).get("id").asText();
        return List.of(gid, member(owner, gid, "A").get("id").asText(), member(owner, gid, "B").get("id").asText(),
                member(owner, gid, "C").get("id").asText());
    }

    private static Map<String, Object> item(String name, long amount, String... assignees) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("name", name);
        m.put("amountMinor", amount);
        m.put("assigneeMemberIds", List.of(assignees));
        return m;
    }

    /** Pizza 200.00 (A,B), Pasta 150.00 (C), Drinks 90.00 (A,B,C): the items shared by V5-V8. */
    private static List<Map<String, Object>> restaurant(List<String> g) {
        return List.of(item("Pizza", 20000, g.get(1), g.get(2)), item("Pasta", 15000, g.get(3)),
                item("Drinks", 9000, g.get(1), g.get(2), g.get(3)));
    }

    private Map<String, Object> bill(List<Map<String, Object>> items, Integer serviceBps, Integer taxBps,
                                     String taxBase, Long adjustment, Object... payers) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("title", "Seafood dinner");
        body.put("expenseDate", "2026-10-18");
        body.put("splitType", "ITEMIZED");
        List<Map<String, Object>> list = new ArrayList<>();
        for (int i = 0; i + 1 < payers.length; i += 2) {
            list.add(Map.of("memberId", payers[i], "amountMinor", payers[i + 1]));
        }
        body.put("payers", list);
        body.put("items", items);
        if (serviceBps != null) {
            body.put("service", Map.of("bps", serviceBps));
        }
        if (taxBps != null) {
            Map<String, Object> tax = new LinkedHashMap<>();
            tax.put("bps", taxBps);
            if (taxBase != null) {
                tax.put("base", taxBase);
            }
            body.put("tax", tax);
        }
        if (adjustment != null) {
            body.put("adjustmentMinor", adjustment);
        }
        return body;
    }

    private static List<Long> owed(JsonNode shares) {
        List<Long> out = new ArrayList<>();
        shares.forEach(s -> out.add(s.get("owedMinor").asLong()));
        return out;
    }

    private JsonNode preview(Session as, String gid, Object body) throws Exception {
        MvcResult r = call(POST, "/api/v1/groups/" + gid + "/expenses/preview", as, body);
        assertThat(status(r)).as(r.getResponse().getContentAsString()).isEqualTo(200);
        return body(r);
    }

    private long rows(String table) {
        return jdbc.queryForObject("select count(*) from " + table, Long.class);
    }

    // ---- spec vectors V5-V8 through the API ---------------------------------------------------------------

    @Test
    void v5ServiceAndTaxOnSubtotalPlusServiceWithTheTieBreakToTheLowerSortOrder() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);

        JsonNode e = createExpense(ali, g.get(0),
                bill(restaurant(g), 1200, 1400, "SUBTOTAL_PLUS_SERVICE", 0L, g.get(1), 56179L));

        assertThat(owed(e.get("shares"))).containsExactly(16599L, 16598L, 22982L);   // A 165.99, B 165.98, C 229.82
        assertThat(e.get("totalMinor").asLong()).isEqualTo(56179);
        assertThat(e.get("splitType").asText()).isEqualTo("ITEMIZED");
        JsonNode charges = e.get("charges");
        assertThat(charges.get("subtotalMinor").asLong()).isEqualTo(44000);
        assertThat(charges.get("service").get("bps").asInt()).isEqualTo(1200);
        assertThat(charges.get("service").get("amountMinor").asLong()).isEqualTo(5280);
        assertThat(charges.get("tax").get("bps").asInt()).isEqualTo(1400);
        assertThat(charges.get("tax").get("base").asText()).isEqualTo("SUBTOTAL_PLUS_SERVICE");
        assertThat(charges.get("tax").get("amountMinor").asLong()).isEqualTo(6899);
        assertThat(charges.get("adjustmentMinor").asLong()).isZero();
        JsonNode a = e.get("shares").get(0);
        assertThat(a.get("itemsMinor").asLong()).isEqualTo(13000);
        assertThat(a.get("serviceMinor").asLong()).isEqualTo(1560);
        assertThat(a.get("taxMinor").asLong()).isEqualTo(2039);
        assertThat(a.get("adjustmentMinor").asLong()).isZero();
        assertThat(e.get("items")).hasSize(3);
        assertThat(e.get("items").get(0).get("name").asText()).isEqualTo("Pizza");
        assertThat(e.get("items").get(0).get("assigneeMemberIds")).hasSize(2);
        assertThat(e.get("items").get(2).get("assigneeMemberIds")).hasSize(3);
    }

    @Test
    void v6ServiceOnly() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        JsonNode e = createExpense(ali, g.get(0), bill(restaurant(g), 1200, null, null, null, g.get(1), 49280L));

        assertThat(owed(e.get("shares"))).containsExactly(14560L, 14560L, 20160L);
        assertThat(e.get("totalMinor").asLong()).isEqualTo(49280);
        assertThat(e.get("charges").get("tax").isNull()).isTrue();
        assertThat(e.get("charges").get("service").get("amountMinor").asLong()).isEqualTo(5280);
    }

    @Test
    void v7TaxOnlyOnSubtotal() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        JsonNode e = createExpense(ali, g.get(0), bill(restaurant(g), null, 1400, "SUBTOTAL", null, g.get(1), 50160L));

        assertThat(owed(e.get("shares"))).containsExactly(14820L, 14820L, 20520L);
        assertThat(e.get("totalMinor").asLong()).isEqualTo(50160);
        assertThat(e.get("charges").get("service").isNull()).isTrue();
        assertThat(e.get("charges").get("tax").get("amountMinor").asLong()).isEqualTo(6160);
    }

    @Test
    void v8NeitherServiceNorTax() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        JsonNode e = createExpense(ali, g.get(0), bill(restaurant(g), null, null, null, null, g.get(1), 44000L));

        assertThat(owed(e.get("shares"))).containsExactly(13000L, 13000L, 18000L);
        assertThat(e.get("totalMinor").asLong()).isEqualTo(44000);
        assertThat(e.get("charges").get("service").isNull()).isTrue();
        assertThat(e.get("charges").get("tax").isNull()).isTrue();
    }

    @Test
    void multiplePayersAndAPayerWhoIsNotAParticipantWork() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        String d = member(ali, g.get(0), "D").get("id").asText();          // pays, eats nothing
        JsonNode e = createExpense(ali, g.get(0),
                bill(restaurant(g), 1200, 1400, null, 0L, g.get(1), 30000L, d, 26179L));

        assertThat(e.get("payers")).hasSize(2);
        assertThat(e.get("shares")).hasSize(3);                               // D owes nothing and is not a participant
        assertThat(owed(e.get("shares"))).containsExactly(16599L, 16598L, 22982L);
    }

    @Test
    void aMemberWithNoItemsIsDroppedFromSplitsAndANegativeAdjustmentLowersTheTotal() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        List<Map<String, Object>> items = List.of(item("Pizza", 20000, g.get(1), g.get(2)));

        JsonNode e = createExpense(ali, g.get(0), bill(items, null, null, null, -100L, g.get(1), 19900L));

        assertThat(e.get("shares")).hasSize(2);
        assertThat(owed(e.get("shares"))).containsExactly(9950L, 9950L);
        assertThat(e.get("totalMinor").asLong()).isEqualTo(19900);
        assertThat(e.get("charges").get("adjustmentMinor").asLong()).isEqualTo(-100);
        assertThat(jdbc.queryForObject("select count(*) from expense_splits where expense_id = ?::uuid", Long.class,
                e.get("id").asText())).isEqualTo(2L);
    }

    @Test
    void getDetailAndListShowItemsAssigneesAndCharges() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        JsonNode created = createExpense(ali, g.get(0),
                bill(restaurant(g), 1200, 1400, null, 0L, g.get(1), 56179L));
        createExpense(ali, g.get(0), equalBody("Taxi", 3000, null, g.get(1), 3000L));
        String base = "/api/v1/groups/" + g.get(0) + "/expenses";

        JsonNode detail = body(call(GET, base + "/" + created.get("id").asText(), ali, null));
        assertThat(detail.get("items")).isEqualTo(created.get("items"));
        assertThat(detail.get("charges")).isEqualTo(created.get("charges"));
        assertThat(detail.get("shares")).isEqualTo(created.get("shares"));

        JsonNode page = body(call(GET, base + "?size=10", ali, null));
        assertThat(page.get("items")).hasSize(2);
        JsonNode itemized = null;
        JsonNode plain = null;
        for (JsonNode x : page.get("items")) {
            if (x.get("splitType").asText().equals("ITEMIZED")) {
                itemized = x;
            } else {
                plain = x;
            }
        }
        assertThat(itemized.get("items")).hasSize(3);
        assertThat(itemized.get("charges").get("tax").get("amountMinor").asLong()).isEqualTo(6899);
        assertThat(plain.get("items").isNull()).isTrue();
        assertThat(plain.get("charges").isNull()).isTrue();
        assertThat(plain.get("shares").get(0).get("itemsMinor").isNull()).isTrue();
    }

    // ---- preview ---------------------------------------------------------------------------------------

    @Test
    void previewAndCreateReturnTheSameBreakdownForAllThreeSplitTypes() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        List<Object> exactShares = List.of(g.get(1), 4000L, g.get(2), 6000L);
        List<Map<String, Object>> bodies = List.of(
                equalBody("Dinner", 10000, null, g.get(1), 10000L),
                exactBody("Taxi", 10000, exactShares, g.get(1), 10000L),
                bill(restaurant(g), 1200, 1400, null, -7L, g.get(1), 56172L));

        for (Map<String, Object> request : bodies) {
            JsonNode previewed = preview(ali, g.get(0), request);
            JsonNode created = createExpense(ali, g.get(0), request);
            assertThat(previewed.get("members")).as(request.get("splitType").toString()).isEqualTo(created.get("shares"));
            assertThat(previewed.get("totalMinor").asLong()).isEqualTo(created.get("totalMinor").asLong());
            assertThat(previewed.get("payersTotalMatches").asBoolean()).isTrue();
        }
    }

    @Test
    void previewOfAnItemizedBillReportsEveryTotal() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);

        JsonNode p = preview(ali, g.get(0), bill(restaurant(g), 1200, 1400, null, 0L, g.get(1), 56179L));

        assertThat(p.get("totalMinor").asLong()).isEqualTo(56179);
        assertThat(p.get("subtotalMinor").asLong()).isEqualTo(44000);
        assertThat(p.get("serviceMinor").asLong()).isEqualTo(5280);
        assertThat(p.get("taxMinor").asLong()).isEqualTo(6899);
        assertThat(p.get("adjustmentMinor").asLong()).isZero();
        assertThat(p.get("payersTotalMatches").asBoolean()).isTrue();
        assertThat(owed(p.get("members"))).containsExactly(16599L, 16598L, 22982L);
        assertThat(p.get("members").get(0).get("itemsMinor").asLong()).isEqualTo(13000);
    }

    @Test
    void previewFlagsAPayersMismatchAndAllowsNoPayersYetWhereCreateRejectsThem() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);

        JsonNode wrong = preview(ali, g.get(0), bill(restaurant(g), null, null, null, null, g.get(1), 43999L));
        assertThat(wrong.get("payersTotalMatches").asBoolean()).isFalse();
        assertThat(wrong.get("totalMinor").asLong()).isEqualTo(44000);

        Map<String, Object> noPayers = bill(restaurant(g), null, null, null, null);
        assertThat(preview(ali, g.get(0), noPayers).get("payersTotalMatches").asBoolean()).isFalse();

        MvcResult create = postExpense(ali, g.get(0), UUID.randomUUID().toString(),
                bill(restaurant(g), null, null, null, null, g.get(1), 43999L));
        assertThat(status(create)).isEqualTo(422);
        assertThat(code(create)).isEqualTo("PAYERS_TOTAL_MISMATCH");
        assertThat(status(postExpense(ali, g.get(0), UUID.randomUUID().toString(), noPayers))).isEqualTo(422);
        assertThat(countExpenses(g.get(0))).isZero();
    }

    @Test
    void previewPersistsNothingHoweverOftenItIsCalled() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        createExpense(ali, g.get(0), equalBody("Seed", 1000, null, g.get(1), 1000L)); // some data already present
        Map<String, Long> before = new LinkedHashMap<>();
        for (String t : TABLES) {
            before.put(t, rows(t));
        }
        List<Map<String, Object>> bodies = List.of(equalBody("E", 1000, null, g.get(1), 1000L),
                exactBody("X", 1000, List.of(g.get(1), 400L, g.get(2), 600L), g.get(1), 1000L),
                bill(restaurant(g), 1200, 1400, null, 0L, g.get(1), 56179L));

        for (int i = 0; i < 3; i++) {
            for (Map<String, Object> b : bodies) {
                preview(ali, g.get(0), b);
            }
        }
        // a rejected preview must not leave anything behind either
        assertThat(status(call(POST, "/api/v1/groups/" + g.get(0) + "/expenses/preview", ali,
                bill(List.of(), null, null, null, null)))).isEqualTo(422);

        for (String t : TABLES) {
            assertThat(rows(t)).as(t).isEqualTo(before.get(t));
        }
    }

    @Test
    void previewOnAnotherUsersGroupIsTheSame404AsAGroupThatDoesNotExist() throws Exception {
        Session ali = newUser();
        Session bob = newUser();
        List<String> g = abc(ali);
        Map<String, Object> body = bill(restaurant(g), 1200, 1400, null, 0L, g.get(1), 56179L);

        MvcResult foreign = call(POST, "/api/v1/groups/" + g.get(0) + "/expenses/preview", bob, body);
        MvcResult missing = call(POST, "/api/v1/groups/" + UUID.randomUUID() + "/expenses/preview", bob, body);

        assertThat(status(foreign)).isEqualTo(404);
        assertThat(problemWithoutRequestId(foreign)).isEqualTo(problemWithoutRequestId(missing));
        assertThat(status(call(POST, "/api/v1/groups/" + g.get(0) + "/expenses/preview", null, body))).isEqualTo(401);
    }

    @Test
    void createOnAnotherUsersGroupIsA404AndWritesNothing() throws Exception {
        Session ali = newUser();
        Session bob = newUser();
        List<String> g = abc(ali);

        MvcResult r = postExpense(bob, g.get(0), UUID.randomUUID().toString(),
                bill(restaurant(g), null, null, null, null, g.get(1), 44000L));

        assertThat(status(r)).isEqualTo(404);
        assertThat(countExpenses(g.get(0))).isZero();
    }

    // ---- validation ---------------------------------------------------------------------------------------

    private void assertCreateAndPreviewReject(Session as, String gid, Map<String, Object> body, int status, String code)
            throws Exception {
        MvcResult create = postExpense(as, gid, UUID.randomUUID().toString(), body);
        assertThat(status(create)).as("create " + body).isEqualTo(status);
        assertThat(code(create)).as("create " + body).isEqualTo(code);
        if (!code.equals("PAYERS_TOTAL_MISMATCH")) {          // preview reports payer mismatches as a flag instead
            MvcResult previewed = call(POST, "/api/v1/groups/" + gid + "/expenses/preview", as, body);
            assertThat(status(previewed)).as("preview " + body).isEqualTo(status);
            assertThat(code(previewed)).as("preview " + body).isEqualTo(code);
        }
        assertThat(countExpenses(gid)).as("nothing persisted for " + body).isZero();
    }

    @Test
    void invalidItemizedRequestsAreRejectedWithStableCodesByBothEndpoints() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        String gid = g.get(0);
        Object a = g.get(1);
        List<Map<String, Object>> ok = restaurant(g);

        assertCreateAndPreviewReject(ali, gid, bill(List.of(), null, null, null, null, a, 1L), 422, "VALIDATION_ERROR");
        assertCreateAndPreviewReject(ali, gid, bill(List.of(item("Pizza", 100)), null, null, null, null, a, 100L), 422,
                "VALIDATION_ERROR");                                                          // no assignee
        assertCreateAndPreviewReject(ali, gid, bill(List.of(item("Pizza", 0, g.get(1))), null, null, null, null, a, 1L),
                422, "VALIDATION_ERROR");
        assertCreateAndPreviewReject(ali, gid, bill(ok, 10001, null, null, null, a, 1L), 422, "VALIDATION_ERROR");
        assertCreateAndPreviewReject(ali, gid, bill(ok, -1, null, null, null, a, 1L), 422, "VALIDATION_ERROR");
        assertCreateAndPreviewReject(ali, gid, bill(ok, null, 10001, null, null, a, 1L), 422, "VALIDATION_ERROR");
        assertCreateAndPreviewReject(ali, gid, bill(ok, null, 1400, "TOTAL", null, a, 1L), 422, "VALIDATION_ERROR");
        assertCreateAndPreviewReject(ali, gid, bill(List.of(item("Pizza", 100, g.get(1), g.get(1))), null, null, null,
                null, a, 100L), 422, "VALIDATION_ERROR");                                      // duplicate assignee
        assertCreateAndPreviewReject(ali, gid, bill(List.of(item("Pizza", 100, g.get(1))), null, null, null, -100L, a,
                1L), 422, "VALIDATION_ERROR");                                                // total would be 0
        assertCreateAndPreviewReject(ali, gid, bill(List.of(item("Pizza", 100, UUID.randomUUID().toString())), null,
                null, null, null, a, 100L), 422, "MEMBER_NOT_IN_GROUP");
        assertCreateAndPreviewReject(ali, gid, bill(ok, null, null, null, null, UUID.randomUUID().toString(), 44000L),
                422, "MEMBER_NOT_IN_GROUP");
        assertCreateAndPreviewReject(ali, gid, bill(ok, null, null, null, null, a, 43999L), 422, "PAYERS_TOTAL_MISMATCH");
        Map<String, Object> wrongTotal = bill(ok, null, null, null, null, a, 44000L);
        wrongTotal.put("totalMinor", 44001L);
        assertCreateAndPreviewReject(ali, gid, wrongTotal, 422, "SPLIT_TOTAL_MISMATCH");
        Map<String, Object> itemsOnEqual = equalBody("E", 100, null, a, 100L);
        itemsOnEqual.put("items", ok);
        assertCreateAndPreviewReject(ali, gid, itemsOnEqual, 422, "VALIDATION_ERROR");
    }

    @Test
    void aStatedTotalThatMatchesTheComputedOneIsAccepted() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        Map<String, Object> body = bill(restaurant(g), 1200, 1400, null, 0L, g.get(1), 56179L);
        body.put("totalMinor", 56179L);
        assertThat(createExpense(ali, g.get(0), body).get("totalMinor").asLong()).isEqualTo(56179);
    }

    @Test
    void aBillWithMoreThanOneHundredItemsIsRejected() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        List<Map<String, Object>> many = new ArrayList<>();
        for (int i = 0; i < 101; i++) {
            many.add(item("i" + i, 100, g.get(1)));
        }
        assertCreateAndPreviewReject(ali, g.get(0), bill(many, null, null, null, null, g.get(1), 10100L), 422,
                "VALIDATION_ERROR");
    }

    // ---- idempotency and concurrency ---------------------------------------------------------------------

    @Test
    void replayingAnItemizedCreateReturnsTheSameBodyAndStoresOneSetOfRows() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        String key = UUID.randomUUID().toString();
        Map<String, Object> body = bill(restaurant(g), 1200, 1400, null, 0L, g.get(1), 56179L);

        MvcResult first = postExpense(ali, g.get(0), key, body);
        MvcResult second = postExpense(ali, g.get(0), key, body);

        assertThat(status(first)).isEqualTo(201);
        assertThat(status(second)).isEqualTo(201);
        assertThat(second.getResponse().getHeader("Idempotency-Replayed")).isEqualTo("true");
        assertThat(body(second)).isEqualTo(body(first));          // jsonb: same content, not necessarily same bytes
        String eid = body(first).get("id").asText();
        assertThat(jdbc.queryForObject("select count(*) from expense_items where expense_id = ?::uuid", Long.class, eid))
                .isEqualTo(3L);
        assertThat(jdbc.queryForObject("""
                select count(*) from expense_item_assignees a join expense_items i on i.id = a.item_id
                where i.expense_id = ?::uuid""", Long.class, eid)).isEqualTo(6L);

        Map<String, Object> changed = bill(restaurant(g), 1200, 1500, null, 0L, g.get(1), 56179L);
        assertThat(code(postExpense(ali, g.get(0), key, changed))).isEqualTo("IDEMPOTENCY_KEY_REUSED");
    }

    @Test
    void parallelRetriesOfOneItemizedCreateProduceExactlyOneBill() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        String key = UUID.randomUUID().toString();
        Map<String, Object> body = bill(restaurant(g), 1200, 1400, null, 0L, g.get(1), 56179L);
        ExecutorService pool = Executors.newFixedThreadPool(10);
        CountDownLatch go = new CountDownLatch(1);
        try {
            List<Future<Integer>> results = new ArrayList<>();
            for (int i = 0; i < 10; i++) {
                results.add(pool.submit(() -> {
                    go.await();
                    return status(postExpense(ali, g.get(0), key, body));
                }));
            }
            go.countDown();
            for (Future<Integer> f : results) {
                assertThat(f.get()).isEqualTo(201);
            }
        } finally {
            pool.shutdownNow();
        }
        assertThat(countExpenses(g.get(0))).isEqualTo(1);
        assertThat(jdbc.queryForObject("""
                select count(*) from expense_items i join expenses e on e.id = i.expense_id
                where e.group_id = ?::uuid""", Long.class, g.get(0))).isEqualTo(3L);
    }

    // ---- delete rules ---------------------------------------------------------------------------------------

    @Test
    void anItemAssigneeWhoOwesNothingStillCannotBeDeleted() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        // 1 piaster between A and B: A owes 1, B owes 0 and is dropped from the splits, but stays an assignee.
        JsonNode e = createExpense(ali, g.get(0),
                bill(List.of(item("Mint", 1, g.get(1), g.get(2))), null, null, null, null, g.get(1), 1L));
        assertThat(e.get("shares")).hasSize(1);

        MvcResult blocked = call(DELETE, "/api/v1/groups/" + g.get(0) + "/members/" + g.get(2), ali, null);

        assertThat(status(blocked)).isEqualTo(409);
        assertThat(code(blocked)).isEqualTo("MEMBER_HAS_TRANSACTIONS");
        assertThat(status(call(DELETE, "/api/v1/groups/" + g.get(0) + "/members/" + g.get(3), ali, null)))
                .isEqualTo(204);                                                             // C is unused
    }

    // ---- schema constraints ------------------------------------------------------------------------------------

    private void insertExpense(String id, String groupId, String userId, String type, long total, Long subtotal,
                               Long service, Long tax, Long adjustment, Integer serviceBps, Integer taxBps, String base) {
        // BSA2 (V21): an ITEMIZED row also carries its discount total (0 here: no discount).
        Long discount = "ITEMIZED".equals(type) && subtotal != null ? 0L : null;
        // A180 (V22): and its delivery total (0 here: no delivery).
        Long delivery = discount;
        jdbc.update("""
                insert into expenses (id, group_id, title, split_type, total_minor, expense_date, subtotal_minor,
                    service_bps, service_minor, tax_bps, tax_minor, tax_base, adjustment_minor, discount_minor,
                    delivery_minor, created_by_user_id)
                values (?::uuid, ?::uuid, 't', ?, ?, date '2026-10-18', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?::uuid)""",
                id, groupId, type, total, subtotal, serviceBps, service, taxBps, tax, base, adjustment, discount,
                delivery, userId);
    }

    @Test
    void theDatabaseRejectsItemizedExpensesWhoseChargesDoNotAddUp() throws Exception {
        Session ali = newUser();
        String gid = createGroup(ali, "Schema").get("id").asText();
        String user = ali.userId().toString();

        // control: a consistent ITEMIZED row is accepted
        insertExpense(UUID.randomUUID().toString(), gid, user, "ITEMIZED", 561, 440L, 52L, 69L, 0L, 1200, 1400,
                "SUBTOTAL_PLUS_SERVICE");
        // total != subtotal + service + tax + adjustment
        assertThatThrownBy(() -> insertExpense(UUID.randomUUID().toString(), gid, user, "ITEMIZED", 999, 440L, 52L,
                69L, 0L, 1200, 1400, "SUBTOTAL_PLUS_SERVICE")).isInstanceOf(DataIntegrityViolationException.class);
        // an ITEMIZED row must carry its charges
        assertThatThrownBy(() -> insertExpense(UUID.randomUUID().toString(), gid, user, "ITEMIZED", 440, null, null,
                null, null, null, null, null)).isInstanceOf(DataIntegrityViolationException.class);
        // service amount without a service rate; tax rate without a base
        assertThatThrownBy(() -> insertExpense(UUID.randomUUID().toString(), gid, user, "ITEMIZED", 492, 440L, 52L,
                0L, 0L, null, null, null)).isInstanceOf(DataIntegrityViolationException.class);
        assertThatThrownBy(() -> insertExpense(UUID.randomUUID().toString(), gid, user, "ITEMIZED", 501, 440L, 0L,
                61L, 0L, null, 1400, null)).isInstanceOf(DataIntegrityViolationException.class);
        // itemized columns on an EQUAL expense
        assertThatThrownBy(() -> insertExpense(UUID.randomUUID().toString(), gid, user, "EQUAL", 440, 440L, null,
                null, null, null, null, null)).isInstanceOf(DataIntegrityViolationException.class);
    }

    @Test
    void theDatabaseRejectsSplitBreakdownsThatDoNotExplainTheOwedAmountAndBadItems() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        JsonNode e = createExpense(ali, g.get(0), bill(restaurant(g), null, null, null, null, g.get(1), 44000L));
        String eid = e.get("id").asText();

        // all four breakdown columns or none; and they must add up to owed
        assertThatThrownBy(() -> jdbc.update("""
                update expense_splits set items_minor = 1 where expense_id = ?::uuid and member_id = ?::uuid""",
                eid, g.get(1))).isInstanceOf(DataIntegrityViolationException.class);
        assertThatThrownBy(() -> jdbc.update("""
                update expense_splits set items_minor = items_minor + 1 where expense_id = ?::uuid and member_id = ?::uuid""",
                eid, g.get(1))).isInstanceOf(DataIntegrityViolationException.class);

        assertThatThrownBy(() -> jdbc.update("""
                insert into expense_items (id, expense_id, name, amount_minor, unit_amount_minor, sort_order)
                values (?::uuid, ?::uuid, 'zero', 0, 0, 9)""", UUID.randomUUID().toString(), eid))
                .isInstanceOf(DataIntegrityViolationException.class);
        assertThatThrownBy(() -> jdbc.update("""
                insert into expense_items (id, expense_id, name, amount_minor, unit_amount_minor, sort_order)
                values (?::uuid, ?::uuid, '  ', 5, 5, 9)""", UUID.randomUUID().toString(), eid))
                .isInstanceOf(DataIntegrityViolationException.class);
        assertThatThrownBy(() -> jdbc.update("""
                insert into expense_items (id, expense_id, name, amount_minor, unit_amount_minor, sort_order)
                values (?::uuid, ?::uuid, 'dup order', 5, 5, 0)""", UUID.randomUUID().toString(), eid))
                .isInstanceOf(DataIntegrityViolationException.class);
        // BSA2: quantity 1..999 and amount = quantity x unit
        assertThatThrownBy(() -> jdbc.update("""
                insert into expense_items (id, expense_id, name, quantity, amount_minor, unit_amount_minor, sort_order)
                values (?::uuid, ?::uuid, 'many', 1000, 1000, 1, 9)""", UUID.randomUUID().toString(), eid))
                .isInstanceOf(DataIntegrityViolationException.class);
        assertThatThrownBy(() -> jdbc.update("""
                insert into expense_items (id, expense_id, name, quantity, amount_minor, unit_amount_minor, sort_order)
                values (?::uuid, ?::uuid, 'wrong line', 3, 100, 30, 9)""", UUID.randomUUID().toString(), eid))
                .isInstanceOf(DataIntegrityViolationException.class);
        // the discount part is all-or-nothing with the breakdown and never more than the items
        assertThatThrownBy(() -> jdbc.update("""
                update expense_splits set discount_minor = null where expense_id = ?::uuid and member_id = ?::uuid""",
                eid, g.get(1))).isInstanceOf(DataIntegrityViolationException.class);
    }

    @Test
    void theDatabaseRejectsBadDiscountsAndChargesInBothForms() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        JsonNode e = createExpense(ali, g.get(0), v2Bill(restaurant(g), Map.of("amountMinor", 5000), null, null, null,
                g.get(1), 39000L));
        String eid = e.get("id").asText();
        // control: the stored row matches V10
        assertThat(jdbc.queryForMap("select discount_amount_minor, discount_minor, total_minor from expenses where id = ?::uuid",
                eid)).containsEntry("discount_amount_minor", 5000L).containsEntry("discount_minor", 5000L)
                .containsEntry("total_minor", 39000L);

        assertThatThrownBy(() -> jdbc.update("update expenses set discount_bps = 1000 where id = ?::uuid", eid))
                .as("discount in both forms").isInstanceOf(DataIntegrityViolationException.class);
        assertThatThrownBy(() -> jdbc.update(
                "update expenses set discount_amount_minor = 44000, discount_minor = 44000, total_minor = 0 where id = ?::uuid",
                eid)).as("discount equal to the subtotal").isInstanceOf(DataIntegrityViolationException.class);
        assertThatThrownBy(() -> jdbc.update(
                "update expenses set discount_amount_minor = 4000 where id = ?::uuid", eid))
                .as("an amount-form discount is exactly its amount").isInstanceOf(DataIntegrityViolationException.class);
        assertThatThrownBy(() -> jdbc.update("update expenses set tax_amount_minor = 1 where id = ?::uuid", eid))
                .as("a tax amount needs a base and must equal tax_minor").isInstanceOf(DataIntegrityViolationException.class);
        assertThatThrownBy(() -> jdbc.update("update expenses set discount_bps = 0 where id = ?::uuid", eid))
                .as("discount bps 1..9999").isInstanceOf(DataIntegrityViolationException.class);
    }

    // ---- BSA2: discount, quantity, service/tax as amounts (STANDALONE_SPEC 18, A171-A177) ----------------------

    private static Map<String, Object> unitItem(String name, long unit, Integer quantity, String... assignees) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("name", name);
        m.put("unitAmountMinor", unit);
        if (quantity != null) {
            m.put("quantity", quantity);
        }
        m.put("assigneeMemberIds", List.of(assignees));
        return m;
    }

    /** A bill whose charges are given as raw JSON objects (discount, service, tax), any of them null = absent. */
    private Map<String, Object> v2Bill(List<Map<String, Object>> items, Map<String, Object> discount,
                                       Map<String, Object> service, Map<String, Object> tax, Long adjustment,
                                       Object... payers) {
        Map<String, Object> body = bill(items, null, null, null, adjustment, payers);
        if (discount != null) {
            body.put("discount", discount);
        }
        if (service != null) {
            body.put("service", service);
        }
        if (tax != null) {
            body.put("tax", tax);
        }
        return body;
    }

    private static List<Long> longs(JsonNode shares, String field) {
        List<Long> out = new ArrayList<>();
        shares.forEach(s -> out.add(s.get(field).asLong()));
        return out;
    }

    @Test
    void v9DiscountPercentThenServiceAndTaxThroughTheApi() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        Map<String, Object> body = v2Bill(restaurant(g), Map.of("bps", 1000), Map.of("bps", 1200),
                Map.of("bps", 1400, "base", "SUBTOTAL_PLUS_SERVICE"), 0L, g.get(1), 50561L);

        JsonNode e = createExpense(ali, g.get(0), body);

        assertThat(owed(e.get("shares"))).containsExactly(14939L, 14938L, 20684L);
        assertThat(longs(e.get("shares"), "discountMinor")).containsExactly(1300L, 1300L, 1800L);
        assertThat(e.get("totalMinor").asLong()).isEqualTo(50561);
        JsonNode charges = e.get("charges");
        assertThat(charges.get("subtotalMinor").asLong()).isEqualTo(44000);
        assertThat(charges.get("discount").get("bps").asInt()).isEqualTo(1000);
        assertThat(charges.get("discount").get("amountMinor").asLong()).isEqualTo(4400);
        assertThat(charges.get("service").get("amountMinor").asLong()).isEqualTo(4752);
        assertThat(charges.get("tax").get("amountMinor").asLong()).isEqualTo(6209);
        assertThat(e.get("items").get(0).get("quantity").asInt()).isEqualTo(1);
        assertThat(e.get("items").get(0).get("unitAmountMinor").asLong()).isEqualTo(20000);

        // preview == create, and GET reads back the same numbers from the database
        JsonNode p = preview(ali, g.get(0), body);
        assertThat(p.get("discountMinor").asLong()).isEqualTo(4400);
        assertThat(p.get("members")).isEqualTo(e.get("shares"));
        JsonNode got = body(call(GET, "/api/v1/groups/" + g.get(0) + "/expenses/" + e.get("id").asText(), ali, null));
        assertThat(got.get("shares")).isEqualTo(e.get("shares"));
        assertThat(got.get("charges")).isEqualTo(charges);
        assertThat(got.get("items")).isEqualTo(e.get("items"));
    }

    // ---- A180: delivery, outside discount/service/tax, equal among the members with an item (V17-V20) ----------

    @Test
    void v18DeliveryIsOutsideTheChargesAndSplitEquallyAmongMembersWithItems() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        Map<String, Object> body = v2Bill(restaurant(g), Map.of("bps", 1000), Map.of("bps", 1200),
                Map.of("bps", 1400, "base", "SUBTOTAL_PLUS_SERVICE"), 0L, g.get(1), 51561L);
        body.put("deliveryMinor", 1000);

        JsonNode e = createExpense(ali, g.get(0), body);

        assertThat(owed(e.get("shares"))).containsExactly(15273L, 15271L, 21017L);
        assertThat(longs(e.get("shares"), "deliveryMinor")).containsExactly(334L, 333L, 333L);
        assertThat(e.get("totalMinor").asLong()).isEqualTo(51561);
        assertThat(e.get("charges").get("deliveryMinor").asLong()).isEqualTo(1000);
        assertThat(e.get("charges").get("service").get("amountMinor").asLong()).isEqualTo(4752);
        assertThat(e.get("charges").get("tax").get("amountMinor").asLong()).isEqualTo(6209);

        // preview == create, and GET reads the same numbers back from the database
        JsonNode p = preview(ali, g.get(0), body);
        assertThat(p.get("deliveryMinor").asLong()).isEqualTo(1000);
        assertThat(p.get("members")).isEqualTo(e.get("shares"));
        JsonNode got = body(call(GET, "/api/v1/groups/" + g.get(0) + "/expenses/" + e.get("id").asText(), ali, null));
        assertThat(got.get("shares")).isEqualTo(e.get("shares"));
        assertThat(got.get("charges")).isEqualTo(e.get("charges"));
        assertThat(jdbc.queryForObject("select delivery_minor from expenses where id = ?::uuid", Long.class,
                e.get("id").asText())).isEqualTo(1000L);

        // a bill without delivery shows 0, never null, and preview says 0 too
        Map<String, Object> plain = v2Bill(restaurant(g), null, null, null, 0L, g.get(1), 44000L);
        JsonNode none = createExpense(ali, g.get(0), plain);
        assertThat(none.get("charges").get("deliveryMinor").asLong()).isZero();
        assertThat(longs(none.get("shares"), "deliveryMinor")).containsExactly(0L, 0L, 0L);
        assertThat(preview(ali, g.get(0), plain).get("deliveryMinor").asLong()).isZero();
    }

    @Test
    void v17aMemberWithNoItemsOwesNoDeliveryAndABadDeliveryIsRejectedByBothEndpoints() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        List<Map<String, Object>> items = List.of(item("Pizza", 20000, g.get(1), g.get(2)), item("Pasta", 9000, g.get(3)));
        Map<String, Object> body = bill(items, null, null, null, 0L, g.get(1), 30000L);
        body.put("deliveryMinor", 1000);

        JsonNode e = createExpense(ali, g.get(0), body);
        assertThat(owed(e.get("shares"))).containsExactly(10334L, 10333L, 9333L);
        assertThat(longs(e.get("shares"), "deliveryMinor")).containsExactly(334L, 333L, 333L);
        assertThat(e.get("shares")).hasSize(3);                                  // g.get(0) has no item and owes nothing

        // a fresh group, so "nothing persisted" is checkable
        Session bo = newUser();
        List<String> h = abc(bo);
        List<Map<String, Object>> hItems = List.of(item("Pizza", 20000, h.get(1), h.get(2)));
        for (Object bad : new Object[] {-1, 1000000000001L}) {
            Map<String, Object> wrong = bill(hItems, null, null, null, 0L, h.get(1), 20000L);
            wrong.put("deliveryMinor", bad);
            assertCreateAndPreviewReject(bo, h.get(0), wrong, 422, "VALIDATION_ERROR");
        }
        Map<String, Object> equal = equalBody("Taxi", 3000, null, h.get(1), 3000L);
        equal.put("deliveryMinor", 100);
        assertCreateAndPreviewReject(bo, h.get(0), equal, 422, "VALIDATION_ERROR");
    }

    @Test
    void deliveryCanBeAddedChangedAndRemovedByAnEditAndTheDatabaseKeepsItConsistent() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        List<Map<String, Object>> items = List.of(item("Pizza", 20000, g.get(1), g.get(2)));
        JsonNode e = createExpense(ali, g.get(0), bill(items, null, null, null, 0L, g.get(1), 20000L));
        String eid = e.get("id").asText();

        Map<String, Object> withDelivery = bill(items, null, null, null, 0L, g.get(1), 20500L);
        withDelivery.put("deliveryMinor", 500);
        MvcResult put = call(org.springframework.http.HttpMethod.PUT,
                "/api/v1/groups/" + g.get(0) + "/expenses/" + eid, ali, withDelivery, "If-Match", "\"1\"");
        assertThat(status(put)).as(put.getResponse().getContentAsString()).isEqualTo(200);
        JsonNode edited = body(put);
        assertThat(edited.get("charges").get("deliveryMinor").asLong()).isEqualTo(500);
        assertThat(owed(edited.get("shares"))).containsExactly(10250L, 10250L);

        // the schema: delivery is part of the total and of each breakdown, and is mandatory on ITEMIZED rows
        assertThatThrownBy(() -> jdbc.update("update expenses set delivery_minor = 400 where id = ?::uuid", eid))
                .as("total must include the delivery").isInstanceOf(DataIntegrityViolationException.class);
        assertThatThrownBy(() -> jdbc.update("update expenses set delivery_minor = null where id = ?::uuid", eid))
                .as("an ITEMIZED expense carries its delivery").isInstanceOf(DataIntegrityViolationException.class);
        assertThatThrownBy(() -> jdbc.update("update expenses set delivery_minor = -1, total_minor = 19999 where id = ?::uuid", eid))
                .as("delivery is not negative").isInstanceOf(DataIntegrityViolationException.class);
        assertThatThrownBy(() -> jdbc.update("update expense_splits set delivery_minor = delivery_minor + 1 where expense_id = ?::uuid",
                eid)).as("the breakdown must still explain owed").isInstanceOf(DataIntegrityViolationException.class);
        assertThatThrownBy(() -> jdbc.update("update expense_splits set delivery_minor = null where expense_id = ?::uuid", eid))
                .as("delivery is all-or-nothing with the breakdown").isInstanceOf(DataIntegrityViolationException.class);
    }

    @Test
    void v11QuantityTimesUnitPriceIsStoredAndShown() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        JsonNode e = createExpense(ali, g.get(0), v2Bill(List.of(unitItem("Pepsi", 1525, 3, g.get(1), g.get(2)),
                unitItem("Shawarma", 8500, null, g.get(1))), null, null, null, null, g.get(1), 13075L));

        assertThat(owed(e.get("shares"))).containsExactly(10788L, 2287L);
        JsonNode pepsi = e.get("items").get(0);
        assertThat(pepsi.get("quantity").asInt()).isEqualTo(3);
        assertThat(pepsi.get("unitAmountMinor").asLong()).isEqualTo(1525);
        assertThat(pepsi.get("amountMinor").asLong()).isEqualTo(4575);
        assertThat(e.get("items").get(1).get("quantity").asInt()).isEqualTo(1);
        assertThat(e.get("charges").get("discount").isNull()).isTrue();
        assertThat(jdbc.queryForMap("select quantity, unit_amount_minor, amount_minor from expense_items "
                + "where expense_id = ?::uuid and sort_order = 0", e.get("id").asText()))
                .containsEntry("quantity", 3).containsEntry("unit_amount_minor", 1525L).containsEntry("amount_minor", 4575L);
    }

    @Test
    void v10V12V13AmountFormsAndV14DroppedMember() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        JsonNode v10 = createExpense(ali, g.get(0), v2Bill(restaurant(g), Map.of("amountMinor", 5000), null, null, null,
                g.get(1), 39000L));
        assertThat(owed(v10.get("shares"))).containsExactly(11523L, 11523L, 15954L);
        assertThat(v10.get("charges").get("discount").get("bps").isNull()).isTrue();

        JsonNode v12 = createExpense(ali, g.get(0), v2Bill(restaurant(g), null, Map.of("amountMinor", 5000), null, null,
                g.get(1), 49000L));
        assertThat(owed(v12.get("shares"))).containsExactly(14477L, 14477L, 20046L);
        assertThat(v12.get("charges").get("service").get("bps").isNull()).isTrue();
        assertThat(v12.get("charges").get("service").get("amountMinor").asLong()).isEqualTo(5000);

        JsonNode v13 = createExpense(ali, g.get(0), v2Bill(restaurant(g), null, Map.of("bps", 1200),
                Map.of("amountMinor", 6000, "base", "SUBTOTAL_PLUS_SERVICE"), null, g.get(1), 55280L));
        assertThat(owed(v13.get("shares"))).containsExactly(16333L, 16333L, 22614L);
        assertThat(v13.get("charges").get("tax").get("bps").isNull()).isTrue();
        assertThat(v13.get("charges").get("tax").get("base").asText()).isEqualTo("SUBTOTAL_PLUS_SERVICE");

        JsonNode v14 = createExpense(ali, g.get(0), v2Bill(List.of(item("Meal", 10000, g.get(1), g.get(2))),
                Map.of("amountMinor", 9999), null, null, null, g.get(2), 1L));
        assertThat(v14.get("shares")).hasSize(1);
        assertThat(v14.get("shares").get(0).get("memberId").asText()).isEqualTo(g.get(2));
        assertThat(v14.get("totalMinor").asLong()).isEqualTo(1);
    }

    @Test
    void editingToADiscountedBillCreatesARevisionAndOldRevisionsReadBackAsQuantityOne() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        JsonNode created = createExpense(ali, g.get(0), bill(restaurant(g), null, null, null, null, g.get(1), 44000L));
        String eid = created.get("id").asText();
        String url = "/api/v1/groups/" + g.get(0) + "/expenses/" + eid;

        // A revision written before V21 had no quantity/unit/discount fields: simulate it on the stored JSON.
        jdbc.update("""
                update expense_revisions set snapshot = jsonb_set(jsonb_set(snapshot,
                    '{items}', (select jsonb_agg(i - 'quantity' - 'unitAmountMinor') from jsonb_array_elements(snapshot->'items') i)),
                    '{shares}', (select jsonb_agg(s - 'discountMinor') from jsonb_array_elements(snapshot->'shares') s)) #- '{charges,discount}'
                where expense_id = ?::uuid and version = 1""", eid);

        Map<String, Object> edited = v2Bill(List.of(unitItem("Pizza", 10000, 2, g.get(1), g.get(2)),
                item("Pasta", 15000, g.get(3)), item("Drinks", 9000, g.get(1), g.get(2), g.get(3))),
                Map.of("bps", 1000), Map.of("bps", 1200), Map.of("bps", 1400, "base", "SUBTOTAL_PLUS_SERVICE"), 0L,
                g.get(1), 50561L);
        MvcResult r = call(org.springframework.http.HttpMethod.PUT, url, ali, edited, "If-Match", "\"1\"");
        assertThat(status(r)).as(r.getResponse().getContentAsString()).isEqualTo(200);
        assertThat(owed(body(r).get("shares"))).containsExactly(14939L, 14938L, 20684L);  // same as V9: 2 x 100.00

        JsonNode history = body(call(GET, url + "/revisions", ali, null));
        JsonNode v1 = history.get(0).get("snapshot");
        assertThat(v1.get("items").get(0).get("quantity").asInt()).isEqualTo(1);
        assertThat(v1.get("items").get(0).get("unitAmountMinor").asLong()).isEqualTo(20000);
        assertThat(v1.get("shares").get(0).get("discountMinor").asLong()).isZero();
        assertThat(v1.get("charges").get("discount").isNull()).isTrue();
        JsonNode v2 = history.get(1).get("snapshot");
        assertThat(v2.get("items").get(0).get("quantity").asInt()).isEqualTo(2);
        assertThat(v2.get("charges").get("discount").get("amountMinor").asLong()).isEqualTo(4400);
    }

    @Test
    void invalidV2RequestsAreRejectedAsValidationErrorsByBothEndpoints() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        String gid = g.get(0);
        Object a = g.get(1);
        List<Map<String, Object>> ok = restaurant(g);
        Map<String, Object> both = item("Both", 1000, g.get(1));
        both.put("unitAmountMinor", 1000);
        Map<String, Object> amountWithQuantity = item("Qty", 1000, g.get(1));
        amountWithQuantity.put("quantity", 2);
        Map<String, Object> neither = new LinkedHashMap<>(Map.of("name", "None", "assigneeMemberIds", List.of(g.get(1))));

        List<Map<String, Object>> rejected = List.of(
                v2Bill(List.of(both), null, null, null, null, a, 1000L),                             // V16 both forms
                v2Bill(List.of(unitItem("Zero", 1000, 0, g.get(1))), null, null, null, null, a, 1000L),     // V16
                v2Bill(List.of(unitItem("Many", 1, 1000, g.get(1))), null, null, null, null, a, 1000L),     // V16
                v2Bill(List.of(unitItem("Free", 0, 2, g.get(1))), null, null, null, null, a, 1000L),
                v2Bill(List.of(unitItem("Yacht", 1_000_000_000_000L, 999, g.get(1))), null, null, null, null, a, 1L),
                v2Bill(List.of(amountWithQuantity), null, null, null, null, a, 2000L),
                v2Bill(List.of(neither), null, null, null, null, a, 1000L),
                v2Bill(ok, Map.of("amountMinor", 44000), null, null, null, a, 1L),                   // V15
                v2Bill(ok, Map.of("bps", 10000), null, null, null, a, 1L),                           // V15
                v2Bill(ok, Map.of("bps", 0), null, null, null, a, 44000L),
                v2Bill(ok, Map.of("amountMinor", 0), null, null, null, a, 44000L),
                v2Bill(ok, Map.of("bps", 1000, "amountMinor", 100), null, null, null, a, 1L),
                v2Bill(ok, Map.of(), null, null, null, a, 44000L),                                   // discount: neither
                v2Bill(ok, null, Map.of("bps", 1200, "amountMinor", 100), null, null, a, 1L),
                v2Bill(ok, null, Map.of(), null, null, a, 44000L),
                v2Bill(ok, null, Map.of("amountMinor", 0), null, null, a, 44000L),
                v2Bill(ok, null, null, Map.of("bps", 1400, "amountMinor", 100), null, a, 1L),
                v2Bill(ok, null, null, Map.of("base", "SUBTOTAL"), null, a, 44000L));
        for (Map<String, Object> body : rejected) {
            assertCreateAndPreviewReject(ali, gid, body, 422, "VALIDATION_ERROR");
        }
        Map<String, Object> discountOnEqual = equalBody("E", 100, null, a, 100L);
        discountOnEqual.put("discount", Map.of("bps", 1000));
        assertCreateAndPreviewReject(ali, gid, discountOnEqual, 422, "VALIDATION_ERROR");
    }

    @Test
    void replaysKeepTheirHashAcrossTheEquivalentItemShapesAndNewFieldsChangeIt() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        String key = UUID.randomUUID().toString();
        // A pre-BSA2-shaped request, then the same bill with unitAmountMinor (quantity 1): the same request.
        Map<String, Object> legacy = bill(List.of(item("Meal", 10000, g.get(1))), 1200, null, null, null, g.get(1), 11200L);
        Map<String, Object> unitShaped = bill(List.of(unitItem("Meal", 10000, 1, g.get(1))), 1200, null, null, null,
                g.get(1), 11200L);
        MvcResult first = postExpense(ali, g.get(0), key, legacy);
        MvcResult second = postExpense(ali, g.get(0), key, unitShaped);
        assertThat(status(first)).isEqualTo(201);
        assertThat(second.getResponse().getHeader("Idempotency-Replayed")).isEqualTo("true");
        assertThat(body(second)).isEqualTo(body(first));

        // Any non-default new field is a different request.
        Map<String, Object> discounted = v2Bill(List.of(item("Meal", 10000, g.get(1))), Map.of("amountMinor", 100),
                Map.of("bps", 1200), null, null, g.get(1), 11088L);
        assertThat(code(postExpense(ali, g.get(0), key, discounted))).isEqualTo("IDEMPOTENCY_KEY_REUSED");
        Map<String, Object> serviceAmount = v2Bill(List.of(item("Meal", 10000, g.get(1))), null,
                Map.of("amountMinor", 1200), null, null, g.get(1), 11200L);
        assertThat(code(postExpense(ali, g.get(0), key, serviceAmount))).isEqualTo("IDEMPOTENCY_KEY_REUSED");
        Map<String, Object> twoHalves = bill(List.of(unitItem("Meal", 5000, 2, g.get(1))), 1200, null, null, null,
                g.get(1), 11200L);
        assertThat(code(postExpense(ali, g.get(0), key, twoHalves))).isEqualTo("IDEMPOTENCY_KEY_REUSED");

        // A v2 bill replays to the same body and stores one set of rows.
        String key2 = UUID.randomUUID().toString();
        MvcResult v2a = postExpense(ali, g.get(0), key2, discounted);
        MvcResult v2b = postExpense(ali, g.get(0), key2, discounted);
        assertThat(status(v2a)).isEqualTo(201);
        assertThat(v2b.getResponse().getHeader("Idempotency-Replayed")).isEqualTo("true");
        assertThat(body(v2b)).isEqualTo(body(v2a));
        assertThat(countExpenses(g.get(0))).isEqualTo(2);
    }

    // ---- BSA5: an item split by slices (STANDALONE_SPEC 23, A212-A217) -----------------------------------------

    private static Map<String, Object> slices(String memberId, Object count) {
        return Map.of("memberId", memberId, "slices", count);
    }

    /** A 255.00 pizza; {@code size} or {@code slices} null = the field is not sent. */
    private static Map<String, Object> pizza(Object size, List<Map<String, Object>> slices, String... assignees) {
        Map<String, Object> m = unitItem("Pizza", 25500, null, assignees);
        if (size != null) {
            m.put("slicesPerUnit", size);
        }
        if (slices != null) {
            m.put("assigneeSlices", slices);
        }
        return m;
    }

    private Map<String, Object> pizzaBill(List<String> g, Map<String, Object> item) {
        return bill(List.of(item), null, null, null, null, g.get(1), 25500L);
    }

    @Test
    void aSlicedItemIsSplitStoredAndShownInMemberOrder() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        String a = g.get(1);
        String b = g.get(2);
        String c = g.get(3);
        Map<String, Object> body = bill(List.of(pizza(8, List.of(slices(c, 2), slices(a, 3), slices(b, 3)), c, a, b),
                item("Water", 300, a, b, c)), null, null, null, null, a, 25800L);

        JsonNode e = createExpense(ali, g.get(0), body);

        // 9562.5 / 9562.5 / 6375: the leftover piaster goes to the lower sort order; plus 1.00 of water each.
        assertThat(owed(e.get("shares"))).containsExactly(9663L, 9662L, 6475L);
        JsonNode item = e.get("items").get(0);
        assertThat(item.get("slicesPerUnit").asInt()).isEqualTo(8);
        assertThat(item.get("assigneeSlices").findValuesAsText("memberId")).containsExactly(a, b, c);
        assertThat(item.get("assigneeSlices").findValuesAsText("slices")).containsExactly("3", "3", "2");
        assertThat(e.get("items").get(1).get("slicesPerUnit").isNull()).isTrue();
        assertThat(e.get("items").get(1).get("assigneeSlices").isNull()).isTrue();

        assertThat(preview(ali, g.get(0), body).get("members")).isEqualTo(e.get("shares"));
        String url = "/api/v1/groups/" + g.get(0) + "/expenses";
        assertThat(body(call(GET, url + "/" + e.get("id").asText(), ali, null)).get("items")).isEqualTo(e.get("items"));
        assertThat(body(call(GET, url, ali, null)).at("/items/0/items")).isEqualTo(e.get("items"));
        assertThat(jdbc.queryForList("select a.slices from expense_item_assignees a join expense_items i on i.id = a.item_id "
                + "where i.expense_id = ?::uuid and i.sort_order = 1", Integer.class, e.get("id").asText()))
                .hasSize(3).containsOnlyNulls();
    }

    @Test
    void editingBetweenSlicedAndEqualReplacesTheSlicesAndKeepsTheHistory() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        String a = g.get(1);
        String b = g.get(2);
        Map<String, Object> sliced = pizzaBill(g, pizza(8, List.of(slices(a, 6), slices(b, 2)), a, b));
        Map<String, Object> equal = pizzaBill(g, pizza(null, null, a, b));
        JsonNode e = createExpense(ali, g.get(0), sliced);
        assertThat(owed(e.get("shares"))).containsExactly(19125L, 6375L);
        String url = "/api/v1/groups/" + g.get(0) + "/expenses/" + e.get("id").asText();

        JsonNode v2 = body(call(org.springframework.http.HttpMethod.PUT, url, ali, equal, "If-Match", "\"1\""));
        assertThat(owed(v2.get("shares"))).containsExactly(12750L, 12750L);
        assertThat(v2.at("/items/0/slicesPerUnit").isNull()).isTrue();
        assertThat(jdbc.queryForObject("select count(a.slices) + count(i.slices_per_unit) from expense_item_assignees a "
                + "join expense_items i on i.id = a.item_id where i.expense_id = ?::uuid", Long.class,
                e.get("id").asText())).isZero();
        JsonNode v3 = body(call(org.springframework.http.HttpMethod.PUT, url, ali, sliced, "If-Match", "\"2\""));
        assertThat(v3.get("shares")).isEqualTo(e.get("shares"));

        // A revision written before V25 has neither field: simulate it on version 2.
        jdbc.update("""
                update expense_revisions set snapshot = jsonb_set(snapshot, '{items}', (select jsonb_agg(
                    i - 'slicesPerUnit' - 'assigneeSlices') from jsonb_array_elements(snapshot->'items') i))
                where expense_id = ?::uuid and version = 2""", e.get("id").asText());
        JsonNode history = body(call(GET, url + "/revisions", ali, null));
        assertThat(history.get(0).at("/snapshot/items")).isEqualTo(e.get("items"));
        assertThat(history.get(1).at("/snapshot/items/0/slicesPerUnit").isNull()).isTrue();
        assertThat(history.get(1).at("/snapshot/items/0/assigneeSlices").isNull()).isTrue();
        assertThat(history.get(2).at("/snapshot/items")).isEqualTo(v3.get("items"));
    }

    @Test
    void invalidSlicesAreRejectedByBothEndpoints() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        String a = g.get(1);
        String b = g.get(2);
        String c = g.get(3);
        String stranger = UUID.randomUUID().toString();
        Map<String, Object> noCount = pizza(8, List.of(Map.of("memberId", a)), a);
        Map<String, Object> noMember = pizza(8, List.of(Map.of("slices", 8)), a);
        for (Map<String, Object> item : List.of(
                pizza(8, List.of(slices(a, 4), slices(b, 3)), a, b),                  // one below
                pizza(8, List.of(slices(a, 4), slices(b, 5)), a, b),                  // one above
                pizza(8, List.of(slices(a, 8), slices(b, 0)), a, b),                  // a zero count
                pizza(1, List.of(slices(a, 1)), a),
                pizza(17, List.of(slices(a, 17)), a),
                pizza(8, null, a),                                                    // size without counts
                pizza(null, List.of(slices(a, 8)), a),                                // counts without a size
                pizza(null, List.of(), a),                                            // an empty list is present (A216)
                pizza(8, List.of(), a),
                pizza(8, List.of(slices(a, 4), slices(a, 4)), a),                     // a member twice
                pizza(8, List.of(slices(a, 4), slices(c, 4)), a, b),                  // other members
                pizza(8, List.of(slices(a, 4), slices(stranger, 4)), a, b),           // an outsider in the counts only
                pizza(8, List.of(slices(a, 8)), a, b),                                // an assignee without slices
                noCount, noMember)) {
            assertCreateAndPreviewReject(ali, g.get(0), pizzaBill(g, item), 422, "VALIDATION_ERROR");
        }
        assertCreateAndPreviewReject(ali, g.get(0), pizzaBill(g, pizza(8, List.of(slices(a, 4), slices(stranger, 4)),
                a, stranger)), 422, "MEMBER_NOT_IN_GROUP");
    }

    @Test
    void aSlicedBillReplaysInAnyOrderAndDifferentSlicesAreADifferentRequest() throws Exception {
        Session ali = newUser();
        List<String> g = abc(ali);
        String a = g.get(1);
        String b = g.get(2);
        String key = UUID.randomUUID().toString();
        MvcResult first = postExpense(ali, g.get(0), key, pizzaBill(g, pizza(8, List.of(slices(a, 6), slices(b, 2)), a, b)));
        MvcResult again = postExpense(ali, g.get(0), key, pizzaBill(g, pizza(8, List.of(slices(b, 2), slices(a, 6)), b, a)));
        assertThat(status(first)).isEqualTo(201);
        assertThat(again.getResponse().getHeader("Idempotency-Replayed")).isEqualTo("true");
        assertThat(body(again)).isEqualTo(body(first));
        assertThat(code(postExpense(ali, g.get(0), key, pizzaBill(g, pizza(8, List.of(slices(a, 2), slices(b, 6)), a, b)))))
                .isEqualTo("IDEMPOTENCY_KEY_REUSED");
        assertThat(code(postExpense(ali, g.get(0), key, pizzaBill(g, pizza(null, null, a, b)))))
                .isEqualTo("IDEMPOTENCY_KEY_REUSED");
        assertThat(countExpenses(g.get(0))).isEqualTo(1);
    }
}
