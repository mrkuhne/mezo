package io.mrkuhne.mezo.feature.proactive;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.proactive.entity.WeeklySuggestionEntity;
import io.mrkuhne.mezo.feature.proactive.repository.WeeklySuggestionRepository;
import io.mrkuhne.mezo.feature.proactive.service.WeeklySuggestionGenerator;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.DailySummaryPopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.PatternPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.support.populator.WeeklySuggestionPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.math.BigDecimal;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.annotation.Transactional;

/**
 * W1 generation flow over the fake LLM: gather = prior-week summaries + facts + patterns +
 * profile/goal; the [fake-weekly:…] sentinel (planted in a prior-week summary) scripts the
 * prose; empty prior week or blank answer ⇒ NO row (honest absence). The smart tier is used —
 * the fake's completeSmart default delegates to complete, so the marker dispatch covers both.
 *
 * <p>Memória mindenhol S8 (mezo-eq85.8): the {@code WEEKLY_MEMOIR} policy is switched OFF here
 * (this class asserts nothing about the memory block) — same {@code CompanionMessageGeneratorIT}
 * rationale: this class is {@code @Transactional}, so a real retrieval's retriever tasks would
 * fight the single test connection for the pool. {@code WeeklySuggestionGeneratorMemoryIT} (not
 * class-transactional) is what actually covers the memory-block path.
 */
@Transactional
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.companion.memory-platform.policies.weekly-memoir.enabled=false")
class WeeklySuggestionGeneratorIT extends AbstractIntegrationTest {

    private static final LocalDate WEEK_START =
            LocalDate.now().with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));

    @Autowired private WeeklySuggestionGenerator generator;
    @Autowired private WeeklySuggestionRepository repository;
    @Autowired private WeeklySuggestionPopulator weeklySuggestionPopulator;
    @Autowired private DailySummaryPopulator dailySummaryPopulator;
    @Autowired private KnowledgeFactPopulator knowledgeFactPopulator;
    @Autowired private UserPopulator userPopulator;
    @Autowired private PatternPopulator patternPopulator;
    @Autowired private io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator recoveryPeriodPopulator;
    @Autowired private WeightLogPopulator weightLogPopulator;

    @Test
    void testGather_shouldComposePriorWeekSummariesFactsAndSnapshot_whenDataExists() {
        UUID user = userPopulator.createUser("ws-gather@test.local").getId();
        dailySummaryPopulator.summary(user, WEEK_START.minusDays(2), "Előző héten kemény edzés volt.");
        dailySummaryPopulator.summary(user, WEEK_START.plusDays(1), "E heti nap — nem tartozik bele.");
        knowledgeFactPopulator.fact(user, "Laktózérzékeny", "health", 1);

        String payload = generator.gather(user, WEEK_START);

        assertThat(payload)
                .contains("Előző héten kemény edzés volt.")
                .doesNotContain("E heti nap — nem tartozik bele.")   // strictly BEFORE week_start
                .contains("Laktózérzékeny")
                .contains("A LEZÁRT HÉT: " + WEEK_START.minusDays(7) + " (hétfő) – " + WEEK_START.minusDays(1)
                        + " (vasárnap), időrendben:")
                .contains("A HÉT ÖSSZESÍTVE", "edzés: egy sincs beírva",
                        "súly: a héten nincs mérés", "alvás: nincs adat", "étkezés: nincs beírt nap")
                .contains("AMI MOST ÉRVÉNYES:", "napi étkezési cél: 3 100 kcal")
                .doesNotContain("AKTUÁLIS ÁLLAPOT", "[Mai üzemanyag]", "[Regeneráció]", "Ma (terv)");
    }

    @Test
    void testGather_shouldGiveTheWeeksOwnWeighIns() {
        UUID one = userPopulator.createUser("ws-weight-1@test.local").getId();
        dailySummaryPopulator.summary(one, WEEK_START.minusDays(2), "Szombati úszás.");
        weightLogPopulator.createWeightLog(one, WEEK_START.minusDays(20), new BigDecimal("80.0"));
        weightLogPopulator.createWeightLog(one, WEEK_START.minusDays(2), new BigDecimal("76.8"));
        weightLogPopulator.createWeightLog(one, WEEK_START, new BigDecimal("77.7"));
        UUID two = userPopulator.createUser("ws-weight-2@test.local").getId();
        dailySummaryPopulator.summary(two, WEEK_START.minusDays(2), "Szombati úszás.");
        weightLogPopulator.createWeightLog(two, WEEK_START.minusDays(7), new BigDecimal("76.5"));
        weightLogPopulator.createWeightLog(two, WEEK_START.minusDays(4), new BigDecimal("76.9"));
        weightLogPopulator.createWeightLog(two, WEEK_START.minusDays(1), new BigDecimal("76.8"));

        assertThat(generator.gather(one, WEEK_START))
                .contains("- súly: a héten egy mérés, 76,8 kg (a hét változása ebből nem derül ki)");
        assertThat(generator.gather(two, WEEK_START))
                .contains("- súly (kg): hétfő 76,5, csütörtök 76,9, vasárnap 76,8; az első méréstől az utolsóig nőtt",
                        "hétszám a most kezdődő hété");
    }

    /** mezo-r36n9.585: a pattern the numbers no longer support does not shape next week. */
    @Test
    void testGather_shouldLeaveOutASleepingCatalogPattern() {
        UUID user = userPopulator.createUser("ws-asleep@test.local").getId();
        dailySummaryPopulator.summary(user, WEEK_START.minusDays(2), "Szombati úszás.");
        PatternEntity asleep = patternPopulator.statistical(user, "checkin-stress~sleep-quality",
                PatternEntity.STATUS_DORMANT);
        asleep.setTitle("Alvó minta");
        patternPopulator.save(asleep);

        assertThat(generator.gather(user, WEEK_START)).doesNotContain("Alvó minta");
    }

    @Test
    void testGather_shouldListTheDaysOldestFirst_whenSeveralExist() {
        UUID user = userPopulator.createUser("ws-order@test.local").getId();
        dailySummaryPopulator.summary(user, WEEK_START.minusDays(2), "Szombati úszás.");
        dailySummaryPopulator.summary(user, WEEK_START.minusDays(6), "Keddi futás.");

        String payload = generator.gather(user, WEEK_START);

        assertThat(payload).contains("[kedd] " + WEEK_START.minusDays(6) + ": Keddi futás.");
        assertThat(payload.indexOf("Keddi futás.")).isLessThan(payload.indexOf("Szombati úszás."));
    }

    @Test
    void testGather_shouldReturnNull_whenPriorWeekEmpty() {
        UUID user = userPopulator.createUser("ws-empty@test.local").getId();
        dailySummaryPopulator.summary(user, WEEK_START.plusDays(1), "Csak e heti nap van.");

        assertThat(generator.gather(user, WEEK_START)).isNull();
    }

    @Test
    void testGenerate_shouldPersistScriptedProse_whenSentinelPlanted() {
        UUID user = userPopulator.createUser("ws-gen@test.local").getId();
        dailySummaryPopulator.summary(user, WEEK_START.minusDays(1),
                "[fake-weekly:Fókuszálj az alvásra és a fehérjére ezen a héten.]");

        WeeklySuggestionEntity suggestion = generator.generate(user, WEEK_START);

        assertThat(suggestion).isNotNull();
        assertThat(suggestion.getProse()).isEqualTo("Fókuszálj az alvásra és a fehérjére ezen a héten.");
        assertThat(suggestion.getWeekStart()).isEqualTo(WEEK_START);
    }

    @Test
    void testGenerate_shouldReturnExisting_whenRowAlreadyExists() {
        UUID user = userPopulator.createUser("ws-idem@test.local").getId();
        dailySummaryPopulator.summary(user, WEEK_START.minusDays(1), "Tegnap úszás volt.");
        WeeklySuggestionEntity existing = weeklySuggestionPopulator.suggestion(user, WEEK_START);

        assertThat(generator.generate(user, WEEK_START).getId()).isEqualTo(existing.getId());
        assertThat(repository.count()).isEqualTo(1);
    }

    @Test
    void testGenerate_shouldReturnNull_whenAnswerBlank() {
        UUID user = userPopulator.createUser("ws-blank@test.local").getId();
        dailySummaryPopulator.summary(user, WEEK_START.minusDays(1), "[fake-weekly: ]");

        assertThat(generator.generate(user, WEEK_START)).isNull();
        assertThat(repository.count()).isZero();
    }

    /** Without it the week's advice could ask an ill user for more training (mezo-r36n9.573). */
    @Test
    void testGather_shouldCarryTheOpenRecoveryPeriod_whenThereIsOne() {
        UUID user = userPopulator.createUser("ws-recovery@test.local").getId();
        dailySummaryPopulator.summary(user, WEEK_START.minusDays(2), "Betegen pihentél.");
        recoveryPeriodPopulator.open(user, io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Reason.ILLNESS,
                WEEK_START.minusDays(3), io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity.Estimate.UNKNOWN);

        assertThat(generator.gather(user, WEEK_START)).contains("- kímélő mód: most is tart: beteg");
    }
}
