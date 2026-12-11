package io.mrkuhne.mezo.feature.character;

import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.character.repository.CharacterObservationRepository;
import io.mrkuhne.mezo.feature.character.service.CharacterFeedbackService;
import io.mrkuhne.mezo.feature.character.service.CharacterObservationService;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.CharacterReplyPopulator;
import io.mrkuhne.mezo.support.populator.PausePopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.Pageable;
import org.springframework.test.context.ActiveProfiles;

/**
 * "Most ne tanulj" (mezo-rrjxe, T15): the character team derives no observation for a paused day, and a feedback
 * answer given during a pause still moves the claim (an explicit act) but writes no observation.
 * Gated classes covered here: CharacterConferenceService, CharacterCouncilService, CharacterMonthlyService.
 */
@ActiveProfiles("companion-fake")
class LearningPauseCharacterIT extends AbstractIntegrationTest {

    private static final LocalDate DAY = LocalDate.of(2026, 8, 26);

    @Autowired private CharacterObservationService observations;
    @Autowired private CharacterFeedbackService feedback;
    @Autowired private CharacterObservationRepository observationRepository;
    @Autowired private CharacterReplyPopulator characters;
    @Autowired private FakeCompanionLlm llm;
    @Autowired private PausePopulator pauses;
    @Autowired private MealPopulator mealPopulator;
    @Autowired private CheckInPopulator checkInPopulator;
    @Autowired private UserPopulator users;

    private long observationCount(UUID owner) {
        return observationRepository.findByCreatedByOrderByDayDescCreatedAtDesc(owner, Pageable.unpaged()).size();
    }

    @Test
    void aPausedDayGetsNoObservationAndNoLlmCall_whileTheControlOwnerDoes() {
        UUID paused = users.createUser("lp-char-paused@test.local").getId();
        UUID control = users.createUser("lp-char-control@test.local").getId();
        pauses.closed(paused, DAY.atStartOfDay(LearningPauseService.ZONE).toInstant(),
                DAY.plusDays(1).atStartOfDay(LearningPauseService.ZONE).toInstant());

        for (UUID owner : java.util.List.of(paused, control)) {
            mealPopulator.createBareMeal(owner, DAY.minusDays(20), "lunch");
            checkInPopulator.createCheckIn(owner, DAY.minusDays(20), "07:30", 3, 3, "rendben");
        }

        int before = llm.completeCallCount();
        assertThat(observations.generateForDay(paused, DAY)).isZero();
        assertThat(llm.completeCallCount()).isEqualTo(before);

        assertThat(observations.generateForDay(control, DAY)).isEqualTo(1);
        assertThat(observationCount(paused)).isZero();
        assertThat(observationCount(control)).isEqualTo(1);
    }

    @Test
    void aFeedbackAnswerDuringAPause_stillMovesTheClaim_butWritesNoObservation() {
        UUID owner = users.createUser().getId();
        var claim = characters.claim(owner);
        var open = pauses.open(owner, Instant.now().minusSeconds(3600));

        var updated = feedback.apply(owner, claim.getId(), "TALAL", null);

        assertThat(updated.getConfidence()).isGreaterThan(claim.getConfidence());
        assertThat(observationCount(owner)).isZero();

        // control: once the pause is over the same kind of answer writes its observation again
        pauses.closeNow(open);
        feedback.apply(owner, claim.getId(), "TALAL", null);
        assertThat(observationCount(owner)).isEqualTo(1);
    }
}
