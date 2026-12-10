package io.mrkuhne.mezo.feature.proactive.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.proactive.service.WeeklyLessonService.LessonProposal;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.PausePopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;

/**
 * "Most ne tanulj" (mezo-rrjxe, T14): a persisted review artifact is never produced over a week a pause touched.
 * Driven on the lesson writer and the weekly-review generator (the choke points the Monday jobs call); the
 * control week right next to the paused one is processed normally.
 */
@ActiveProfiles("companion-fake")
class LearningPauseReviewsIT extends AbstractIntegrationTest {

    private static final LocalDate PAUSED_WEEK = LocalDate.now()
            .with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY)).minusWeeks(2);
    private static final LocalDate CONTROL_WEEK = PAUSED_WEEK.plusWeeks(1);

    @Autowired private WeeklyLessonService lessons;
    @Autowired private WeeklyReviewGenerator reviews;
    @Autowired private PausePopulator pauses;
    @Autowired private UserPopulator users;

    private static LessonProposal lesson() {
        return new LessonProposal("Edzés után korábban fekszel.", "train", "3 edzésnap", null);
    }

    @Test
    void noLessonsAreProposedAndNoReviewIsGeneratedForAWeekAPauseTouched_butTheControlWeekIsProcessed() {
        UUID owner = users.createUser().getId();
        LocalDate midWeek = PAUSED_WEEK.plusDays(2);
        pauses.closed(owner, midWeek.atTime(9, 0).atZone(LearningPauseService.ZONE).toInstant(),
                midWeek.atTime(10, 0).atZone(LearningPauseService.ZONE).toInstant());

        assertThat(lessons.propose(owner, PAUSED_WEEK, List.of(lesson()))).isZero();
        assertThat(reviews.generate(owner, PAUSED_WEEK)).isNull();

        assertThat(lessons.propose(owner, CONTROL_WEEK, List.of(lesson()))).isEqualTo(1);
    }
}
