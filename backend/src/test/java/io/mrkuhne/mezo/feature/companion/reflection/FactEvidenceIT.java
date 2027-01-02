package io.mrkuhne.mezo.feature.companion.reflection;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.reflection.service.ObservationContextService;
import io.mrkuhne.mezo.feature.lifelog.FactSamples;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.service.LifeContext;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity;
import io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;

/**
 * What the hypothesis engine and the recheck may cite (mezo-r36n9.585): every kind of fact, not a list of tables
 * somebody has to remember to extend.
 */
@Transactional
@Import(FactSamples.class)
class FactEvidenceIT extends AbstractIntegrationTest {

    @Autowired private FactSamples samples;
    @Autowired private LifeContext lifeContext;
    @Autowired private ObservationContextService evidence;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private JournalPopulator journal;
    @Autowired private RecoveryPeriodPopulator recoveries;
    @Autowired private TrainPopulator train;

    @ParameterizedTest
    @EnumSource(value = AiFeature.class, names = {"HYPOTHESIS", "RECHECK"})
    void everyKindOfFactCanBeCited(AiFeature feature) {
        LocalDate today = LocalDate.now(FactSamples.ZONE);
        var profile = feature.profile().orElseThrow();
        List<FactType> missing = new ArrayList<>();
        for (FactType type : FactType.values()) {
            if (!profile.shows(type)) {
                continue;
            }
            UUID user = samples.owner();
            samples.facts(today).get(type).accept(user);
            List<UUID> logged = lifeContext.facts(user, Set.of(type), today, today).stream()
                .map(LifeFact::sourceId).toList();
            assertThat(logged).as("the sample of %s", type).isNotEmpty();
            List<String> cited = evidence.collect(feature, user, today).references();
            if (!cited.stream().map(FactEvidenceIT::id).toList().containsAll(logged)) {
                missing.add(type);
            }
        }
        assertThat(missing).as("kinds of fact that never reach the evidence").isEmpty();
    }

    @Test
    void aCitedFactSaysWhatAndWhenInTheWordsOfItsDomain() {
        LocalDate today = LocalDate.now(FactSamples.ZONE);
        UUID user = samples.owner();
        samples.facts(today).get(FactType.SUPPLEMENT).accept(user);

        var result = evidence.collect(AiFeature.HYPOTHESIS, user, today);

        assertThat(result.evidence()).hasSize(1);
        assertThat(result.evidence().keySet().iterator().next()).startsWith("supplement:");
        assertThat(result.evidence().values().iterator().next())
            .startsWith("Étrend-kiegészítő · " + today + " · ").contains("Cink");
    }

    @Test
    void aCitedFactHoldsWhileItsRowDoes() {
        LocalDate today = LocalDate.now(FactSamples.ZONE);
        for (FactType type : FactType.values()) {
            if (!AiFeature.HYPOTHESIS.profile().orElseThrow().shows(type)) {
                continue;
            }
            UUID user = samples.owner();
            samples.facts(today).get(type).accept(user);
            List<String> cited = evidence.collect(AiFeature.HYPOTHESIS, user, today).references();

            assertThat(cited).as("%s", type).isNotEmpty()
                .allMatch(ref -> evidence.exists(user, ref))
                .noneMatch(ref -> evidence.exists(samples.owner(), ref));

            type.tables().forEach(table ->
                jdbc.update("update " + table + " set is_deleted = true where created_by = ?", user));
            assertThat(cited).as("deleted %s", type).noneMatch(ref -> evidence.exists(user, ref));
        }
    }

    /** A weekly slot says what he meant to do, a life sign is the app's own sum of the other logs. */
    @ParameterizedTest
    @EnumSource(value = FactType.class, names = {"PLANNED_SESSION", "NEEDS"})
    void whatIsNoRecordOfADayIsNotEvidence(FactType type) {
        LocalDate today = LocalDate.now(FactSamples.ZONE);
        UUID user = samples.owner();
        samples.facts(today).get(type).accept(user);

        for (AiFeature feature : List.of(AiFeature.HYPOTHESIS, AiFeature.RECHECK)) {
            assertThat(evidence.collect(feature, user, today).references()).as(feature.name()).isEmpty();
        }
    }

    @Test
    void aDecisionIsCitedWithWhatCameOfIt() {
        LocalDate today = LocalDate.now(FactSamples.ZONE);
        UUID user = samples.owner();
        journal.createReviewedDecision(user, today.minusDays(14), "Korábban fekszem", 4, "jobban aludtam",
            today.atTime(0, 1).atZone(FactSamples.ZONE).toInstant());

        assertThat(evidence.collect(AiFeature.HYPOTHESIS, user, today).evidence().values()).singleElement().asString()
            .startsWith("Döntés · " + today + " · ").contains("jobban aludtam")
            .contains(today.minusDays(14).toString()).contains("Döntés: Korábban fekszem");
    }

    @Test
    void aPeriodIsCitedWithItsLastAndItsFirstDay() {
        LocalDate today = LocalDate.now(FactSamples.ZONE);
        UUID user = samples.owner();
        recoveries.open(user, PlannedSkipEntity.Reason.ILLNESS, today.minusDays(4),
            RecoveryPeriodEntity.Estimate.FEW_DAYS);

        assertThat(evidence.collect(AiFeature.HYPOTHESIS, user, today).evidence().values()).singleElement().asString()
            .startsWith("Kímélő mód · " + today + " · ").contains("5. nap")
            .contains(today.minusDays(4).toString()).contains("1. nap");
    }

    /** Under two names one record would count as two, and an old card would get „new” evidence by ageing. */
    @Test
    void oneRecordHasOneNameHoweverManyThereAre() {
        LocalDate today = LocalDate.now(FactSamples.ZONE);
        UUID user = samples.owner();
        for (int i = 0; i < 25; i++) {
            train.createSportSession(user, today.minusDays(i), "skiing", null, null, "6.0");
        }

        assertThat(evidence.collect(AiFeature.HYPOTHESIS, user, today).references()).isNotEmpty()
            .allMatch(ref -> ref.startsWith("sport_session:"));
    }

    private static UUID id(String reference) {
        return UUID.fromString(reference.substring(reference.indexOf(':') + 1));
    }
}
