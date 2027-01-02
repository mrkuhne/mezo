package io.mrkuhne.mezo.feature.wearable;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.DaytimeSleepIn;
import io.mrkuhne.mezo.api.dto.Hypnogram;
import io.mrkuhne.mezo.api.dto.IngestResult;
import io.mrkuhne.mezo.api.dto.SleepNightIn;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepLogSavedEvent;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepNightCorrectedEvent;
import io.mrkuhne.mezo.feature.wearable.service.WearableSleepService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.IntStream;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.event.ApplicationEvents;
import org.springframework.test.context.event.RecordApplicationEvents;
import org.springframework.transaction.annotation.Transactional;

@Transactional
@RecordApplicationEvents
class WearableSleepServiceIT extends AbstractIntegrationTest {

    private static final LocalDate TODAY = LocalDate.parse("2026-11-09");

    @Autowired private WearableSleepService service;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private ApplicationEvents events;

    private static SleepNightIn night(LocalDate date, int deep) {
        return new SleepNightIn().externalId("hk-night-" + date).date(date).bedtime("23:40").wakeup("06:50")
            .durationH(new BigDecimal("6.83")).inBedMin(430).awakeMin(22).lightMin(228).remMin(98).deepMin(deep)
            .hypnogram(new Hypnogram().bucketMin(5).stages("LLLLDDRR")).sourceApp("Sleep Cycle").sleepingHr(52);
    }

    private static List<SleepNightIn> nightsEndingOn(LocalDate last, int count) {
        return IntStream.range(0, count).mapToObj(i -> night(last.minusDays(count - 1 - i), 80)).toList();
    }

    private List<Map<String, Object>> rows(UUID user) {
        return jdbc.queryForList(
            "select source, source_app, sleeping_hr, deep_min, hypnogram::text as hyp from sleep_log where created_by = ? order by date", user);
    }

    @Test
    void firstIngestInsertsOneRowPerNight() {
        UUID user = databasePopulator.populateUser("a@test.local");
        IngestResult r = service.ingest(user, nightsEndingOn(TODAY, 3), TODAY);
        assertThat(r.getInserted()).isEqualTo(3);
        assertThat(r.getUpdated()).isZero();
        assertThat(rows(user)).hasSize(3).allSatisfy(row -> {
            assertThat(row.get("source")).isEqualTo("apple_health");
            assertThat(row.get("deep_min")).isEqualTo(80);
            assertThat((String) row.get("hyp")).contains("LLLLDDRR");
            assertThat(row.get("source_app")).isEqualTo("Sleep Cycle");
            assertThat(row.get("sleeping_hr")).isEqualTo(52);
        });
    }

    @Test
    void resendingSameNightsUpdatesNotDuplicates() {
        UUID user = databasePopulator.populateUser("a@test.local");
        service.ingest(user, nightsEndingOn(TODAY, 3), TODAY);
        List<SleepNightIn> changed = nightsEndingOn(TODAY, 3).stream().map(n -> n.deepMin(95)).toList();
        IngestResult r = service.ingest(user, changed, TODAY);
        assertThat(r.getInserted()).isZero();
        assertThat(r.getUpdated()).isEqualTo(3);
        assertThat(rows(user)).hasSize(3).allSatisfy(row -> assertThat(row.get("deep_min")).isEqualTo(95));
    }

    @Test
    void sameExternalIdForAnotherUserIsSeparate() {
        UUID a = databasePopulator.populateUser("a@test.local");
        UUID b = databasePopulator.populateUser("b@test.local");
        service.ingest(a, nightsEndingOn(TODAY, 3), TODAY);
        IngestResult r = service.ingest(b, nightsEndingOn(TODAY, 3), TODAY);
        assertThat(r.getInserted()).isEqualTo(3);
        assertThat(rows(a)).hasSize(3);
        assertThat(rows(b)).hasSize(3);
    }

    @Test
    void backfillPublishesAtMostOneSleepEvent() {
        UUID user = databasePopulator.populateUser("a@test.local");
        service.ingest(user, nightsEndingOn(TODAY.minusDays(1), 60), TODAY);
        assertThat(events.stream(SleepLogSavedEvent.class)).hasSize(1)
            .first().extracting(SleepLogSavedEvent::date).isEqualTo(TODAY.minusDays(1));
    }

    @Test
    void oldBackfillPublishesNoSleepEvent() {
        UUID user = databasePopulator.populateUser("a@test.local");
        service.ingest(user, nightsEndingOn(TODAY.minusDays(10), 60), TODAY);
        assertThat(events.stream(SleepLogSavedEvent.class)).isEmpty();
    }

    @Test
    void resendOfRecentNightPublishesNoNewEvent() {
        UUID user = databasePopulator.populateUser("a@test.local");
        service.ingest(user, nightsEndingOn(TODAY, 2), TODAY);
        events.clear();
        service.ingest(user, nightsEndingOn(TODAY, 2), TODAY);
        assertThat(events.stream(SleepLogSavedEvent.class)).isEmpty();
    }

    /** A ring's app writes a night twice for a while, so its first version can be hours off (mezo-r36n9.595). */
    @Test
    void aCorrectedNightOfTodayIsAnnounced() {
        UUID user = databasePopulator.populateUser("a@test.local");
        service.ingest(user, List.of(night(TODAY, 80)), TODAY);

        service.ingest(user, List.of(night(TODAY, 80).durationH(new BigDecimal("6.10"))), TODAY);

        assertThat(events.stream(SleepNightCorrectedEvent.class)).singleElement()
            .isEqualTo(new SleepNightCorrectedEvent(user, TODAY));
    }

    @Test
    void aFewMinutesOfDifferenceOrAnEarlierNightIsNoCorrection() {
        UUID user = databasePopulator.populateUser("a@test.local");
        service.ingest(user, nightsEndingOn(TODAY, 2), TODAY);

        service.ingest(user, List.of(night(TODAY.minusDays(1), 80).durationH(new BigDecimal("4.00")),
            night(TODAY, 80).durationH(new BigDecimal("6.70"))), TODAY);

        assertThat(events.stream(SleepNightCorrectedEvent.class)).isEmpty();
    }

    /** Nobody sleeps longer than the time between lying down and getting up. */
    @Test
    void aNightLongerThanItsOwnTimeInBedIsCutToIt() {
        UUID user = databasePopulator.populateUser("a@test.local");

        service.ingest(user, List.of(night(TODAY, 160).durationH(new BigDecimal("11.40"))), TODAY);

        // 23:40 to 06:50 is 430 minutes, 22 of them awake
        assertThat(jdbc.queryForMap("select duration_h, light_min, rem_min, deep_min, awake_min from sleep_log "
            + "where created_by = ?", user)).satisfies(row -> {
                assertThat((BigDecimal) row.get("duration_h")).isEqualByComparingTo("6.80");
                assertThat(row.get("light_min")).isNull();
                assertThat(row.get("rem_min")).isNull();
                assertThat(row.get("deep_min")).isNull();
                assertThat(row.get("awake_min")).isEqualTo(22);
            });
    }

    /** The clocks going back make a real night an hour longer than its two clock times say. */
    @Test
    void aNightOfTheAutumnClockChangeStaysAsItIs() {
        UUID user = databasePopulator.populateUser("a@test.local");

        LocalDate clocksBack = LocalDate.of(2026, 10, 25);
        service.ingest(user, List.of(night(clocksBack, 80).durationH(new BigDecimal("8.00"))), clocksBack);

        assertThat(jdbc.queryForObject("select duration_h from sleep_log where created_by = ?", BigDecimal.class, user))
            .isEqualByComparingTo("8.00");
    }

    /** On every other night that extra hour is a mistake like any other. */
    @Test
    void anHourTooMuchIsCutOnAnOrdinaryNight() {
        UUID user = databasePopulator.populateUser("a@test.local");
        LocalDate ordinary = LocalDate.of(2026, 10, 24);

        service.ingest(user, List.of(night(ordinary, 80).durationH(new BigDecimal("8.00"))), ordinary);

        assertThat(jdbc.queryForObject("select duration_h from sleep_log where created_by = ?", BigDecimal.class, user))
            .isEqualByComparingTo("6.80");
    }

    /** „24:00" is a clock time the contract lets through; it must not refuse the whole batch. */
    @Test
    void anUnreadableClockTimeLeavesTheNightAsItIs() {
        UUID user = databasePopulator.populateUser("a@test.local");

        service.ingest(user, List.of(night(TODAY, 80).bedtime("24:00")), TODAY);

        assertThat(live(user)).hasSize(1);
    }

    @Test
    void overCapIsRejected() {
        UUID user = databasePopulator.populateUser("a@test.local");
        assertThatThrownBy(() -> service.ingest(user, nightsEndingOn(TODAY, 101), TODAY))
            .isInstanceOf(SystemRuntimeErrorException.class)
            .hasMessageContaining("WEARABLE_BATCH_TOO_LARGE");
    }

    // --- a daytime sleep is not a night (mezo-r36n9.618) ---

    private static DaytimeSleepIn daytime(LocalDate date, String start, String end, int asleepMin) {
        return new DaytimeSleepIn().date(date).start(start).end(end).asleepMin(asleepMin).sourceApp("Oura");
    }

    private List<String> daytimes(UUID user) {
        return jdbc.queryForList("select date || ' ' || to_char(start_time, 'HH24:MI') || ' ' || to_char(end_time, 'HH24:MI')"
            + " || ' ' || asleep_min from daytime_sleep where created_by = ? and is_deleted = false order by date, start_time",
            String.class, user);
    }

    private List<String> nightDates(UUID user) {
        return jdbc.queryForList("select date::text from sleep_log where created_by = ? and is_deleted = false order by date",
            String.class, user);
    }

    private void storedNight(UUID user, LocalDate date, String bedtime, String wakeup, Integer quality) {
        jdbc.update("insert into sleep_log (created_by, date, bedtime, wakeup, duration_h, source, external_id, quality)"
            + " values (?, ?, ?, ?, 4.83, 'apple_health', ?, ?)", user, date, bedtime, wakeup, "hk-night-" + date, quality);
    }

    @Test
    void theDaytimeSleepsOfTheDaysAreWhatWasSentLast() {
        UUID user = databasePopulator.populateUser("a@test.local");
        service.replaceDaytime(user, TODAY.minusDays(1), TODAY, List.of(daytime(TODAY.minusDays(1), "13:10", "14:00", 45),
            daytime(TODAY, "15:20", "17:05", 95)));
        service.replaceDaytime(user, TODAY, TODAY, List.of(daytime(TODAY, "15:20", "17:30", 118)));
        assertThat(daytimes(user)).containsExactly("2026-11-08 13:10 14:00 45", "2026-11-09 15:20 17:30 118");

        service.replaceDaytime(user, TODAY, TODAY, List.of());
        assertThat(daytimes(user)).containsExactly("2026-11-08 13:10 14:00 45");
    }

    /** The phone sends the same days at every sync: nothing may look changed, or his day is read again each time. */
    @Test
    void theSameDaytimeSleepsSentAgainWriteNothing() {
        UUID user = databasePopulator.populateUser("a@test.local");
        List<DaytimeSleepIn> same = List.of(daytime(TODAY, "15:20", "17:05", 95));
        service.replaceDaytime(user, TODAY, TODAY, same);
        // ctid moves with every update, xmin does not inside one transaction
        String version = "select ctid::text || id from daytime_sleep where created_by = ?";
        String before = jdbc.queryForObject(version, String.class, user);

        service.replaceDaytime(user, TODAY, TODAY, same);

        assertThat(jdbc.queryForList(version, String.class, user)).containsExactly(before);
    }

    /** The afternoon sleep that was told as the night of that day: the first sync of the new app puts it right. */
    @Test
    void aNightWithDaytimeHoursIsTakenOutWhenTheDaytimeSleepsArrive() {
        UUID user = databasePopulator.populateUser("a@test.local");
        storedNight(user, TODAY.minusDays(1), "15:20", "20:45", null);
        storedNight(user, TODAY, "00:10", "06:50", null);
        storedNight(user, TODAY.minusDays(5), "15:20", "20:45", null); // outside the days that were sent

        service.replaceDaytime(user, TODAY.minusDays(1), TODAY, List.of(daytime(TODAY.minusDays(1), "15:20", "20:45", 290)));

        assertThat(nightDates(user)).containsExactly("2026-11-04", "2026-11-09");
        assertThat(daytimes(user)).containsExactly("2026-11-08 15:20 20:45 290");
    }

    /** Left as a row of his own it would count as a night still, in every average. */
    @Test
    void aRatedDaytimeNightIsTakenOutToo() {
        UUID user = databasePopulator.populateUser("a@test.local");
        storedNight(user, TODAY, "15:20", "20:45", 4);

        service.replaceDaytime(user, TODAY, TODAY, List.of(daytime(TODAY, "15:20", "20:45", 290)));

        assertThat(nightDates(user)).isEmpty();
        assertThat(daytimes(user)).containsExactly("2026-11-09 15:20 20:45 290");
        assertThat(jdbc.queryForObject("select quality from sleep_log where created_by = ?", Integer.class, user)).isEqualTo(4);
    }

    /** The real night of the day is stored, and the older app now takes the afternoon for it, in a window. */
    @Test
    void anOlderAppsWindowKeepsTheRealNightOfTheDay() {
        UUID user = databasePopulator.populateUser("a@test.local");
        storedNight(user, TODAY, "00:10", "06:50", null);

        service.ingest(user, List.of(night(TODAY, 80).bedtime("15:20").wakeup("20:45").durationH(new BigDecimal("4.83"))),
            TODAY, TODAY.minusDays(1), TODAY);

        assertThat(nightDates(user)).containsExactly("2026-11-09");
        assertThat(daytimes(user)).containsExactly("2026-11-09 15:20 20:45 290");
    }

    @Test
    void aLongerVersionOfTheSameDaytimeSleepReplacesIt() {
        UUID user = databasePopulator.populateUser("a@test.local");
        SleepNightIn afternoon = night(TODAY, 80).durationH(new BigDecimal("1.00")).wakeup("17:05");
        service.ingest(user, List.of(afternoon.bedtime("15:40")), TODAY);
        service.ingest(user, List.of(afternoon.bedtime("15:20")), TODAY);
        assertThat(daytimes(user)).containsExactly("2026-11-09 15:20 17:05 60");
    }

    // what he writes in himself

    private static io.mrkuhne.mezo.api.dto.LogSleepRequest typed(String start, String end, String hours) {
        return io.mrkuhne.mezo.api.dto.LogSleepRequest.builder().date(TODAY).bedtime(start).wakeup(end)
            .durationH(new BigDecimal(hours)).quality(7).build();
    }

    @Test
    void anAfternoonHeWritesInIsNoNight() {
        UUID user = databasePopulator.populateUser("a@test.local");
        sleepLogService.log(user, manual(TODAY, 8, null, null));

        var answer = sleepLogService.log(user, typed("13:10", "14:40", "1.5"));

        assertThat(answer.getId()).isNotNull();
        assertThat(answer.getBedtime()).isEqualTo("13:10");
        assertThat(live(user)).singleElement().satisfies(row -> {
            assertThat(row.get("bedtime")).isEqualTo("22:00"); // the night he wrote in is untouched
            assertThat(((Number) row.get("quality")).intValue()).isEqualTo(8);
        });
        assertThat(daytimes(user)).containsExactly("2026-11-09 13:10 14:40 90");
        assertThat(events.stream(SleepLogSavedEvent.class)).hasSize(1); // the night's own
    }

    /** The phone does not know of it, so its next sync must not take it away; what was measured is the better version. */
    @Test
    void whatHeWroteInStaysUntilTheSameSleepIsMeasured() {
        UUID user = databasePopulator.populateUser("a@test.local");
        sleepLogService.log(user, typed("13:10", "14:40", "1.5"));
        service.replaceDaytime(user, TODAY, TODAY, List.of(daytime(TODAY, "17:00", "17:30", 25)));
        assertThat(daytimes(user)).containsExactly("2026-11-09 13:10 14:40 90", "2026-11-09 17:00 17:30 25");

        List<DaytimeSleepIn> measured = List.of(daytime(TODAY, "13:20", "14:35", 70), daytime(TODAY, "17:00", "17:30", 25));
        service.replaceDaytime(user, TODAY, TODAY, measured);
        assertThat(daytimes(user)).containsExactly("2026-11-09 13:20 14:35 70", "2026-11-09 17:00 17:30 25");

        sleepLogService.log(user, typed("13:10", "14:40", "1.5"));
        assertThat(daytimes(user)).containsExactly("2026-11-09 13:20 14:35 70", "2026-11-09 17:00 17:30 25");
    }

    @Test
    void theSameAfternoonWrittenInAgainIsCorrected() {
        UUID user = databasePopulator.populateUser("a@test.local");
        sleepLogService.log(user, typed("13:10", "14:40", "1.5"));
        sleepLogService.log(user, typed("13:30", "14:40", "1.17"));
        assertThat(daytimes(user)).containsExactly("2026-11-09 13:30 14:40 70");
    }

    /** A phone with the old app goes on sending it as a night until the new one is installed. */
    @Test
    void anOlderAppsDaytimeNightIsKeptAsADaytimeSleep() {
        UUID user = databasePopulator.populateUser("a@test.local");
        storedNight(user, TODAY, "15:20", "20:45", null);
        SleepNightIn afternoon = night(TODAY, 80).bedtime("15:20").wakeup("20:45").durationH(new BigDecimal("4.83"));

        service.ingest(user, List.of(night(TODAY.minusDays(1), 80), afternoon), TODAY);
        service.ingest(user, List.of(afternoon), TODAY);

        assertThat(nightDates(user)).containsExactly("2026-11-08");
        assertThat(daytimes(user)).containsExactly("2026-11-09 15:20 20:45 290");
        assertThat(events.stream(SleepLogSavedEvent.class).map(SleepLogSavedEvent::date))
            .containsExactly(TODAY.minusDays(1)); // the real night, never the afternoon
    }

    @Test
    void daytimeSleepsOutsideTheirDaysOrBackwardsAreRejected() {
        UUID user = databasePopulator.populateUser("a@test.local");
        for (List<DaytimeSleepIn> wrong : List.of(List.of(daytime(TODAY.minusDays(1), "15:20", "17:05", 95)),
                List.of(daytime(TODAY, "17:05", "15:20", 95)),
                List.of(daytime(TODAY, "02:00", "08:00", 350)), // a night
                List.of(daytime(TODAY, "15:20", "17:05", 95), daytime(TODAY, "15:20", "17:30", 118)))) {
            assertThatThrownBy(() -> service.replaceDaytime(user, TODAY, TODAY, wrong))
                .isInstanceOf(SystemRuntimeErrorException.class).hasMessageContaining("WEARABLE_SLEEP_WINDOW_INVALID");
        }
        assertThat(daytimes(user)).isEmpty();
    }

    // --- one night per date (Boop B1) ---

    @Autowired private io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepLogService sleepLogService;

    @Autowired private jakarta.persistence.EntityManager entityManager;

    private List<Map<String, Object>> live(UUID user) {
        entityManager.flush(); // the web log saves a managed row without flushing
        return jdbc.queryForList("select * from sleep_log where created_by = ? and is_deleted = false order by date", user);
    }

    private static io.mrkuhne.mezo.api.dto.LogSleepRequest manual(LocalDate date, Integer quality, Integer pct, String source) {
        return io.mrkuhne.mezo.api.dto.LogSleepRequest.builder().date(date).bedtime("22:00").wakeup("06:00")
            .durationH(new BigDecimal("8.00")).quality(quality).sourceQualityPct(pct).source(source).build();
    }

    @Test
    void manualThenHealthEndsAsOneRowWithSensorTimesAndManualQuality() {
        UUID user = databasePopulator.populateUser("a@test.local");
        sleepLogService.log(user, manual(TODAY, 8, null, null));
        IngestResult r = service.ingest(user, List.of(night(TODAY, 80)), TODAY);
        assertThat(r.getInserted()).isZero();
        assertThat(r.getUpdated()).isEqualTo(1);
        assertThat(live(user)).hasSize(1).first().satisfies(row -> {
            assertThat(row.get("source")).isEqualTo("apple_health");
            assertThat(row.get("bedtime")).isEqualTo("23:40");
            assertThat(row.get("deep_min")).isEqualTo(80);
            assertThat(row.get("quality")).isEqualTo(8);
            assertThat(row.get("external_id")).isEqualTo("hk-night-" + TODAY);
        });
        assertThat(events.stream(SleepLogSavedEvent.class)).hasSize(1); // the manual log only
    }

    @Test
    void healthThenManualFillsOnlySubjectiveIncludingScreenshotPct() {
        UUID user = databasePopulator.populateUser("a@test.local");
        service.ingest(user, List.of(night(TODAY, 80)), TODAY);
        sleepLogService.log(user, manual(TODAY, 7, 82, "screenshot"));
        assertThat(live(user)).hasSize(1).first().satisfies(row -> {
            assertThat(row.get("source")).isEqualTo("apple_health");
            assertThat(row.get("bedtime")).isEqualTo("23:40");
            assertThat(row.get("quality")).isEqualTo(7);
            assertThat(row.get("source_quality_pct")).isEqualTo(82);
        });
        IngestResult again = service.ingest(user, List.of(night(TODAY, 90)), TODAY);
        assertThat(again.getUpdated()).isEqualTo(1);
        assertThat(live(user)).hasSize(1).first().satisfies(row -> {
            assertThat(row.get("deep_min")).isEqualTo(90);
            assertThat(row.get("quality")).isEqualTo(7);
            assertThat(row.get("source_quality_pct")).isEqualTo(82);
        });
    }

    @Test
    void secondManualEntryOnTheSameDateUpdatesInPlace() {
        UUID user = databasePopulator.populateUser("a@test.local");
        sleepLogService.log(user, manual(TODAY, 5, null, null));
        sleepLogService.log(user, manual(TODAY, 9, 70, "screenshot"));
        assertThat(live(user)).hasSize(1).first().satisfies(row -> {
            assertThat(row.get("quality")).isEqualTo(9);
            assertThat(row.get("source")).isEqualTo("screenshot");
        });
    }

    @Test
    void revivedExternalIdDoesNotTripEitherUniqueIndex() {
        UUID user = databasePopulator.populateUser("a@test.local");
        service.ingest(user, List.of(night(TODAY, 80)), TODAY);
        jdbc.update("update sleep_log set is_deleted = true where created_by = ?", user);
        sleepLogService.log(user, manual(TODAY, 6, null, null)); // a live manual row now owns the date
        IngestResult r = service.ingest(user, List.of(night(TODAY, 80)), TODAY);
        assertThat(r.getUpdated()).isEqualTo(1);
        assertThat(live(user)).hasSize(1).first().satisfies(row -> {
            assertThat(row.get("external_id")).isEqualTo("hk-night-" + TODAY);
            assertThat(row.get("quality")).isEqualTo(6);
        });
        assertThat(jdbc.queryForObject("select count(*) from sleep_log where created_by = ? and external_id is not null",
            Integer.class, user)).isEqualTo(1);
    }

    @Test
    void windowDeletionSoftDeletesMissingHealthNights() {
        UUID user = databasePopulator.populateUser("a@test.local");
        service.ingest(user, nightsEndingOn(TODAY, 5), TODAY);
        List<SleepNightIn> kept = nightsEndingOn(TODAY, 5).stream()
            .filter(n -> !n.getDate().equals(TODAY.minusDays(2))).toList();
        service.ingest(user, kept, TODAY, TODAY.minusDays(4), TODAY);
        assertThat(live(user)).hasSize(4).noneMatch(row -> row.get("date").toString().equals(TODAY.minusDays(2).toString()));
    }

    @Test
    void windowDeletionLeavesNightsOutsideTheWindowAndManualRows() {
        UUID user = databasePopulator.populateUser("a@test.local");
        service.ingest(user, nightsEndingOn(TODAY, 5), TODAY);
        sleepLogService.log(user, manual(TODAY.minusDays(20), 7, null, null));
        service.ingest(user, List.of(night(TODAY, 80)), TODAY, TODAY, TODAY);
        assertThat(live(user)).hasSize(6); // 5 health nights (only TODAY is in the window, and it was re-sent) + the manual row
    }

    @Test
    void windowDeletionConvertsANightWithSubjectiveFieldsToManual() {
        UUID user = databasePopulator.populateUser("a@test.local");
        service.ingest(user, nightsEndingOn(TODAY, 2), TODAY);
        sleepLogService.log(user, manual(TODAY, 8, 77, null));
        service.ingest(user, List.of(night(TODAY.minusDays(1), 80)), TODAY, TODAY.minusDays(1), TODAY);
        Map<String, Object> row = live(user).stream().filter(r -> r.get("date").toString().equals(TODAY.toString()))
            .findFirst().orElseThrow();
        assertThat(row.get("source")).isEqualTo("manual");
        assertThat(row.get("external_id")).isNull();
        assertThat(row.get("hypnogram")).isNull();
        assertThat(row.get("deep_min")).isNull();
        assertThat(row.get("source_app")).isNull();
        assertThat(row.get("sleeping_hr")).isNull();
        assertThat(row.get("bedtime")).isEqualTo("23:40");
        assertThat(row.get("quality")).isEqualTo(8);
        assertThat(row.get("source_quality_pct")).isEqualTo(77);
    }

    @Test
    void resyncWithWindowIsIdempotentAndPublishesNoSecondEvent() {
        UUID user = databasePopulator.populateUser("a@test.local");
        IngestResult first = service.ingest(user, nightsEndingOn(TODAY, 3), TODAY, TODAY.minusDays(2), TODAY);
        assertThat(first.getInserted()).isEqualTo(3);
        events.clear();
        IngestResult second = service.ingest(user, nightsEndingOn(TODAY, 3), TODAY, TODAY.minusDays(2), TODAY);
        assertThat(second.getInserted()).isZero();
        assertThat(second.getUpdated()).isEqualTo(3);
        assertThat(live(user)).hasSize(3);
        assertThat(events.stream(SleepLogSavedEvent.class)).isEmpty();
    }

    @Autowired private io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository sleepRepository;

    @Test
    void aDeletedNightStaysDeletedWhenHealthResendsIt() {
        UUID user = databasePopulator.populateUser("a@test.local");
        service.ingest(user, List.of(night(TODAY, 80)), TODAY);
        jdbc.update("update sleep_log set is_deleted = true where created_by = ?", user);
        events.clear();
        IngestResult r = service.ingest(user, List.of(night(TODAY, 80)), TODAY);
        assertThat(r.getInserted()).isZero();
        assertThat(r.getUpdated()).isZero();
        assertThat(live(user)).isEmpty();
        assertThat(events.stream(SleepLogSavedEvent.class)).isEmpty();
    }

    @Test
    void aWindowDeletedNightComesBackWhenHealthResendsItLater() {
        UUID user = databasePopulator.populateUser("a@test.local");
        service.ingest(user, nightsEndingOn(TODAY, 2), TODAY);
        service.ingest(user, List.of(night(TODAY, 80)), TODAY, TODAY.minusDays(1), TODAY); // drops TODAY-1
        assertThat(live(user)).hasSize(1);
        IngestResult r = service.ingest(user, nightsEndingOn(TODAY, 2), TODAY);
        assertThat(r.getInserted()).isEqualTo(1);
        assertThat(live(user)).hasSize(2);
    }

    private void assertWindowRejected(UUID user, List<SleepNightIn> nights, LocalDate from, LocalDate to) {
        assertThatThrownBy(() -> service.ingest(user, nights, TODAY, from, to))
            .isInstanceOfSatisfying(SystemRuntimeErrorException.class, e ->
                assertThat(e.getStatus()).isEqualTo(org.springframework.http.HttpStatus.BAD_REQUEST));
    }

    @Test
    void invalidWindowsAreRejectedWith400() {
        UUID user = databasePopulator.populateUser("a@test.local");
        List<SleepNightIn> nights = nightsEndingOn(TODAY, 2);
        assertWindowRejected(user, nights, TODAY.minusDays(1), null);
        assertWindowRejected(user, nights, null, TODAY);
        assertWindowRejected(user, nights, TODAY, TODAY.minusDays(1));
        assertWindowRejected(user, nights, TODAY.minusDays(101), TODAY);
        assertWindowRejected(user, nights, TODAY, TODAY); // the TODAY-1 night is outside
        assertThat(live(user)).isEmpty();
        service.ingest(user, nights, TODAY, TODAY.minusDays(100), TODAY); // 100-day span is fine
        assertThat(live(user)).hasSize(2);
    }

    @Test
    void aLiveRowInsertedBetweenLookupAndInsertIsMerged() {
        UUID user = databasePopulator.populateUser("a@test.local");
        // The race outcome: the shell insert finds the date already owned (0 rows) and the writer merges.
        assertThat(sleepRepository.insertLiveShellIfAbsent(user, TODAY)).isEqualTo(1);
        assertThat(sleepRepository.insertLiveShellIfAbsent(user, TODAY)).isZero();
        IngestResult r = service.ingest(user, List.of(night(TODAY, 80)), TODAY);
        assertThat(r.getUpdated()).isEqualTo(1);
        sleepLogService.log(user, manual(TODAY, 8, null, null));
        assertThat(live(user)).hasSize(1).first().satisfies(row -> {
            assertThat(row.get("source")).isEqualTo("apple_health");
            assertThat(row.get("quality")).isEqualTo(8);
        });
    }
}
