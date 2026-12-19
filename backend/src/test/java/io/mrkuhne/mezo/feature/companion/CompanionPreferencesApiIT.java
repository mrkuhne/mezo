package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.support.ApiIntegrationTest;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.ActiveProfiles;

@ActiveProfiles("companion-fake")
class CompanionPreferencesApiIT extends ApiIntegrationTest {
    @Test
    void testPreferences_shouldPersistClearAndIsolate_whenUpdated() {
        var a = registerUser("pref-a").headers();
        var b = registerUser("pref-b").headers();
        String path = "/api/companion/preferences";
        assertThat(getForBody(path, a, HttpStatus.OK, Map.class))
                .containsEntry("aboutMe", "").containsEntry("useLearnedProfile", true);
        var body = Map.of("aboutMe", "Szoftverfejlesztő vagyok.",
                "customInstructions", "Légy tömör.", "useLearnedProfile", false);
        putForBody(path, body, a, HttpStatus.OK, Map.class);
        assertThat(getForBody(path, a, HttpStatus.OK, Map.class)).containsAllEntriesOf(body);
        assertThat(getForBody(path, b, HttpStatus.OK, Map.class)).containsEntry("aboutMe", "");
        assertThat(getForBody("/api/companion/personal-context", a, HttpStatus.OK, Map.class).get("renderedText").toString())
                .contains("Szoftverfejlesztő vagyok.", "Légy tömör.");
        assertThat(getForBody("/api/companion/personal-context", b, HttpStatus.OK, Map.class).get("renderedText").toString())
                .doesNotContain("Szoftverfejlesztő vagyok.", "Légy tömör.");
        putForBody(path, Map.of("aboutMe", "", "customInstructions", "", "useLearnedProfile", true),
                a, HttpStatus.OK, Map.class);
        assertThat(getForBody(path, a, HttpStatus.OK, Map.class)).containsEntry("customInstructions", "");
    }

    @Test
    void testPreferences_shouldRejectOversizedAndMissingText_whenInvalid() {
        var headers = ownerAuthHeaders();
        putForBody("/api/companion/preferences", Map.of("aboutMe", "", "customInstructions", ""),
                headers, HttpStatus.BAD_REQUEST, String.class);
        putForBody("/api/companion/preferences", Map.of("aboutMe", "x".repeat(4001), "customInstructions", "", "useLearnedProfile", true),
                headers, HttpStatus.BAD_REQUEST, String.class);
        putForBody("/api/companion/preferences", Map.of("aboutMe", "", "useLearnedProfile", true),
                headers, HttpStatus.BAD_REQUEST, String.class);
        putForBody("/api/companion/preferences", Map.of("aboutMe", "", "customInstructions", "x".repeat(4001), "useLearnedProfile", true),
                headers, HttpStatus.BAD_REQUEST, String.class);
    }

    /** Atlas 3.1 (mezo-r36n9.485.9): the picture is readable per user, every line names its source records. */
    @Test
    @SuppressWarnings("unchecked")
    void testUserModel_shouldReturnTheCallersPictureWithSources() {
        var a = registerUser("um-api-a").headers();
        var b = registerUser("um-api-b").headers();
        postForBody("/api/companion/fact", Map.of("factText", "Szombaton piacra jár.", "category", "life"),
                a, HttpStatus.CREATED, Map.class);

        Map<String, Object> mine = getForBody("/api/companion/user-model", a, HttpStatus.OK, Map.class);
        Map<String, Object> theirs = getForBody("/api/companion/user-model", b, HttpStatus.OK, Map.class);

        assertThat(mine).containsEntry("enabled", false).containsEntry("droppedDuplicates", 0);
        assertThat(mine.get("compactText").toString()).contains("Szombaton piacra jár.");
        var lines = (java.util.List<Map<String, Object>>) mine.get("lines");
        assertThat(lines).anySatisfy(line -> assertThat(line).containsEntry("text", "Szombaton piacra jár.")
                .containsEntry("section", "said").containsEntry("origin", "written").containsEntry("placement", "compact")
                .containsEntry("domain", "life"));
        assertThat(lines).allSatisfy(line -> assertThat((java.util.List<?>) line.get("sources")).isNotEmpty());
        assertThat(theirs.toString()).doesNotContain("piacra");
    }

    @Test
    void testEndpoints_shouldRequireAuthentication_whenAnonymous() {
        getForBody("/api/companion/user-model", null, HttpStatus.UNAUTHORIZED, String.class);
        getForBody("/api/companion/preferences", null, HttpStatus.UNAUTHORIZED, String.class);
        getForBody("/api/companion/personal-context", null, HttpStatus.UNAUTHORIZED, String.class);
        putForBody("/api/companion/preferences", Map.of("aboutMe", "", "customInstructions", "", "useLearnedProfile", true),
                null, HttpStatus.UNAUTHORIZED, String.class);
    }
}
