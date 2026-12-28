package io.mrkuhne.mezo.feature.proactive;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.service.BoopDayContext;
import io.mrkuhne.mezo.feature.companion.service.ContextSnapshotAssembler;
import io.mrkuhne.mezo.feature.proactive.service.MemoirGenerator;
import io.mrkuhne.mezo.feature.proactive.service.WeeklyReviewGenerator;
import io.mrkuhne.mezo.feature.proactive.service.WeeklySuggestionGenerator;
import io.mrkuhne.mezo.feature.train.entity.SportSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.SportSessionRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.DailySummaryPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.math.BigDecimal;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;

/**
 * mezo-r36n9.581: a logged movement (also one that is not in the plan) reaches every text the AI is given, by its
 * Hungarian name with its time, length, effort and calories.
 */
@ActiveProfiles("companion-fake")
class LoggedSportReachesAiIT extends AbstractIntegrationTest {

    private static final LocalDate WEEK_START = LocalDate.of(2026, 9, 7).with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
    private static final LocalDate DAY = WEEK_START.plusDays(2);
    private static final String SKIING = "síelés 12:25, 70 perc, intenzitás 6/10, 480 kcal";

    @Autowired private BoopDayContext dayContext;
    @Autowired private ContextSnapshotAssembler snapshot;
    @Autowired private MemoirGenerator memoir;
    @Autowired private WeeklyReviewGenerator review;
    @Autowired private WeeklySuggestionGenerator suggestion;
    @Autowired private SportSessionRepository sports;
    @Autowired private DailySummaryPopulator summaries;
    @Autowired private UserPopulator users;

    private UUID owner(String... kinds) {
        UUID owner = users.createUser().getId();
        String[] times = {"12:25", "09:10"};
        for (int i = 0; i < kinds.length; i++) {
            SportSessionEntity s = new SportSessionEntity();
            s.setCreatedBy(owner);
            s.setSport(kinds[i]);
            s.setDate(DAY);
            s.setTime(times[i]);
            s.setDurationMin(i == 0 ? 70 : 33);
            s.setRpe(i == 0 ? new BigDecimal("6.0") : null);
            s.setKcal(i == 0 ? 480 : null);
            sports.saveAndFlush(s);
        }
        return owner;
    }

    @Test
    void theChatSeesWhatWasDoneToday_inClockOrder_andOnTheNextDays() {
        UUID owner = owner("skiing", "walking");

        assertThat(dayContext.render(dayContext.assemble(owner, DAY)))
            .contains("Elvégzett edzés, sport és mozgás ma: séta 09:10, 33 perc; " + SKIING + ".");
        assertThat(dayContext.renderRecent(owner, dayContext.assemble(owner, DAY.plusDays(1)))).contains(SKIING);
    }

    @Test
    void aDayWithNothingLoggedSaysSo() {
        assertThat(dayContext.render(dayContext.assemble(owner(), DAY)))
            .contains("Elvégzett edzés, sport és mozgás ma: nincs beírva.");
    }

    @Test
    void theSnapshotNamesTodaysMovement_andNeverTheRawKind() {
        assertThat(snapshot.render(owner("skiing"), DAY))
            .contains("sport: 1 alkalom (" + SKIING + ")")
            .contains("sport és futás napra: " + DAY + " Sze " + SKIING)
            .doesNotContain("skiing");
    }

    @Test
    void theWeeklyTextsKnowTheWeeksMovements() {
        UUID owner = owner("skiing");
        summaries.summary(owner, DAY, "Szerdán jó nap volt.");

        assertThat(memoir.gather(owner, WEEK_START).payload()).contains("- " + DAY + " szerda: " + SKIING);
        WeeklyReviewGenerator.WeeklyReviewGather week = review.gather(owner, WEEK_START);
        assertThat(week.payload()).contains("- " + DAY + " szerda: " + SKIING);
        assertThat(week.weekFacts()).contains("70 perc");
        assertThat(suggestion.gather(owner, WEEK_START.plusWeeks(1))).contains("egyéb sport: 1 alkalom (síelés, 70 perc)");
    }
}
