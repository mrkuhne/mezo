package io.mrkuhne.mezo.feature.character;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.SzakertokExperiment;
import io.mrkuhne.mezo.api.dto.SzakertokExperimentDecisionRequest;
import io.mrkuhne.mezo.api.dto.SzakertokTickRequest;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.entity.AppUserEntity;
import io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInRepository;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository;
import io.mrkuhne.mezo.feature.character.entity.CharacterObservationEntity;
import io.mrkuhne.mezo.feature.character.repository.CharacterObservationRepository;
import io.mrkuhne.mezo.feature.character.service.szakertok.CouncilExperimentService;
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentEntity;
import io.mrkuhne.mezo.feature.proactive.repository.ExperimentDayRepository;
import io.mrkuhne.mezo.feature.proactive.repository.ExperimentRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.ExperimentPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;

/** The council experiments' lifecycle (mezo-r36n9.362 S2): decide, tick, close, extend, keep. */
class CouncilExperimentIT extends ApiIntegrationTest {

    private static final LocalDate TODAY = LocalDate.now(ZoneId.of("Europe/Budapest"));
    private static final String EXPERIMENT = "/api/character/szakertok/experiment/";

    @Autowired private OwnerProperties ownerProperties;
    @Autowired private UserPopulator userPopulator;
    @Autowired private ExperimentPopulator experimentPopulator;
    @Autowired private SleepLogPopulator sleepLogPopulator;
    @Autowired private ExperimentRepository experiments;
    @Autowired private ExperimentDayRepository dayRows;
    @Autowired private SleepLogRepository sleepLogs;
    @Autowired private CheckInRepository checkIns;
    @Autowired private CharacterObservationRepository observations;
    @Autowired private CouncilExperimentService service;

    private UUID owner() {
        AppUserEntity user = userPopulator.createUser(ownerProperties.ownerEmail());
        user.setPremium(true);
        return userPopulator.save(user).getId();
    }

    private SzakertokExperiment decide(UUID id, SzakertokExperimentDecisionRequest.DecisionEnum d, HttpStatus expected) {
        var body = SzakertokExperimentDecisionRequest.builder().decision(d).build();
        if (expected != HttpStatus.OK) {
            postForBody(EXPERIMENT + id + "/decision", body, ownerAuthHeaders(), expected, String.class);
            return null;
        }
        return postForBody(EXPERIMENT + id + "/decision", body, ownerAuthHeaders(), expected, SzakertokExperiment.class);
    }

    private SzakertokExperiment tick(UUID id, LocalDate day, Boolean did, BigDecimal value, HttpStatus expected) {
        var body = SzakertokTickRequest.builder().did(did).value(value).build();
        if (expected != HttpStatus.OK) {
            putForBody(EXPERIMENT + id + "/day/" + day, body, ownerAuthHeaders(), expected, String.class);
            return null;
        }
        return putForBody(EXPERIMENT + id + "/day/" + day, body, ownerAuthHeaders(), expected, SzakertokExperiment.class);
    }

    private java.util.Optional<io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepLogEntity> sleepOn(UUID owner, LocalDate day) {
        return sleepLogs.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(owner, day, day).stream().findFirst();
    }

    /** A 14-day sleep-quality experiment from {@code start}; ticks and next-day values as given. */
    private ExperimentEntity closedWindow(UUID owner, int yes, int no) {
        LocalDate start = TODAY.minusDays(15);
        ExperimentEntity e = experimentPopulator.council(owner, "szomnologus", "sleep_quality", "up", start);
        for (int i = 0; i < yes + no; i++) {
            LocalDate day = start.plusDays(i);
            boolean did = i < yes;
            io.mrkuhne.mezo.feature.proactive.entity.ExperimentDayEntity row =
                    new io.mrkuhne.mezo.feature.proactive.entity.ExperimentDayEntity();
            row.setCreatedBy(owner);
            row.setExperimentId(e.getId());
            row.setDay(day);
            row.setDid(did);
            dayRows.saveAndFlush(row);
            sleepLogPopulator.createSleepLog(owner, day.plusDays(1), new BigDecimal("7.0"), did ? 8 : 6);
        }
        return e;
    }

    @Test
    void testAccept_shouldStartToday() {
        UUID owner = owner();
        ExperimentEntity offer = experimentPopulator.council(owner, "szomnologus", "sleep_quality", "up", null);

        SzakertokExperiment accepted = decide(offer.getId(), SzakertokExperimentDecisionRequest.DecisionEnum.ACCEPT,
                HttpStatus.OK);

        assertThat(accepted.getStatus()).isEqualTo("active");
        assertThat(accepted.getStartDate()).isEqualTo(TODAY);
        assertThat(accepted.getDays()).hasSize(14).containsOnly(SzakertokExperiment.DaysEnum.FUTURE);
        assertThat(experiments.findById(offer.getId()).orElseThrow().getStartDate()).isEqualTo(TODAY);
    }

    @Test
    void testAccept_shouldConflict_whenAnotherActive() {
        UUID owner = owner();
        experimentPopulator.council(owner, "edzo", "energy", "up", TODAY.minusDays(2));
        ExperimentEntity offer = experimentPopulator.council(owner, "szomnologus", "sleep_quality", "up", null);

        decide(offer.getId(), SzakertokExperimentDecisionRequest.DecisionEnum.ACCEPT, HttpStatus.CONFLICT);

        assertThat(experiments.findById(offer.getId()).orElseThrow().getStatus()).isEqualTo("proposed");
    }

    @Test
    void testDismiss_shouldCloseOffer() {
        UUID owner = owner();
        ExperimentEntity offer = experimentPopulator.council(owner, "szomnologus", "sleep_quality", "up", null);

        SzakertokExperiment out = decide(offer.getId(), SzakertokExperimentDecisionRequest.DecisionEnum.DISMISS,
                HttpStatus.OK);

        assertThat(out.getStatus()).isEqualTo("dismissed");
    }

    @Test
    void testTick_shouldBeIdempotent_whenSentTwice() {
        UUID owner = owner();
        ExperimentEntity e = experimentPopulator.council(owner, "szomnologus", "sleep_quality", "up", TODAY.minusDays(3));

        tick(e.getId(), TODAY.minusDays(1), true, null, HttpStatus.OK);
        SzakertokExperiment out = tick(e.getId(), TODAY.minusDays(1), false, null, HttpStatus.OK);

        assertThat(dayRows.findByExperimentIdOrderByDay(e.getId())).singleElement()
                .satisfies(row -> assertThat(row.isDid()).isFalse());
        assertThat(out.getDays().get(2)).isEqualTo(SzakertokExperiment.DaysEnum.MISSED);
        assertThat(out.getDays().get(0)).isEqualTo(SzakertokExperiment.DaysEnum.OPEN);
    }

    @Test
    void testTick_shouldReject_whenDateOutsideWindow() {
        UUID owner = owner();
        ExperimentEntity e = experimentPopulator.council(owner, "szomnologus", "sleep_quality", "up", TODAY.minusDays(3));

        tick(e.getId(), TODAY.minusDays(4), true, null, HttpStatus.BAD_REQUEST);   // before the start
        tick(e.getId(), TODAY, true, null, HttpStatus.BAD_REQUEST);                // today is not answerable yet
        tick(e.getId(), TODAY.minusDays(1), null, null, HttpStatus.BAD_REQUEST);   // nothing to store

        assertThat(dayRows.findByExperimentIdOrderByDay(e.getId())).isEmpty();
    }

    @Test
    void testTick_shouldReturn404_whenOtherUser() {
        UUID owner = owner();
        ExperimentEntity e = experimentPopulator.council(owner, "szomnologus", "sleep_quality", "up", TODAY.minusDays(3));
        RegisteredUser other = registerUser("tick-other");

        putForBody(EXPERIMENT + e.getId() + "/day/" + TODAY.minusDays(1),
                SzakertokTickRequest.builder().did(true).build(), other.headers(), HttpStatus.NOT_FOUND, String.class);

        assertThat(dayRows.findByExperimentIdOrderByDay(e.getId())).isEmpty();
    }

    @Test
    void testTick_shouldReturn409_whenNotRunning() {
        UUID owner = owner();
        ExperimentEntity offer = experimentPopulator.council(owner, "szomnologus", "sleep_quality", "up", null);

        tick(offer.getId(), TODAY.minusDays(1), true, null, HttpStatus.CONFLICT);
    }

    @Test
    void testTick_shouldStoreSleepQualityThroughSleepLog_whenValueGiven() {
        UUID owner = owner();
        ExperimentEntity e = experimentPopulator.council(owner, "szomnologus", "sleep_quality", "up", TODAY.minusDays(3));

        tick(e.getId(), TODAY.minusDays(1), true, new BigDecimal("7"), HttpStatus.OK);

        assertThat(sleepOn(owner, TODAY)).get()
                .satisfies(row -> assertThat(row.getQuality()).isEqualTo(7));
        assertThat(dayRows.findByExperimentIdOrderByDay(e.getId())).hasSize(1);
    }

    @Test
    void testTick_shouldStoreSleepHoursThroughSleepLog_whenValueGiven() {
        UUID owner = owner();
        ExperimentEntity e = experimentPopulator.council(owner, "szomnologus", "sleep_avg", "up", TODAY.minusDays(3));

        tick(e.getId(), TODAY.minusDays(1), null, new BigDecimal("6.5"), HttpStatus.OK);

        assertThat(sleepOn(owner, TODAY)).get()
                .satisfies(row -> assertThat(row.getDurationH()).isEqualByComparingTo("6.5"));
        assertThat(dayRows.findByExperimentIdOrderByDay(e.getId())).isEmpty();   // a value alone is not an answer
    }

    @Test
    void testTick_shouldStoreEnergyAsCheckIn_whenValueGiven() {
        UUID owner = owner();
        ExperimentEntity e = experimentPopulator.council(owner, "edzo", "energy", "up", TODAY.minusDays(3));

        tick(e.getId(), TODAY.minusDays(1), true, new BigDecimal("8"), HttpStatus.OK);

        assertThat(checkIns.findByCreatedByAndDateOrderBySlotTime(owner, TODAY)).singleElement().satisfies(c -> {
            assertThat(c.getEnergy()).isEqualTo(8);
            assertThat(c.getState()).isEqualTo("done");
        });
    }

    @Test
    void testTick_shouldReject_whenValueOutOfRange() {
        UUID owner = owner();
        ExperimentEntity e = experimentPopulator.council(owner, "szomnologus", "sleep_quality", "up", TODAY.minusDays(3));

        tick(e.getId(), TODAY.minusDays(1), true, new BigDecimal("11"), HttpStatus.BAD_REQUEST);

        assertThat(sleepOn(owner, TODAY)).isEmpty();
        assertThat(dayRows.findByExperimentIdOrderByDay(e.getId())).isEmpty();
    }

    @Test
    void testClose_shouldBeInsufficient_whenFewerThanFiveYesDays() {
        UUID owner = owner();
        ExperimentEntity e = closedWindow(owner, 4, 9);

        int closed = service.close(owner, TODAY);

        assertThat(closed).isEqualTo(1);
        ExperimentEntity out = experiments.findById(e.getId()).orElseThrow();
        assertThat(out.getStatus()).isEqualTo("completed");
        assertThat(out.getVerdict()).isEqualTo("insufficient");
        assertThat(out.getYesDays()).isEqualTo((short) 4);
        assertThat(out.getOutcome()).isEqualTo("Kevés adat: 4 Igen és 9 Nem nap volt mérve.");
    }

    @Test
    void testClose_shouldWriteMeans_whenFivePlusFive() {
        UUID owner = owner();
        ExperimentEntity e = closedWindow(owner, 5, 5);

        service.close(owner, TODAY);

        ExperimentEntity out = experiments.findById(e.getId()).orElseThrow();
        assertThat(out.getVerdict()).isEqualTo("better");
        assertThat(out.getYesMean()).isEqualByComparingTo("8.00");
        assertThat(out.getNoMean()).isEqualByComparingTo("6.00");
        assertThat(out.getOutcome()).isEqualTo(
                "A te adataidban az Igen napokon alvásminőség átlag 8,0 volt, a Nem napokon 6,0.");
    }

    @Test
    void testClose_shouldLeaveRunning_whenWindowNotOver() {
        UUID owner = owner();
        ExperimentEntity e = experimentPopulator.council(owner, "szomnologus", "sleep_quality", "up", TODAY.minusDays(14));

        assertThat(service.close(owner, TODAY)).isZero();   // the last day is still to be asked about

        assertThat(experiments.findById(e.getId()).orElseThrow().getStatus()).isEqualTo("active");
    }

    @Test
    void testExtend_shouldAllowOnce() {
        UUID owner = owner();
        ExperimentEntity e = closedWindow(owner, 4, 9);
        service.close(owner, TODAY);

        SzakertokExperiment extended = decide(e.getId(), SzakertokExperimentDecisionRequest.DecisionEnum.EXTEND,
                HttpStatus.OK);

        assertThat(extended.getStatus()).isEqualTo("active");
        assertThat(extended.getTotalDays()).isEqualTo(21);
        assertThat(extended.getVerdict()).isNull();
        // closing it again leaves „kevés adat”, and a second extension is refused
        service.close(owner, TODAY.plusDays(10));
        assertThat(experiments.findById(e.getId()).orElseThrow().getVerdict()).isEqualTo("insufficient");
        decide(e.getId(), SzakertokExperimentDecisionRequest.DecisionEnum.EXTEND, HttpStatus.CONFLICT);
    }

    @Test
    void testKeep_shouldWriteObservationForExpert() {
        UUID owner = owner();
        ExperimentEntity e = closedWindow(owner, 5, 5);
        service.close(owner, TODAY);

        SzakertokExperiment kept = decide(e.getId(), SzakertokExperimentDecisionRequest.DecisionEnum.KEEP, HttpStatus.OK);

        assertThat(kept.getDecision()).isEqualTo("kept");
        List<CharacterObservationEntity> written = observations.findAll();
        assertThat(written).singleElement().satisfies(o -> {
            assertThat(o.getExpertKey()).isEqualTo("szomnologus");
            assertThat(o.getSalience()).isEqualTo((short) 4);
            assertThat(o.getText()).contains("Képernyő nélkül 22:30 után");
        });
        decide(e.getId(), SzakertokExperimentDecisionRequest.DecisionEnum.DROP, HttpStatus.CONFLICT);
    }

    @Test
    void testDrop_shouldWriteNoObservation() {
        UUID owner = owner();
        ExperimentEntity e = closedWindow(owner, 5, 5);
        service.close(owner, TODAY);

        SzakertokExperiment dropped = decide(e.getId(), SzakertokExperimentDecisionRequest.DecisionEnum.DROP, HttpStatus.OK);

        assertThat(dropped.getDecision()).isEqualTo("dropped");
        assertThat(observations.findAll()).isEmpty();
    }

    @Test
    void testExpireOffers_shouldDismissSilently_afterThreeDays() {
        UUID owner = owner();
        ExperimentEntity stale = experimentPopulator.council(owner, "edzo", "energy", "up", null);
        stale.setGeneratedAt(java.time.Instant.now().minus(4, java.time.temporal.ChronoUnit.DAYS));
        experiments.saveAndFlush(stale);
        ExperimentEntity fresh = experimentPopulator.council(owner, "szomnologus", "sleep_quality", "up", null);

        assertThat(service.expireOffers(owner, TODAY)).isEqualTo(1);

        assertThat(experiments.findById(stale.getId()).orElseThrow().getStatus()).isEqualTo("dismissed");
        // an expiry is not the owner's „Most nem”: it must not start the proposer's quiet period
        assertThat(experiments.findById(stale.getId()).orElseThrow().getDecidedAt()).isNull();
        assertThat(experiments.findById(fresh.getId()).orElseThrow().getStatus()).isEqualTo("proposed");
    }

    @Autowired private io.mrkuhne.mezo.support.populator.PausePopulator pausePopulator;

    @Test
    void testClose_shouldCountPausedDaysOnNeitherSide() {
        UUID owner = owner();
        ExperimentEntity e = closedWindow(owner, 5, 5);
        // pause the first two days of the window: both were Igen days, so 5+5 becomes 3 Igen + 5 Nem
        LocalDate start = TODAY.minusDays(15);
        var zone = java.time.ZoneId.of("Europe/Budapest");
        pausePopulator.closed(owner, start.atStartOfDay(zone).toInstant(),
                start.plusDays(2).atStartOfDay(zone).toInstant());

        service.close(owner, TODAY);

        ExperimentEntity out = experiments.findById(e.getId()).orElseThrow();
        assertThat(out.getYesDays()).isEqualTo((short) 3);
        assertThat(out.getNoDays()).isEqualTo((short) 5);
        assertThat(out.getVerdict()).isEqualTo("insufficient");
    }
}
