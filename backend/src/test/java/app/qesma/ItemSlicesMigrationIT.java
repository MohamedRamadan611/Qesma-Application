package app.qesma;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import app.qesma.engine.BalanceCalculator;
import app.qesma.engine.MemberRef;
import app.qesma.persistence.BalanceTotalsQuery;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.Statement;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.flywaydb.core.Flyway;
import org.flywaydb.core.api.MigrationVersion;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DriverManagerDataSource;

/**
 * V25 (BSA5) against pre-slices data: every existing row stays valid and unchanged (both new columns NULL), balances are
 * identical before and after, and the new CHECKs hold (A212-A217).
 */
class ItemSlicesMigrationIT extends AbstractIntegrationTest {

    @Test
    void existingRowsStayUnchangedBalancesAreIdenticalAndTheNewChecksHold() throws Exception {
        String name = "mig_" + UUID.randomUUID().toString().replace("-", "");
        try (Connection c = DriverManager.getConnection(POSTGRES.getJdbcUrl(), POSTGRES.getUsername(), POSTGRES.getPassword());
             Statement s = c.createStatement()) {
            s.execute("create database " + name);
        }
        String url = "jdbc:postgresql://" + POSTGRES.getHost() + ":" + POSTGRES.getMappedPort(5432) + "/" + name;
        JdbcTemplate jdbc = new JdbcTemplate(new DriverManagerDataSource(url, POSTGRES.getUsername(), POSTGRES.getPassword()));
        Flyway.configure().dataSource(url, POSTGRES.getUsername(), POSTGRES.getPassword())
                .target(MigrationVersion.fromVersion("24")).load().migrate();

        UUID owner = UUID.randomUUID();
        jdbc.update("insert into users (id, auth_provider, auth_subject, email, display_name) values (?, 'GOOGLE', ?, ?, 'O')",
                owner, "sub-" + owner, owner + "@example.com");
        UUID group = UUID.randomUUID();
        jdbc.update("insert into expense_groups (id, owner_user_id, name, type, member_seq) values (?, ?, 'G', 'TRIP', 2)", group, owner);
        UUID m = UUID.randomUUID();
        UUID a = UUID.randomUUID();
        jdbc.update("insert into members (id, group_id, display_name, user_id, sort_order, role) values (?, ?, 'M', ?, 1, 'OWNER')", m, group, owner);
        jdbc.update("insert into members (id, group_id, display_name, sort_order, role) values (?, ?, 'A', 2, 'MEMBER')", a, group);

        // ITEMIZED 110.00 (one 100.00 item shared, 10% service) paid by M, as V24 stores it
        UUID itemized = UUID.randomUUID();
        jdbc.update("insert into expenses (id, group_id, title, split_type, total_minor, expense_date, subtotal_minor, "
                + "service_bps, service_minor, tax_minor, adjustment_minor, discount_minor, delivery_minor, created_by_user_id) "
                + "values (?, ?, 'dinner', 'ITEMIZED', 11000, date '2026-10-18', 10000, 1000, 1000, 0, 0, 0, 0, ?)",
                itemized, group, owner);
        jdbc.update("insert into expense_payers (expense_id, member_id, amount_minor) values (?, ?, 11000)", itemized, m);
        jdbc.update("insert into expense_splits (expense_id, member_id, owed_minor, items_minor, discount_minor, service_minor, "
                + "tax_minor, adjustment_minor, delivery_minor) values (?, ?, 5500, 5000, 0, 500, 0, 0, 0), "
                + "(?, ?, 5500, 5000, 0, 500, 0, 0, 0)", itemized, m, itemized, a);
        UUID item = UUID.randomUUID();
        jdbc.update("insert into expense_items (id, expense_id, name, quantity, unit_amount_minor, amount_minor, sort_order) "
                + "values (?, ?, 'Meal', 2, 5000, 10000, 0)", item, itemized);
        jdbc.update("insert into expense_item_assignees (item_id, member_id) values (?, ?), (?, ?)", item, m, item, a);

        List<MemberRef> roster = List.of(new MemberRef(m.toString(), 1), new MemberRef(a.toString(), 2));
        Map<String, Long> before = nets(jdbc, group, roster);
        Map<String, Object> itemBefore = jdbc.queryForMap("select * from expense_items");
        List<Map<String, Object>> splitsBefore = jdbc.queryForList("select * from expense_splits order by member_id");

        Flyway.configure().dataSource(url, POSTGRES.getUsername(), POSTGRES.getPassword()).load().migrate();

        assertThat(before).containsValue(5500L);
        assertThat(nets(jdbc, group, roster)).as("balances before and after V25").isEqualTo(before);
        assertThat(jdbc.queryForMap("select * from expense_items")).containsAllEntriesOf(itemBefore)
                .containsEntry("slices_per_unit", null);
        assertThat(jdbc.queryForList("select slices from expense_item_assignees", Integer.class)).hasSize(2).containsOnlyNulls();
        assertThat(jdbc.queryForList("select * from expense_splits order by member_id")).isEqualTo(splitsBefore);

        for (int size : new int[] {2, 16}) {
            assertThat(jdbc.update("update expense_items set slices_per_unit = ?", size)).isEqualTo(1);
        }
        for (int size : new int[] {1, 17}) {
            assertThatThrownBy(() -> jdbc.update("update expense_items set slices_per_unit = ?", size)).as("size " + size)
                    .isInstanceOf(DataIntegrityViolationException.class);
        }
        assertThat(jdbc.update("update expense_item_assignees set slices = 1")).isEqualTo(2);
        assertThatThrownBy(() -> jdbc.update("update expense_item_assignees set slices = 0")).as("0 slices")
                .isInstanceOf(DataIntegrityViolationException.class);
    }

    private static Map<String, Long> nets(JdbcTemplate jdbc, UUID group, List<MemberRef> roster) {
        return BalanceCalculator.netsFromTotals(roster, new BalanceTotalsQuery(jdbc).totals(group));
    }
}
