package io.mrkuhne.mezo.feature.companion.reflection;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.PatternObservationDay;
import io.mrkuhne.mezo.api.dto.PatternObservationLine;
import io.mrkuhne.mezo.api.dto.PatternObservationResponse;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEvidenceEnvelope;
import io.mrkuhne.mezo.feature.companion.entity.TestPlanEnvelope;
import io.mrkuhne.mezo.feature.companion.repository.PatternEventRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.PatternPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.ActiveProfiles;

/** mezo-r36n9.599: the days behind one pattern — the page the owner decides from. */
@ActiveProfiles("companion-fake")
class PatternObservationApiIT extends ApiIntegrationTest {

    /** „After a tense day I sleep less" — a negative link read on the next night. */
    private static final TestPlanEnvelope STRESS_SLEEP = new TestPlanEnvelope(
            "checkin-stress", "sleep-duration-h", 1, TestPlanEnvelope.DIRECTION_NEGATIVE, 8, 3, 60);

    @Autowired private PatternPopulator patterns;
    @Autowired private CheckInPopulator checkIns;
    @Autowired private SleepLogPopulator sleepLogs;
    @Autowired private WeightLogPopulator weights;
    @Autowired private UserPopulator users;
    @Autowired private AppUserRepository appUsers;
    @Autowired private OwnerProperties ownerProperties;
    @Autowired private PatternEventRepository events;

    private UUID owner() {
        return appUsers.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
    }

    private static LocalDate daysAgo(int n) {
        return LocalDate.now().minusDays(n);
    }

    /** {@code count} whole pairs ending yesterday; tense days (9) are followed by short nights, calm ones (2) by long. */
    private void stressThenSleep(UUID owner, int count) {
        for (int i = 0; i < count; i++) {
            boolean tense = i % 2 == 0;
            checkIns.createCheckIn(owner, daysAgo(i + 2), "08:00", 3, tense ? 9 : 2, null);
            sleepLogs.createSleepLog(owner, daysAgo(i + 1),
                    BigDecimal.valueOf((tense ? 6.0 : 8.0) + (i % 3) * 0.1), 6);
        }
    }

    private PatternObservationResponse read(UUID patternId) {
        return getForBody("/api/companion/pattern/" + patternId + "/observation", ownerAuthHeaders(),
                HttpStatus.OK, PatternObservationResponse.class);
    }

    private static long supporting(PatternObservationResponse r) {
        return r.getDays().stream().filter(d -> d.getCause() != null && d.getCause().equals(d.getEffect())).count();
    }

    private static List<String> texts(PatternObservationResponse r, int example) {
        return r.getExamples().get(example).getLines().stream().map(PatternObservationLine::getText).toList();
    }

    @Test
    void getPatternObservation_shouldServeTheCountedDays_whenANegativeLaggedLinkHolds() {
        UUID owner = owner();
        stressThenSleep(owner, 10);
        PatternEntity row = patterns.reflection(owner, STRESS_SLEEP, PatternEntity.STATUS_PROPOSED);

        PatternObservationResponse r = read(row.getId());

        assertThat(r.getBasis()).isEqualTo("days");
        assertThat(r.getNeed()).isEqualTo(8);
        assertThat(r.getDays()).hasSize(10).isSortedAccordingTo((a, b) -> a.getDate().compareTo(b.getDate()));
        assertThat(supporting(r)).isEqualTo(10);
        assertThat(r.getStrong()).isTrue();
        assertThat(r.getEffectWord()).isEqualTo("rövidebb alvás");
        assertThat(r.getCauseLabel()).isEqualTo("Feszültebb nap után");
        assertThat(r.getOtherLabel()).isEqualTo("Nyugodtabb nap után");
        assertThat(r.getExamples()).hasSize(3);
        assertThat(r.getExamples().getFirst().getDate()).isEqualTo(daysAgo(2));
        assertThat(texts(r, 0)).containsExactly("Stressz: 9/10", "Alvás másnap: 6\u00a0óra");
        assertThat(r.getSince()).isEqualTo(LocalDate.now());
        assertThat(r.getReasoning()).isEqualTo("Reflexió S2 teszt-terv.");
        assertThat(r.getMissing()).contains("49 napot nem tudok számolni az utolsó 60 napból: 49 napon nincs adat erről: stressz");
        assertThat(events.findByCreatedByAndPatternIdAndDeletedFalseOrderByOccurredAtAsc(owner, row.getId())).isEmpty();
    }

    @Test
    void getPatternObservation_shouldNotBeStrong_whenTheDaysPointTheOtherWay() {
        UUID owner = owner();
        stressThenSleep(owner, 10);
        TestPlanEnvelope opposite = new TestPlanEnvelope("checkin-stress", "sleep-duration-h", 1,
                TestPlanEnvelope.DIRECTION_POSITIVE, 8, 3, 60);
        PatternObservationResponse r = read(patterns.reflection(owner, opposite, PatternEntity.STATUS_PROPOSED).getId());

        assertThat(r.getStrong()).isFalse();
        assertThat(supporting(r)).isZero();
        assertThat(r.getEffectWord()).isEqualTo("hosszabb alvás");
        assertThat(r.getExamples()).hasSize(2);
    }

    @Test
    void getPatternObservation_shouldListWhatItHas_whenThereAreTooFewDaysAndMissingSides() {
        UUID owner = owner();
        stressThenSleep(owner, 3);
        checkIns.createCheckIn(owner, daysAgo(20), "08:00", 3, 5, null);
        PatternObservationResponse r = read(patterns.reflection(owner, STRESS_SLEEP, PatternEntity.STATUS_PROPOSED).getId());

        assertThat(r.getDays()).hasSize(4);
        assertThat(r.getDays().getFirst()).extracting(PatternObservationDay::getDate, PatternObservationDay::getEffect)
                .containsExactly(daysAgo(20), null);
        assertThat(r.getStrong()).isFalse();
        assertThat(r.getExamples()).hasSize(3);
        assertThat(r.getTrend()).isEmpty();
    }

    @Test
    void getPatternObservation_shouldSayWhyNothingCompares_whenASeriesNeverChanges() {
        UUID owner = owner();
        for (int i = 0; i < 9; i++) {
            checkIns.createCheckIn(owner, daysAgo(i + 2), "08:00", 3, 4, null);
            sleepLogs.createSleepLog(owner, daysAgo(i + 1), BigDecimal.valueOf(6 + i * 0.2), 6);
        }
        PatternObservationResponse r = read(patterns.reflection(owner, STRESS_SLEEP, PatternEntity.STATUS_PROPOSED).getId());

        assertThat(r.getDays()).hasSize(9).allMatch(d -> d.getCause() == null);
        assertThat(r.getStrong()).isFalse();
        assertThat(r.getPaired()).isEqualTo(9);
        assertThat(r.getExamples()).as("the recorded days, unmarked").hasSize(5);
        assertThat(r.getMissing()).contains("Stressz: a számolható napokon eddig mindig ugyanaz volt");
    }

    @Test
    void getPatternObservation_shouldLeaveTodayOut_whenTheEffectIsReadOnTheNextDay() {
        UUID owner = owner();
        stressThenSleep(owner, 10);
        // yesterday's cause meets today's still unfinished day: neither a counted day nor a missing one
        checkIns.createCheckIn(owner, daysAgo(1), "08:00", 3, 9, null);
        sleepLogs.createSleepLog(owner, daysAgo(0), new BigDecimal("1.0"), 6);
        PatternObservationResponse r = read(patterns.reflection(owner, STRESS_SLEEP, PatternEntity.STATUS_PROPOSED).getId());

        assertThat(r.getDays()).hasSize(10);
        assertThat(r.getDays().getLast().getDate()).isEqualTo(daysAgo(2));
        assertThat(r.getExamples().getFirst().getDate()).isEqualTo(daysAgo(2));
        assertThat(r.getMissing()).contains("49 napot nem tudok számolni");
    }

    @Test
    void getPatternObservation_shouldShowTheOneDay_whenOnlyOneHasBothSides() {
        UUID owner = owner();
        stressThenSleep(owner, 1);
        checkIns.createCheckIn(owner, daysAgo(20), "08:00", 3, 5, null);
        PatternObservationResponse r = read(patterns.reflection(owner, STRESS_SLEEP, PatternEntity.STATUS_PROPOSED).getId());

        assertThat(r.getPaired()).isEqualTo(1);
        assertThat(r.getExamples()).hasSize(1);
        assertThat(texts(r, 0)).first().isEqualTo("Stressz: 9/10");
        assertThat(r.getMissing()).doesNotContain("ugyanaz volt");
    }

    @Test
    void getPatternObservation_shouldFallBackToTheEntries_whenNoDayHasBothSides() {
        UUID owner = owner();
        UUID weight = weights.createWeightLog(owner, daysAgo(5), new BigDecimal("82.40")).getId();
        PatternEntity row = patterns.reflection(owner, STRESS_SLEEP, PatternEntity.STATUS_PROPOSED);
        row.setEvidence(new PatternEvidenceEnvelope(List.of("weight_log:" + weight)));
        patterns.save(row);

        PatternObservationResponse r = read(row.getId());

        assertThat(r.getBasis()).isEqualTo("days");
        assertThat(r.getPaired()).isZero();
        assertThat(r.getExamples()).extracting(e -> e.getDate()).containsExactly(daysAgo(5));
    }

    @Test
    void getPatternObservation_shouldShowTheDatedEntries_whenThereIsNoTestPlan() {
        UUID owner = owner();
        UUID other = users.createUser("other-observation@mezo.test").getId();
        UUID sleep = sleepLogs.createSleepLog(owner, daysAgo(3), new BigDecimal("7.5"), 6).getId();
        UUID weight = weights.createWeightLog(owner, daysAgo(5), new BigDecimal("82.40")).getId();
        UUID foreign = weights.createWeightLog(other, daysAgo(1), new BigDecimal("61.00")).getId();
        PatternEntity row = patterns.reflectionNoPlan(owner, PatternEntity.STATUS_PROPOSED);
        row.setEvidence(new PatternEvidenceEnvelope(List.of("observation-topic:hyp-1", "weight_log:" + weight,
                "sleep_log:" + sleep, "weight_log:" + foreign, "meal:" + UUID.randomUUID(), "szabad szöveg")));
        patterns.save(row);

        PatternObservationResponse r = read(row.getId());

        assertThat(r.getBasis()).isEqualTo("notes");
        assertThat(r.getStrong()).isFalse();
        assertThat(r.getDays()).isEmpty();
        assertThat(r.getMethod()).isEmpty();
        assertThat(r.getExamples()).extracting(e -> e.getDate()).containsExactly(daysAgo(3), daysAgo(5));
        assertThat(texts(r, 0)).contains("Alvás: 7\u00a0óra 30\u00a0perc");
        assertThat(texts(r, 1)).containsExactly("Testsúly: 82,4 kg");
    }

    @Test
    void getPatternObservation_shouldStillAnswer_whenTheOwnerRejectedThePattern() {
        PatternEntity row = patterns.reflection(owner(), STRESS_SLEEP, PatternEntity.STATUS_REJECTED);

        PatternObservationResponse r = read(row.getId());
        assertThat(r.getBasis()).isEqualTo("days");
        assertThat(r.getNeed()).isEqualTo(8);
    }

    @Test
    void getPatternObservation_shouldBeNotFound_whenForeignForgottenOrUnknown() {
        UUID other = users.createUser("foreign-observation@mezo.test").getId();
        UUID foreign = patterns.reflection(other, STRESS_SLEEP, PatternEntity.STATUS_PROPOSED).getId();
        UUID forgotten = patterns.reflection(owner(), STRESS_SLEEP, PatternEntity.STATUS_FORGOTTEN).getId();

        for (UUID id : List.of(foreign, forgotten, UUID.randomUUID())) {
            getForBody("/api/companion/pattern/" + id + "/observation", ownerAuthHeaders(), HttpStatus.NOT_FOUND, String.class);
        }
    }
}
