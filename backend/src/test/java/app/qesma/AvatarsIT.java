package app.qesma;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.http.HttpMethod.DELETE;
import static org.springframework.http.HttpMethod.GET;
import static org.springframework.http.HttpMethod.PATCH;
import static org.springframework.http.HttpMethod.POST;

import com.fasterxml.jackson.databind.JsonNode;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MvcResult;

/** Member and profile avatars (BSA4, A201, A202, A207). */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles({"test", "fake-auth"})
class AvatarsIT extends AbstractApiIT {

    private static final String ME = "/api/v1/me";

    private String newGroup(Session owner) throws Exception {
        return createGroup(owner, "Avatars " + UUID.randomUUID()).get("id").asText();
    }

    private static String members(String gid) {
        return "/api/v1/groups/" + gid + "/members";
    }

    private JsonNode memberView(Session as, String gid, String memberId) throws Exception {
        for (JsonNode m : body(call(GET, "/api/v1/groups/" + gid, as, null)).get("members")) {
            if (m.get("id").asText().equals(memberId)) {
                return m;
            }
        }
        throw new AssertionError("no member " + memberId);
    }

    private String addGhost(Session owner, String gid, String name, String avatarKey) throws Exception {
        MvcResult r = call(POST, members(gid), owner, Map.of("displayName", name, "avatarKey", avatarKey));
        assertThat(status(r)).as(r.getResponse().getContentAsString()).isEqualTo(201);
        assertThat(body(r).get("avatarKey").asText()).isEqualTo(avatarKey);
        return body(r).get("id").asText();
    }

    private void assertInvalid(MvcResult r) throws Exception {
        assertThat(status(r)).as(r.getResponse().getContentAsString()).isEqualTo(422);
        assertThat(code(r)).isEqualTo("VALIDATION_ERROR");
    }

    @Test
    void aMemberWithoutAnAccountGetsChangesAndLosesAnAvatar() throws Exception {
        Session owner = newUser();
        String gid = newGroup(owner);
        String ali = addGhost(owner, gid, "Ali", "person_03");
        assertThat(addMember(owner, gid, "Mona").get("avatarKey").isNull()).isTrue();
        String path = members(gid) + "/" + ali;

        // A key the app does not know is accepted: only the format is checked.
        assertThat(body(call(PATCH, path, owner, Map.of("avatarKey", "cat_9"))).get("avatarKey").asText()).isEqualTo("cat_9");
        assertThat(body(call(PATCH, path, owner, Map.of("avatarKey", "cat_9"))).get("avatarKey").asText())
                .as("a repeated PATCH gives the same result").isEqualTo("cat_9");
        assertThat(body(call(PATCH, path, owner, Map.of("displayName", "Aly"))).get("avatarKey").asText())
                .as("absent = no change").isEqualTo("cat_9");
        assertThat(memberView(owner, gid, ali).get("avatarKey").asText()).isEqualTo("cat_9");
        assertThat(body(call(PATCH, path, owner, Map.of("clearAvatarKey", true))).get("avatarKey").isNull()).isTrue();
        assertThat(memberView(owner, gid, ali).get("avatarKey").isNull()).isTrue();
    }

    @Test
    void bothFieldsOrABadFormatAre422AndNothingIsApplied() throws Exception {
        Session owner = newUser();
        String gid = newGroup(owner);
        String ali = addMember(owner, gid, "Ali").get("id").asText();
        String path = members(gid) + "/" + ali;

        assertInvalid(call(PATCH, path, owner, Map.of("displayName", "X", "avatarKey", "person_01", "clearAvatarKey", true)));
        assertInvalid(call(PATCH, ME, owner, Map.of("displayName", "X", "avatarKey", "person_01", "clearAvatarKey", true)));
        for (String bad : List.of("", " ", "Person_01", "person-01", "a".repeat(33))) {
            assertInvalid(call(PATCH, path, owner, Map.of("displayName", "X", "avatarKey", bad)));
            assertInvalid(call(POST, members(gid), owner, Map.of("displayName", "New", "avatarKey", bad)));
            assertInvalid(call(PATCH, ME, owner, Map.of("displayName", "X", "avatarKey", bad)));
        }

        assertThat(memberView(owner, gid, ali).get("displayName").asText()).isEqualTo("Ali");
        assertThat(body(call(GET, ME, owner, null)).get("displayName").asText()).isEqualTo("Tester");
        assertThat(body(call(GET, "/api/v1/groups/" + gid, owner, null)).get("members")).hasSize(2);
    }

    @Test
    void aRepeatedCreateIsStoppedByTheUniqueNameAndChangesNothing() throws Exception {
        Session owner = newUser();
        String gid = newGroup(owner);
        String ali = addGhost(owner, gid, "Ali", "person_04");

        MvcResult replay = call(POST, members(gid), owner, Map.of("displayName", "Ali", "avatarKey", "person_04"));

        assertThat(status(replay)).isEqualTo(409);
        assertThat(code(replay)).isEqualTo("DUPLICATE_MEMBER_NAME");
        assertThat(body(call(GET, "/api/v1/groups/" + gid, owner, null)).get("members")).hasSize(2);
        assertThat(memberView(owner, gid, ali).get("avatarKey").asText()).isEqualTo("person_04");
    }

    @Test
    void theProfileAvatarIsSetKeptAndCleared() throws Exception {
        Session me = newUser();
        assertThat(body(call(GET, ME, me, null)).get("avatarKey").isNull()).isTrue();

        MvcResult set = call(PATCH, ME, me, Map.of("displayName", "Tester", "avatarKey", "person_05"));
        assertThat(status(set)).isEqualTo(200);
        assertThat(body(set).get("avatarKey").asText()).isEqualTo("person_05");
        assertThat(body(call(PATCH, ME, me, Map.of("displayName", "Renamed"))).get("avatarKey").asText())
                .as("absent = no change").isEqualTo("person_05");
        assertThat(body(call(GET, ME, me, null)).get("avatarKey").asText()).isEqualTo("person_05");
        assertThat(body(call(PATCH, ME, me, Map.of("displayName", "Renamed", "clearAvatarKey", true)))
                .get("avatarKey").isNull()).isTrue();
        assertThat(body(call(GET, ME, me, null)).get("avatarKey").isNull()).isTrue();
    }

    @Test
    void aLinkedMemberShowsTheProfileAvatarAndCannotBeSetThroughTheMemberPatch() throws Exception {
        Session owner = newUser();
        call(PATCH, ME, owner, Map.of("displayName", "Owner", "avatarKey", "person_06"));
        String gid = newGroup(owner);
        JsonNode ownerMember = body(call(GET, "/api/v1/groups/" + gid, owner, null)).get("members").get(0);
        assertThat(ownerMember.get("avatarKey").asText()).isEqualTo("person_06");

        // A member with its own key gets an account: the profile (here first without a key) takes over.
        String linked = addGhost(owner, gid, "Sara", "person_07");
        Session sara = newUser();
        jdbc.update("update members set user_id = ? where id = ?::uuid", sara.userId(), linked);
        assertThat(memberView(owner, gid, linked).get("avatarKey").isNull()).isTrue();
        call(PATCH, ME, sara, Map.of("displayName", "Sara", "avatarKey", "person_08"));
        assertThat(memberView(owner, gid, linked).get("avatarKey").asText()).isEqualTo("person_08");

        for (String id : List.of(ownerMember.get("id").asText(), linked)) { // yourself and someone else
            assertInvalid(call(PATCH, members(gid) + "/" + id, owner, Map.of("avatarKey", "person_01")));
            assertInvalid(call(PATCH, members(gid) + "/" + id, owner, Map.of("clearAvatarKey", true)));
        }
        assertThat(body(call(PATCH, members(gid) + "/" + linked, owner, Map.of("displayName", "Sarah")))
                .get("avatarKey").asText()).isEqualTo("person_08");

        // An admin unlink brings the member's own key back (A207).
        assertThat(status(call(POST, members(gid) + "/" + linked + "/unlink", owner, null))).isEqualTo(204);
        assertThat(memberView(owner, gid, linked).get("avatarKey").asText()).isEqualTo("person_07");
    }

    @Test
    void authorizationIsThatOfARename() throws Exception {
        Session owner = newUser();
        String gid = newGroup(owner);
        String ali = addMember(owner, gid, "Ali").get("id").asText();
        Session plain = newUser();
        linkUser(gid, plain, "MEMBER", "ACTIVE", "Plain");
        Map<String, Object> patch = Map.of("avatarKey", "person_01");

        assertThat(status(call(PATCH, members(gid) + "/" + ali, newUser(), patch))).isEqualTo(404);
        assertThat(status(call(PATCH, members(gid) + "/" + ali, plain, patch))).isEqualTo(403);
        assertThat(status(call(POST, members(gid), plain, Map.of("displayName", "N", "avatarKey", "person_01")))).isEqualTo(403);
        assertThat(memberView(owner, gid, ali).get("avatarKey").isNull()).isTrue();
    }

    @Test
    void accountDeletionClearsTheKeyOfTheUserAndOfTheirMembers() throws Exception {
        Session owner = newUser();
        String gid = newGroup(owner);
        String linked = addGhost(owner, gid, "Sara", "person_07");
        Session sara = newUser();
        jdbc.update("update members set user_id = ? where id = ?::uuid", sara.userId(), linked);
        call(PATCH, ME, sara, Map.of("displayName", "Sara", "avatarKey", "person_08"));

        assertThat(status(call(DELETE, ME, sara, Map.of("confirm", "DELETE")))).isEqualTo(204);

        assertThat(jdbc.queryForObject("select avatar_key from users where id = ?", String.class, sara.userId())).isNull();
        assertThat(memberView(owner, gid, linked).get("avatarKey").isNull()).isTrue();
    }
}
