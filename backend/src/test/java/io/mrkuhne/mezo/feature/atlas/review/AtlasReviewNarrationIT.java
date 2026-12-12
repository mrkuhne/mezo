package io.mrkuhne.mezo.feature.atlas.review;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasReviewScene;
import io.mrkuhne.mezo.api.dto.AtlasReviewStoryboard;
import io.mrkuhne.mezo.feature.atlas.review.service.ReviewNarrationService;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/** Optional model wording, over the scripted fake model: accepted or rejected scene by scene by the guard. */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.feature.atlas-narration.enabled=true")
@Import(AtlasReviewNarrationIT.PinnedClockConfig.class)
class AtlasReviewNarrationIT extends ApiIntegrationTest {

    private static final ZoneId BUD = ZoneId.of("Europe/Budapest");
    private static final LocalDate WEEK = LocalDate.of(2026, 12, 7);
    private static final String URL = "/api/atlas/reviews/storyboard?kind=week&from=2026-12-07";
    private static final String REFRESH = "/api/atlas/reviews/storyboard/refresh?kind=week&from=2026-12-07";

    @TestConfiguration
    static class PinnedClockConfig {
        @Bean
        Clock atlasNarrationTestClock() {
            return Clock.fixed(LocalDate.of(2026, 12, 14).atTime(7, 0).atZone(BUD).toInstant(), BUD);
        }
    }

    @Autowired private AppUserRepository appUserRepository;
    @Autowired private OwnerProperties ownerProperties;
    @Autowired private SleepLogPopulator sleepLogs;
    @Autowired private CheckInPopulator checkIns;
    @Autowired private FakeCompanionLlm fake;

    @AfterEach
    void clearScripts() {
        fake.clearAtlasScripts();
    }

    private void seed() {
        UUID owner = appUserRepository.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
        for (int i = 0; i < 7; i++) {
            sleepLogs.createSleepLog(owner, WEEK.plusDays(i), new BigDecimal("7.5"), 4);
            sleepLogs.createSleepLog(owner, WEEK.minusDays(7 - i), new BigDecimal("6.0"), 3);
            final int mood = 3 + (i % 2);
            checkIns.createCheckIn(owner, WEEK.plusDays(i), "08:00", e -> e.setMood(mood));
            checkIns.createCheckIn(owner, WEEK.minusDays(7 - i), "08:00", e -> e.setMood(2));
        }
    }

    private static AtlasReviewScene scene(AtlasReviewStoryboard s, String kind) {
        return s.getScenes().stream().filter(x -> kind.equals(x.getKind())).findFirst().orElseThrow();
    }

    private static String json(String text) {
        return text.replace("\"", "\\\"");
    }

    @Test
    void testNarration_shouldKeepTheComputedText_whenTheModelAnswersNothingUsable() {
        seed();

        AtlasReviewStoryboard s = getForBody(URL, ownerAuthHeaders(), HttpStatus.OK, AtlasReviewStoryboard.class);

        assertThat(s.getNarrativeSource()).isEqualTo("computed");
        assertThat(s.getScenes()).allSatisfy(x -> assertThat(x.getNarrativeSource()).isEqualTo("computed"));
    }

    @Test
    void testNarration_shouldAcceptACleanSceneAndRejectTheBadOnesScene_byScene() {
        seed();
        HttpHeaders auth = ownerAuthHeaders();
        AtlasReviewStoryboard computed = getForBody(URL, auth, HttpStatus.OK, AtlasReviewStoryboard.class);
        String clean = "Röviden: " + scene(computed, "key_metrics").getNarrative();
        fake.scriptAtlas(ReviewNarrationService.MARKER, "{\"scenes\":["
            + "{\"id\":\"key_metrics\",\"narrative\":\"" + json(clean) + "\"},"
            + "{\"id\":\"opening_summary\",\"narrative\":\"Az alvás átlaga 99 óra volt a héten.\"},"
            + "{\"id\":\"trend_comparison\",\"narrative\":\"Az alvás nőtt a kevesebb edzés miatt.\"},"
            + "{\"id\":\"next_actions\",\"narrative\":\"Hihetetlen hét volt, új rekord is született.\"}]}");

        AtlasReviewStoryboard s = postForBody(REFRESH, null, auth, HttpStatus.OK, AtlasReviewStoryboard.class);

        assertThat(scene(s, "key_metrics").getNarrativeSource()).isEqualTo("model");
        assertThat(scene(s, "key_metrics").getNarrative()).startsWith("Röviden:");
        assertThat(scene(s, "opening_summary").getNarrativeSource()).isEqualTo("computed");
        assertThat(scene(s, "opening_summary").getNarrative()).doesNotContain("99");
        assertThat(scene(s, "trend_comparison").getNarrativeSource()).isEqualTo("computed");
        assertThat(scene(s, "trend_comparison").getNarrative()).doesNotContain("kevesebb edzés miatt");
        assertThat(scene(s, "next_actions").getNarrativeSource()).isEqualTo("computed");
        assertThat(s.getNarrativeSource()).isEqualTo("model");
    }

    @Test
    void testNarration_shouldRejectAnInventedMilestone() {
        seed();
        HttpHeaders auth = ownerAuthHeaders();
        fake.scriptAtlas(ReviewNarrationService.MARKER,
            "{\"scenes\":[{\"id\":\"key_metrics\",\"narrative\":\"Személyes legjobb alvás 7,5 óra átlaggal.\"}]}");

        AtlasReviewStoryboard s = getForBody(URL, auth, HttpStatus.OK, AtlasReviewStoryboard.class);

        assertThat(scene(s, "key_metrics").getNarrativeSource()).isEqualTo("computed");
        assertThat(s.getNarrativeSource()).isEqualTo("computed");
    }
}
