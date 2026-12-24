package io.mrkuhne.mezo.feature.capacity.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.assertj.core.api.Assertions.within;

import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Reason;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.CalendarEventPopulator;
import io.mrkuhne.mezo.support.populator.DailyMetricPopulator;
import io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.math.BigDecimal;
import io.mrkuhne.mezo.feature.wearable.entity.CalendarEventEntity;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import org.springframework.http.HttpStatus;
import io.mrkuhne.mezo.feature.wearable.repository.CalendarEventRepository;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;

/**
 * Boop B7 K1 (mezo-r36n9.17): the capacity day over real data. Fixtures hang off {@link #DAY} (a Monday), never off
 * the clock: the application clock is pinned to {@link #DAY} 07:00 in the owner zone. The day read never calls the
 * model, so a first read sees rule scores; it may start the background run, which can upgrade an upcoming event to
 * the fake model's score (mental 2 / social 1, "meeting") before a second read — a test reading twice plants
 * {@link FakeCompanionLlm#FAIL_COMPLETE} to keep the rule score.
 */
@ActiveProfiles("companion-fake")
@Import(CapacityDayServiceIT.PinnedClockConfig.class)
class CapacityDayServiceIT extends AbstractIntegrationTest {

    private static final LocalDate DAY = LocalDate.of(2026, 11, 23);
    private static final ZoneId BUD = ZoneId.of("Europe/Budapest");

    @TestConfiguration
    static class PinnedClockConfig {
        @Bean
        Clock capacityTestClock() {
            return Clock.fixed(DAY.atTime(7, 0).atZone(BUD).toInstant(), BUD);
        }
    }

    @Autowired private CapacityDayService service;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private CalendarEventPopulator calendarPopulator;
    @Autowired private SleepLogPopulator sleepPopulator;
    @Autowired private io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository sleepLogRows;
    @Autowired private DailyMetricPopulator metricPopulator;
    @Autowired private RecoveryPeriodPopulator recoveryPopulator;
    @Autowired private TrainPopulator trainPopulator;
    @Autowired private CalendarEventRepository calendarEvents;

    private void meeting(UUID owner, LocalDate date, String title, String startUtc, String endUtc) {
        calendarPopulator.createEvent(owner, date, title,
            Instant.parse(date + "T" + startUtc + ":00Z"), Instant.parse(date + "T" + endUtc + ":00Z"));
    }

    /** A meeting with four attendees: the rule scores it a "meeting" (mental by length, social 2). */
    private void withPeople(UUID owner, LocalDate date, String title, String startUtc, String endUtc) {
        CalendarEventEntity e = calendarPopulator.createEvent(owner, date, title,
            Instant.parse(date + "T" + startUtc + ":00Z"), Instant.parse(date + "T" + endUtc + ":00Z"));
        e.setAttendeeCount(4);
        calendarEvents.saveAndFlush(e);
    }

    @Test
    void packedDayIsTulSok() {
        UUID owner = databasePopulator.populateUser("cap-day1@test.local");
        trainPopulator.createGymSlot(owner, 0, "17:30"); // Monday
        sleepPopulator.createSleepLog(owner, DAY, new BigDecimal("6.0"), 3);
        withPeople(owner, DAY, "Tervezés", "08:00", "12:00"); // the 4-hour block
        withPeople(owner, DAY, "Egyeztetés", "13:00", "14:00");
        withPeople(owner, DAY, "Átadó", "15:00", "16:00");

        CapacityDay day = service.day(owner, DAY);

        assertThat(day.verdict()).isEqualTo("túl sok");
        assertThat(day.ratio()).isGreaterThan(1.0);
        assertThat(day.calendarKnown()).isTrue();
        assertThat(day.tanulo()).isTrue();
        assertThat(day.demand().items()).extracting(DemandCalculator.DemandItem::kind).contains("meeting", "training");
        assertThat(day.reasonFacts()).contains("3 megbeszélés délután").contains(" · ");
    }

    @Test
    void noCalendarStillGivesVerdictAndSaysSo() {
        UUID owner = databasePopulator.populateUser("cap-day2@test.local");
        trainPopulator.createGymSlot(owner, 0, "17:30");
        sleepPopulator.createSleepLog(owner, DAY, new BigDecimal("5.5"), 2);

        CapacityDay day = service.day(owner, DAY);

        assertThat(day.calendarKnown()).isFalse();
        assertThat(day.verdict()).isNotNull();
        assertThat(day.demand().items()).extracting(DemandCalculator.DemandItem::kind).containsExactly("training");
        assertThat(day.capacity().factors()).extracting(CapacityCalculator.Factor::key).contains("sleep");
        assertThat(day.reasonFacts()).contains("rövid éjszaka");
    }

    @Test
    void recoveryPeriodFloorsCapacity() {
        UUID owner = databasePopulator.populateUser("cap-day3@test.local");
        recoveryPopulator.open(owner, Reason.ILLNESS, DAY.minusDays(1), io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity.Estimate.FEW_DAYS);

        CapacityDay day = service.day(owner, DAY);

        assertThat(day.capacity().factors()).extracting(CapacityCalculator.Factor::key).containsExactly("recovery");
        // default base 6.0 units x headroom 1.25 x recovery 0.6
        assertThat(day.capacity().units()).isCloseTo(4.5, within(1e-9));
        assertThat(day.reasonFacts()).contains("kímélő mód");
    }

    @Test
    void weekReturnsSevenDaysMondayFirst() {
        UUID owner = databasePopulator.populateUser("cap-day4@test.local");
        meeting(owner, DAY.plusDays(2), "Heti sync", "09:00", "10:00");

        List<CapacityDay> week = service.week(owner, DAY);

        assertThat(week).hasSize(7);
        assertThat(week).extracting(CapacityDay::date)
            .containsExactly(DAY, DAY.plusDays(1), DAY.plusDays(2), DAY.plusDays(3), DAY.plusDays(4), DAY.plusDays(5),
                DAY.plusDays(6));
        assertThat(week.get(2).demand().units()).isGreaterThan(0);
        assertThat(week.get(0).demand().units()).isZero();
    }

    @Test
    void theNightPulseIsTheFactorWhenNoRestingPulseArrives() {
        // A ring (mezo-r36n9.526): five earlier nights with their own pulse, no resting pulse anywhere. Invented figures.
        UUID owner = databasePopulator.populateUser("cap-nightpulse@test.local");
        for (int i = 5; i >= 0; i--) {
            var night = sleepPopulator.createSleepLog(owner, DAY.minusDays(i), new BigDecimal("8.0"), 4);
            night.setSleepingHr(i == 0 ? 60 : 52);
            sleepLogRows.saveAndFlush(night);
        }

        CapacityDay day = service.day(owner, DAY);

        CapacityCalculator.Factor rhr = day.capacity().factors().stream()
            .filter(f -> f.key().equals("rhr")).findFirst().orElseThrow();
        assertThat(rhr.label()).isEqualTo("Éjszakai pulzus");
        assertThat(rhr.effect()).isEqualTo(-1);   // 8 beats above the nights' usual
    }

    @Test
    void fourEarlierNightsAreNotAPulseBaselineYet() {
        UUID owner = databasePopulator.populateUser("cap-nightpulse4@test.local");
        for (int i = 4; i >= 0; i--) {
            var night = sleepPopulator.createSleepLog(owner, DAY.minusDays(i), new BigDecimal("8.0"), 4);
            night.setSleepingHr(52);
            sleepLogRows.saveAndFlush(night);
        }

        CapacityDay day = service.day(owner, DAY);

        assertThat(day.capacity().factors()).extracting(CapacityCalculator.Factor::key).doesNotContain("rhr");
    }

    @Test
    void aNightPulseIsNotComparedToRestingPulses() {
        // Watch days with a resting pulse, then the first ring night: no baseline of its own kind, so no factor.
        UUID owner = databasePopulator.populateUser("cap-kinds@test.local");
        for (int i = 10; i >= 1; i--) {
            metricPopulator.createDay(owner, DAY.minusDays(i), 8000, 62);
        }
        var night = sleepPopulator.createSleepLog(owner, DAY, new BigDecimal("8.0"), 4);
        night.setSleepingHr(50);
        sleepLogRows.saveAndFlush(night);

        CapacityDay day = service.day(owner, DAY);

        assertThat(day.capacity().factors()).extracting(CapacityCalculator.Factor::key).doesNotContain("rhr");
    }

    @Test
    void baseIsTheMedianOfFullDaysAndStillLearningWithoutLabels() {
        UUID owner = databasePopulator.populateUser("cap-day5@test.local");
        // 14 full days (sleep + metric), one calendar hour each
        for (int i = 1; i <= 14; i++) {
            LocalDate d = DAY.minusDays(i);
            sleepPopulator.createSleepLog(owner, d, new BigDecimal("8.0"), 4);
            metricPopulator.createDay(owner, d, 8000, 55);
            meeting(owner, d, "Napi", "09:00", "10:00");
        }
        sleepPopulator.createSleepLog(owner, DAY, new BigDecimal("8.0"), 4);

        CapacityDay day = service.day(owner, DAY);

        assertThat(day.fullDays()).isEqualTo(14);
        assertThat(day.labelledDays()).isZero();
        assertThat(day.tanulo()).isTrue(); // no labels yet
        // history is rule-scored (no attendees: a focus hour, mental 2 -> 2/3 unit a day): base 2/3 x headroom 1.25
        assertThat(day.capacity().units()).isCloseTo(2.0 / 3 * 1.25, within(1e-9));
    }

    @Test
    void eventCrossingMidnightCountsOnlyItsOwnHoursOnEachDay() {
        UUID owner = databasePopulator.populateUser("cap-day6@test.local");
        Instant start = DAY.atTime(22, 0).atZone(BUD).toInstant();
        Instant end = DAY.plusDays(1).atTime(2, 0).atZone(BUD).toInstant();
        // the phone sends an event on every day it touches, with its full span
        String title = "Éjszakai átállás " + FakeCompanionLlm.FAIL_COMPLETE; // the rule score stays
        calendarPopulator.createEvent(owner, DAY, title, start, end);
        calendarPopulator.createEvent(owner, DAY.plusDays(1), title, start, end);

        // 4 h, nobody else: rule mental 3 = 1 unit an hour; each day carries its own 2 h
        assertThat(service.day(owner, DAY).demand().units()).isCloseTo(2.0, within(1e-9));
        assertThat(service.day(owner, DAY.plusDays(1)).demand().units()).isCloseTo(2.0, within(1e-9));
    }

    @Test
    void weekRejectsADayThatIsNotMonday() {
        UUID owner = databasePopulator.populateUser("cap-day7@test.local");
        // the finding asked for IllegalArgumentException; ArchUnit routes app errors through the typed one
        assertThatThrownBy(() -> service.week(owner, DAY.plusDays(1)))
            .isInstanceOf(SystemRuntimeErrorException.class)
            .satisfies(e -> assertThat(((SystemRuntimeErrorException) e).getStatus()).isEqualTo(HttpStatus.BAD_REQUEST));
    }

    @Test
    void pastDaysCountLoggedSessionsOnly() {
        UUID owner = databasePopulator.populateUser("cap-day8@test.local");
        trainPopulator.createGymSlot(owner, 0, "17:30"); // Mondays

        List<CapacityDay> lastWeek = service.week(owner, DAY.minusDays(7));
        CapacityDay today = service.day(owner, DAY);

        // last Monday's planned session was never logged: it did not happen
        assertThat(lastWeek.get(0).demand().items()).extracting(DemandCalculator.DemandItem::kind)
            .doesNotContain("training");
        assertThat(today.demand().items()).extracting(DemandCalculator.DemandItem::kind).contains("training");
    }
    /**
     * mezo-r36n9.185: he trains on a plan but logs few sessions. The base is sampled with the plan as planned, so an
     * ordinary planned gym day reads rendben, not szoros (spec §5.3) — before the fix the unlogged past made every
     * planned day tight and no session could ever be moved.
     */
    @Test
    void ordinaryPlannedGymDayReadsRendbenWhenPastSessionsWentUnlogged() {
        UUID owner = databasePopulator.populateUser("cap-day9@test.local");
        for (int dow = 0; dow < 7; dow++) {
            trainPopulator.createGymSlotAt(owner, dow, "07:00", DAY.minusDays(60).atStartOfDay(BUD).toInstant());
        }
        for (int i = 1; i <= 14; i++) {
            LocalDate d = DAY.minusDays(i);
            sleepPopulator.createSleepLog(owner, d, new BigDecimal("8.0"), 4);
            metricPopulator.createDay(owner, d, 8000, 55);
            meeting(owner, d, "Napi " + FakeCompanionLlm.FAIL_COMPLETE, "09:00", "10:00");
        }
        meeting(owner, DAY, "Napi " + FakeCompanionLlm.FAIL_COMPLETE, "09:00", "10:00");

        CapacityDay day = service.day(owner, DAY);

        assertThat(day.demand().items()).extracting(DemandCalculator.DemandItem::kind).contains("training");
        assertThat(day.verdict()).isEqualTo("rendben");
        assertThat(day.ratio()).isCloseTo(0.8, within(1e-6));
    }
}
