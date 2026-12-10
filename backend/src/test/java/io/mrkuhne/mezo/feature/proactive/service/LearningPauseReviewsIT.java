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
 * "Most ne tanulj" (mezo-rrjxe, T14): a partly paused week still gets its review, minus the paused day's notes; only a week paused end to end is skipped.
 * Driven on the lesson writer and the weekly-review generator (the choke points the Monday jobs call); the
 * control week right next to the paused one is processed normally.
 * Gated classes covered here: DayReviewWarmupJob, MemoirJob, PredictionJob, ProfileAssemblerJob, QuarterlyReviewJob, WeeklySuggestionJob.
 */
@ActiveProfiles("companion-fake")
class LearningPauseReviewsIT extends AbstractIntegrationTest {

    private static final LocalDate PAUSED_WEEK = LocalDate.now()
            .with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY)).minusWeeks(2);
    private static final LocalDate CONTROL_WEEK = PAUSED_WEEK.plusWeeks(1);

    @Autowired private WeeklyLessonService lessons;
    @Autowired private WeeklyReviewGenerator reviews;
    @Autowired private PausePopulator pauses;
    @Autowired private io.mrkuhne.mezo.support.populator.JournalPopulator journal;
    @Autowired private io.mrkuhne.mezo.support.populator.CheckInPopulator checkIns;
    @Autowired private UserPopulator users;

    private static LessonProposal lesson() {
        return new LessonProposal("Edzés után korábban fekszel.", "train", "3 edzésnap", null);
    }

    @Test
    void aWeekWithOnePausedDayStillGetsItsReviewAndLessons_withoutThatDaysNotes() {
        UUID owner = users.createUser().getId();
        LocalDate pausedDay = PAUSED_WEEK.plusDays(2);
        LocalDate keptDay = PAUSED_WEEK.plusDays(3);
        pauses.closed(owner, pausedDay.atTime(9, 0).atZone(LearningPauseService.ZONE).toInstant(),
                pausedDay.atTime(10, 0).atZone(LearningPauseService.ZONE).toInstant());
        journal.createEntry(owner, pausedDay, "Titkos kajaktúra a tóparton.", "quickinput");
        journal.createEntry(owner, keptDay, "Hegymászás a Tátrában, remek nap.", "quickinput");
        checkIns.createCheckIn(owner, keptDay, "08:00", 4, 2, "Jó nap.");

        var gather = reviews.gather(owner, PAUSED_WEEK);
        assertThat(gather).isNotNull();
        assertThat(gather.payload()).contains("Hegymászás a Tátrában").doesNotContain("Titkos kajaktúra");
        assertThat(reviews.generate(owner, PAUSED_WEEK)).isNotNull();
        assertThat(lessons.propose(owner, PAUSED_WEEK, List.of(lesson()))).isEqualTo(1);
    }

    @Test
    void aWeekPausedEndToEndGetsNoLessonsAndNoReview() {
        UUID owner = users.createUser().getId();
        pauses.closed(owner, CONTROL_WEEK.atStartOfDay(LearningPauseService.ZONE).toInstant(),
                CONTROL_WEEK.plusDays(7).atStartOfDay(LearningPauseService.ZONE).toInstant());
        checkIns.createCheckIn(owner, CONTROL_WEEK.plusDays(1), "08:00", 4, 2, "Jó nap.");

        assertThat(lessons.propose(owner, CONTROL_WEEK, List.of(lesson()))).isZero();
        assertThat(reviews.generate(owner, CONTROL_WEEK)).isNull();
    }
}
