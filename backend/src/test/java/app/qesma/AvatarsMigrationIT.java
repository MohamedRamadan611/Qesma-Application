package app.qesma;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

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

/** V24 (BSA4) against pre-avatar data: existing rows are unchanged, the new columns are NULL and the CHECKs hold. */
class AvatarsMigrationIT extends AbstractIntegrationTest {

    @Test
    void existingRowsStayUnchangedAndTheFormatChecksHold() throws Exception {
        String name = "mig_" + UUID.randomUUID().toString().replace("-", "");
        try (Connection c = DriverManager.getConnection(POSTGRES.getJdbcUrl(), POSTGRES.getUsername(), POSTGRES.getPassword());
             Statement s = c.createStatement()) {
            s.execute("create database " + name);
        }
        String url = "jdbc:postgresql://" + POSTGRES.getHost() + ":" + POSTGRES.getMappedPort(5432) + "/" + name;
        JdbcTemplate jdbc = new JdbcTemplate(new DriverManagerDataSource(url, POSTGRES.getUsername(), POSTGRES.getPassword()));
        Flyway.configure().dataSource(url, POSTGRES.getUsername(), POSTGRES.getPassword())
                .target(MigrationVersion.fromVersion("23")).load().migrate();

        UUID owner = UUID.randomUUID();
        jdbc.update("insert into users (id, auth_provider, auth_subject, email, display_name) values (?, 'GOOGLE', ?, ?, 'O')",
                owner, "sub-" + owner, owner + "@example.com");
        UUID group = UUID.randomUUID();
        jdbc.update("insert into expense_groups (id, owner_user_id, name, type, member_seq) values (?, ?, 'G', 'TRIP', 2)", group, owner);
        jdbc.update("insert into members (id, group_id, display_name, user_id, sort_order, role) values (?, ?, 'M', ?, 1, 'OWNER')",
                UUID.randomUUID(), group, owner);
        jdbc.update("insert into members (id, group_id, display_name, sort_order, role) values (?, ?, 'A', 2, 'MEMBER')",
                UUID.randomUUID(), group);
        Map<String, Object> userBefore = jdbc.queryForMap("select * from users");
        List<Map<String, Object>> membersBefore = jdbc.queryForList("select * from members order by sort_order");

        Flyway.configure().dataSource(url, POSTGRES.getUsername(), POSTGRES.getPassword()).load().migrate();

        assertThat(jdbc.queryForMap("select * from users")).containsAllEntriesOf(userBefore).containsEntry("avatar_key", null);
        List<Map<String, Object>> membersAfter = jdbc.queryForList("select * from members order by sort_order");
        for (int i = 0; i < membersBefore.size(); i++) {
            assertThat(membersAfter.get(i)).containsAllEntriesOf(membersBefore.get(i)).containsEntry("avatar_key", null);
        }
        for (String table : List.of("users", "members")) {
            assertThat(jdbc.update("update " + table + " set avatar_key = ?", "a".repeat(32))).isPositive();
            for (String bad : List.of("", "Person_01", "person-01", "person 01", "a".repeat(33), "person_01\n")) {
                assertThatThrownBy(() -> jdbc.update("update " + table + " set avatar_key = ?", bad))
                        .as(table + " rejects [" + bad + "]").isInstanceOf(DataIntegrityViolationException.class);
            }
        }
    }
}
