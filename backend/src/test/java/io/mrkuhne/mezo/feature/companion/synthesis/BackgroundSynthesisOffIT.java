package io.mrkuhne.mezo.feature.companion.synthesis;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.DailySummaryEntity;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.repository.DailySummaryRepository;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.service.DailySummaryJob;
import io.mrkuhne.mezo.api.dto.UpdateFactRequest;
import io.mrkuhne.mezo.feature.companion.reflection.service.KnowledgeRecheckService;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.PatternDetectionService;
import io.mrkuhne.mezo.feature.companion.service.merge.FactMergeService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.PatternPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 3.2 (mezo-r36n9.485.10), {@code background-synthesis} OFF (the production state until the phase review): the
 * jobs behave as before the slice — summaries are write-once, the weekly merge is a full rescan that ignores
 * validity, the picture ranks observations by strength alone, and the synthesis ledger stays empty.
 */
@ActiveProfiles("companion-fake")
@Import(BackgroundSynthesisIT.Configuration.class)
@TestPropertySource(properties = {
    "mezo.techcore.cron.daily-summary-job.enabled=true",
    "mezo.companion.summary.catch-up-days=7",
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.user-model=true",
    "mezo.companion.atlas.structured-extraction=true",
    "mezo.companion.atlas.trust-fence=true",
    // no quiet hours: the recheck would write nothing when the suite reaches this test after 22:00
    "mezo.companion.reflection.notice.quiet-from=00:00",
    "mezo.companion.reflection.notice.quiet-to=00:00"
})
class BackgroundSynthesisOffIT extends AbstractIntegrationTest {

    @Autowired private DailySummaryJob job;
    @Autowired private DailySummaryRepository dailySummaries;
    @Autowired private FactMergeService merge;
    @Autowired private KnowledgeFactRepository facts;
    @Autowired private KnowledgeFactService factService;
    @Autowired private UserPopulator users;
    @Autowired private CheckInPopulator checkIns;
    @Autowired private WeightLogPopulator weights;
    @Autowired private PatternPopulator patternPopulator;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private BackgroundSynthesisIT.CountingLlm llm;
    @Autowired private KnowledgeRecheckService recheck;
    @Autowired private PatternRepository patterns;
    @Autowired private PatternDetectionService patternDetection;
    @Autowired private io.mrkuhne.mezo.support.populator.SleepLogPopulator sleepLogs;

    private final LocalDate yesterday = LocalDate.now().minusDays(1);

    @BeforeEach
    void reset() {
        llm.reset();
    }

    @Test
    void testNightly_shouldKeepTheSummaryWriteOnce_whenSomethingIsLoggedLater() {
        UUID owner = users.createUser().getId();
        LocalDate day = yesterday.minusDays(3);
        weights.createWeightLog(owner, day, new BigDecimal("80.0"));
        job.runFor(owner, yesterday);
        DailySummaryEntity first = dailySummaries.findByCreatedByAndSummaryDate(owner, day).orElseThrow();

        checkIns.createCheckIn(owner, day, "20:00", 3, 3, "késve beírt megjegyzés");
        job.runFor(owner, yesterday);

        DailySummaryEntity second = dailySummaries.findByCreatedByAndSummaryDate(owner, day).orElseThrow();
        assertThat(second.getId()).isEqualTo(first.getId());
        assertThat(second.getNarrative()).isEqualTo(first.getNarrative()).doesNotContain("késve beírt megjegyzés");
        assertThat(second.getInputDigest()).isNull();
        assertThat(llm.summaries.get()).isEqualTo(1);
        assertThat(jdbc.queryForObject("select count(*) from memory_synthesis_state where created_by = ?", Long.class, owner))
                .isZero();
    }

    @Test
    void testMerge_shouldRescanEveryWeekAndIgnoreValidity() {
        UUID owner = users.createUser().getId();
        KnowledgeFactEntity ended = fact(owner, "Hétvégén később reggelizik.");
        ended.setValidTo(yesterday.minusDays(3));
        facts.saveAndFlush(ended);
        fact(owner, "hétvégén később reggelizik");
        fact(owner, "Este olvasni szokott.");

        assertThat(merge.runFor(owner).merged()).isEqualTo(1);
        merge.runFor(owner);

        assertThat(llm.judge.get()).isEqualTo(2);
        assertThat(jdbc.queryForObject("select count(*) from memory_synthesis_state where created_by = ?", Long.class, owner))
                .isZero();
    }

    @Test
    void testPicture_shouldRankObservationsByStrengthAlone() {
        UUID owner = users.createUser().getId();
        KnowledgeFactEntity old = observation(owner, "Rossz alvás után kevesebbet edz.", 9, Instant.now().minus(200, ChronoUnit.DAYS));
        KnowledgeFactEntity fresh = observation(owner, "Hétfőn a legerősebb.", 1, Instant.now().minus(2, ChronoUnit.DAYS));

        String picture = factService.renderPromptBlock(owner);

        assertThat(picture.indexOf(old.getFactText())).isLessThan(picture.indexOf(fresh.getFactText()));
        assertThat(picture).doesNotContain("régebbi megfigyelés");
    }

    // ---- the residual guards stay switched: off, the old behaviour is byte-identical (mezo-r36n9.485.31) -----------

    @Test
    void testNightly_shouldStoreABlankNarrativeAsBefore_whenTheSwitchIsOff() {
        UUID owner = users.createUser().getId();
        LocalDate day = yesterday.minusDays(3);
        weights.createWeightLog(owner, day, new BigDecimal("80.0"));
        llm.blankSummaries = true;

        job.runFor(owner, yesterday);

        assertThat(dailySummaries.findByCreatedByAndSummaryDate(owner, day)).isPresent();
    }

    @Test
    void testRecheck_shouldStillWriteTheDriftObservation_whenTheFactChangedDuringTheModelCall_andTheSwitchIsOff() {
        UUID owner = users.createUser().getId();
        PatternEntity row = patternPopulator.reflectionNoPlan(owner, PatternEntity.STATUS_CONFIRMED);
        KnowledgeFactEntity fact = fact(owner, "Reggelente fél liter vizet iszik.");
        row.setPromotedFactId(fact.getId());
        patternPopulator.save(row);
        llm.duringRecheck.set(() -> jdbc.update("update knowledge_fact set fact_text = ? where id = ?",
                "Reggelente egy liter vizet iszik.", fact.getId()));

        assertThat(recheck.runFor(owner)).isEqualTo(1);

        assertThat(patterns.findById(row.getId()).orElseThrow().getRecheckedAt()).isNotNull();
    }

    @Test
    void testPatternDetection_shouldReinforceAFactMutedByTimestamp_whenTheSwitchIsOff() {
        UUID owner = users.createUser().getId();
        for (int i = 0; i < 10; i++) {
            LocalDate day = LocalDate.now().minusDays(1L + i);
            int stress = (i % 5) + 1;
            checkIns.createCheckIn(owner, day.minusDays(1), "08:00", 3, stress, null);
            sleepLogs.createSleepLog(owner, day, new BigDecimal("7.0"), 6 - stress);
        }
        KnowledgeFactEntity fact = fact(owner, "Stressz rontja az alvást.");
        fact.setSource(KnowledgeFactEntity.SOURCE_PATTERN);
        fact.setMutedAt(Instant.now().truncatedTo(ChronoUnit.MICROS));
        fact = facts.saveAndFlush(fact);
        PatternEntity pattern = patternPopulator.statistical(owner, "checkin-stress~sleep-quality", PatternEntity.STATUS_CONFIRMED);
        pattern.setPromotedFactId(fact.getId());
        patternPopulator.save(pattern);

        patternDetection.detect(owner);

        assertThat(facts.findById(fact.getId()).orElseThrow().getReinforcementCount()).isEqualTo(1);
    }

    private KnowledgeFactEntity fact(UUID owner, String text) {
        KnowledgeFactEntity fact = new KnowledgeFactEntity();
        fact.setCreatedBy(owner);
        fact.setFactText(text);
        fact.setCategory("fuel");
        fact.setSource(KnowledgeFactEntity.SOURCE_CHAT);
        fact.setIncludeInPrompt(true);
        return facts.saveAndFlush(fact);
    }

    private KnowledgeFactEntity observation(UUID owner, String text, int reinforcement, Instant lastDetected) {
        KnowledgeFactEntity fact = fact(owner, text);
        fact.setSource(KnowledgeFactEntity.SOURCE_PATTERN);
        fact.setReinforcementCount(reinforcement);
        fact = facts.saveAndFlush(fact);
        PatternEntity pattern = patternPopulator.statistical(owner, "pair-" + UUID.randomUUID(), PatternEntity.STATUS_CONFIRMED);
        pattern.setPromotedFactId(fact.getId());
        pattern.setLastDetectedAt(lastDetected.truncatedTo(ChronoUnit.MICROS));
        patternPopulator.save(pattern);
        return fact;
    }
}
