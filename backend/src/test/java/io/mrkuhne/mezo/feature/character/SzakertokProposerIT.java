package io.mrkuhne.mezo.feature.character;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.entity.AppUserEntity;
import io.mrkuhne.mezo.feature.character.entity.CharacterClaimEntity;
import io.mrkuhne.mezo.feature.character.entity.CharacterDimensionEntity;
import io.mrkuhne.mezo.feature.character.entity.ClaimConfidenceHistoryEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ClaimEvidenceEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ClaimFeedbackEnvelope;
import io.mrkuhne.mezo.feature.character.repository.CharacterClaimRepository;
import io.mrkuhne.mezo.feature.character.repository.CharacterDimensionRepository;
import io.mrkuhne.mezo.feature.character.service.szakertok.SzakertokProposer;
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentEntity;
import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import io.mrkuhne.mezo.feature.proactive.repository.PredictionRepository;
import io.mrkuhne.mezo.support.populator.PredictionPopulator;
import io.mrkuhne.mezo.feature.proactive.repository.ExperimentRepository;
import io.mrkuhne.mezo.feature.season.SeasonFixture;
import io.mrkuhne.mezo.feature.season.entity.SeasonEntity;
import io.mrkuhne.mezo.feature.season.entity.SeasonExperimentEntity;
import io.mrkuhne.mezo.feature.season.repository.SeasonExperimentRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.ExperimentPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;

/** The one-experiment-a-day proposer of Szakértők (mezo-r36n9.362 S2), answers scripted through the fake LLM. */
@ActiveProfiles("companion-fake")
@Import(SeasonFixture.class)
class SzakertokProposerIT extends AbstractIntegrationTest {

    private static final LocalDate TODAY = LocalDate.now(ZoneId.of("Europe/Budapest"));

    @Autowired private SzakertokProposer proposer;
    @Autowired private OwnerProperties ownerProperties;
    @Autowired private UserPopulator userPopulator;
    @Autowired private SleepLogPopulator sleepLogPopulator;
    @Autowired private ExperimentPopulator experimentPopulator;
    @Autowired private ExperimentRepository experiments;
    @Autowired private PredictionRepository predictions;
    @Autowired private PredictionPopulator predictionPopulator;
    @Autowired private CharacterDimensionRepository dimensions;
    @Autowired private CharacterClaimRepository claims;
    @Autowired private SeasonFixture fixture;
    @Autowired private io.mrkuhne.mezo.support.populator.PausePopulator pausePopulator;
    @Autowired private SeasonExperimentRepository seasonExperiments;

    private UUID owner() {
        AppUserEntity user = userPopulator.createUser(ownerProperties.ownerEmail());
        user.setPremium(true);
        return userPopulator.save(user).getId();
    }

    private CharacterClaimEntity claim(UUID owner, String expert, String text, boolean sensitive) {
        CharacterDimensionEntity dim = new CharacterDimensionEntity();
        dim.setCreatedBy(owner);
        dim.setKey("dim-" + UUID.randomUUID().toString().substring(0, 6));
        dim.setTitle("Dimenzió");
        dim.setKind("CORE");
        dim.setExpertKey(expert);
        UUID dimId = dimensions.save(dim).getId();
        CharacterClaimEntity c = new CharacterClaimEntity();
        c.setCreatedBy(owner);
        c.setDimensionId(dimId);
        c.setText(text);
        c.setConfidence(new BigDecimal("0.60"));
        c.setStatus("ACTIVE");
        c.setProposedBy(expert);
        c.setEvidence(new ClaimEvidenceEnvelope(List.of()));
        c.setSensitive(sensitive);
        c.setUserFeedback(new ClaimFeedbackEnvelope(List.of()));
        c.setConfidenceHistory(new ClaimConfidenceHistoryEnvelope(List.of()));
        return claims.save(c);
    }

    /** Sleep rows with a quality on {@code n} of the last 14 days (the days before today). */
    private void sleepData(UUID owner, int n) {
        for (int i = 1; i <= n; i++) {
            sleepLogPopulator.createSleepLog(owner, TODAY.minusDays(i), new BigDecimal("7.0"), 6);
        }
    }

    private List<ExperimentEntity> council(UUID owner) {
        return experiments.findByCreatedByAndSourceAndStatusInAndDeletedFalseOrderByGeneratedAtDesc(owner,
                ExperimentEntity.SOURCE_COUNCIL, List.of("proposed", "active", "completed", "dismissed"));
    }

    /** Plants the scripted answer in the claim's own text (the fake LLM reads it from the payload). */
    private CharacterClaimEntity scripted(UUID owner, String json) {
        CharacterClaimEntity c = claim(owner, "szomnologus", "Későn fekszel le.", false);
        c.setText("Későn fekszel le. [fake-szakertok-experiment:" + json.replace("CLAIM", c.getId().toString()) + "]");
        return claims.save(c);
    }

    @Test
    void testPropose_shouldSave_whenOutputValid() {
        UUID owner = owner();
        CharacterClaimEntity claim = claim(owner, "szomnologus", "Későn fekszel le.", false);
        sleepData(owner, 12);

        Optional<ExperimentEntity> offer = proposer.proposeExperiment(owner, TODAY);

        assertThat(offer).isPresent();
        ExperimentEntity e = council(owner).getFirst();
        assertThat(e.getSource()).isEqualTo("council");
        assertThat(e.getStatus()).isEqualTo("proposed");
        assertThat(e.getExpertKey()).isEqualTo("szomnologus");
        assertThat(e.getSourceClaimId()).isEqualTo(claim.getId());
        assertThat(e.getMetricKey()).isEqualTo("sleep_avg");
        assertThat(e.getTotalDays()).isEqualTo(14);
        assertThat(e.getAskText()).isEqualTo("Megcsináltad tegnap?");
    }

    @Test
    void testPropose_shouldDiscard_whenMetricNotAllowed() {
        UUID owner = owner();
        sleepData(owner, 12);
        scripted(owner, "{\"claimId\":\"CLAIM\",\"expertKey\":\"szomnologus\",\"title\":\"Cím\",\"hypothesis\":\"H\","
                + "\"askText\":\"Megcsináltad tegnap?\",\"metricKey\":\"weight_trend\",\"expectedDirection\":\"down\"}");

        assertThat(proposer.proposeExperiment(owner, TODAY)).isEmpty();
        assertThat(council(owner)).isEmpty();
    }

    // mezo-r36n9.573: a good offer was lost because „tegnap” stood at the front of the question
    @Test
    void testPropose_shouldSave_whenYesterdayStandsAtTheFrontOfTheQuestion() {
        UUID owner = owner();
        sleepData(owner, 12);
        scripted(owner, "{\"claimId\":\"CLAIM\",\"expertKey\":\"szomnologus\",\"title\":\"Cím\",\"hypothesis\":\"H\","
                + "\"askText\":\"Tegnap három órával lefekvés előtt vacsoráztál?\",\"metricKey\":\"sleep_avg\","
                + "\"expectedDirection\":\"up\"}");

        assertThat(proposer.proposeExperiment(owner, TODAY)).isPresent();
    }

    @Test
    void testPropose_shouldDiscard_whenTheQuestionIsAboutTheDayBeforeYesterday() {
        UUID owner = owner();
        sleepData(owner, 12);
        scripted(owner, "{\"claimId\":\"CLAIM\",\"expertKey\":\"szomnologus\",\"title\":\"Cím\",\"hypothesis\":\"H\","
                + "\"askText\":\"Megcsináltad tegnapelőtt?\",\"metricKey\":\"sleep_avg\",\"expectedDirection\":\"up\"}");

        assertThat(proposer.proposeExperiment(owner, TODAY)).isEmpty();
    }

    @Test
    void testPropose_shouldDiscard_whenAskTextDoesNotAskAboutYesterday() {
        UUID owner = owner();
        sleepData(owner, 12);
        scripted(owner, "{\"claimId\":\"CLAIM\",\"expertKey\":\"szomnologus\",\"title\":\"Cím\",\"hypothesis\":\"H\","
                + "\"askText\":\"Megcsinálod ma este?\",\"metricKey\":\"sleep_avg\",\"expectedDirection\":\"up\"}");

        assertThat(proposer.proposeExperiment(owner, TODAY)).isEmpty();
        assertThat(council(owner)).isEmpty();
    }

    @Test
    void testPropose_shouldDiscard_whenExpertIsNotTheClaimsOwn() {
        UUID owner = owner();
        sleepData(owner, 12);
        scripted(owner, "{\"claimId\":\"CLAIM\",\"expertKey\":\"edzo\",\"title\":\"Cím\",\"hypothesis\":\"H\","
                + "\"askText\":\"Megcsináltad tegnap?\",\"metricKey\":\"sleep_avg\",\"expectedDirection\":\"up\"}");

        assertThat(proposer.proposeExperiment(owner, TODAY)).isEmpty();
    }

    @Test
    void testPropose_shouldDiscard_whenCoverageBelowTen() {
        UUID owner = owner();
        claim(owner, "szomnologus", "Későn fekszel le.", false);
        sleepData(owner, 9);

        assertThat(proposer.proposeExperiment(owner, TODAY)).isEmpty();
        assertThat(council(owner)).isEmpty();
    }

    @Test
    void testPropose_shouldSkip_whenCouncilExperimentOpen() {
        UUID owner = owner();
        claim(owner, "szomnologus", "Későn fekszel le.", false);
        sleepData(owner, 12);
        experimentPopulator.council(owner, "edzo", "energy", "up", TODAY.minusDays(2));

        assertThat(proposer.proposeExperiment(owner, TODAY)).isEmpty();
        assertThat(council(owner)).hasSize(1);
    }

    @Test
    void testPropose_shouldSkip_whenSeasonExperimentRunning() {
        UUID owner = fixture.owner("szak-season@test.local");
        claim(owner, "szomnologus", "Későn fekszel le.", false);
        sleepData(owner, 12);
        SeasonEntity season = fixture.plannedSeason(owner, SeasonFixture.draft());
        SeasonExperimentEntity running = new SeasonExperimentEntity();
        running.setCreatedBy(owner);
        running.setSeasonId(season.getId());
        running.setSubjectKind("text");
        running.setTitle("Egy évadi kísérlet");
        running.setStatus(SeasonExperimentEntity.STATUS_RUNNING);
        running.setStartDate(TODAY.minusDays(2));
        seasonExperiments.saveAndFlush(running);

        assertThat(proposer.proposeExperiment(owner, TODAY)).isEmpty();
        assertThat(council(owner)).isEmpty();
    }

    @Test
    void testPropose_shouldSkip_whenDismissedWithinSevenDays() {
        UUID owner = owner();
        claim(owner, "szomnologus", "Későn fekszel le.", false);
        sleepData(owner, 12);
        ExperimentEntity old = experimentPopulator.council(owner, "edzo", "energy", "up", null);
        old.setStatus("dismissed");
        old.setDecidedAt(Instant.now().minus(3, ChronoUnit.DAYS));
        experiments.saveAndFlush(old);

        assertThat(proposer.proposeExperiment(owner, TODAY)).isEmpty();

        old.setDecidedAt(Instant.now().minus(8, ChronoUnit.DAYS));
        experiments.saveAndFlush(old);

        assertThat(proposer.proposeExperiment(owner, TODAY)).isPresent();
    }

    @Test
    void testPropose_shouldSkip_whenClaimSensitive() {
        UUID owner = owner();
        claim(owner, "pszichologus", "Érzékeny téma.", true);
        sleepData(owner, 12);

        assertThat(proposer.proposeExperiment(owner, TODAY)).isEmpty();
        assertThat(council(owner)).isEmpty();
    }

    // ---------------------------------------------------------------- predictions (S3)

    private List<PredictionEntity> expertPredictions(UUID owner) {
        return predictions.findByCreatedByAndExpertKeyIsNotNullAndGeneratedAtGreaterThanEqualOrderByGeneratedAtDesc(
                owner, Instant.EPOCH);
    }

    /** Plants the scripted prediction answer in the claim's own text (the fake LLM reads it from the payload). */
    private CharacterClaimEntity scriptedPrediction(UUID owner, String json) {
        CharacterClaimEntity c = claim(owner, "edzo", "Rövid alvás után gyengébb vagy.", false);
        c.setText("Rövid alvás után gyengébb vagy. [fake-szakertok-prediction:" + json.replace("CLAIM", c.getId().toString()) + "]");
        return claims.save(c);
    }

    @Test
    void testPredict_shouldSave_whenValid() {
        UUID owner = owner();
        CharacterClaimEntity claim = scriptedPrediction(owner, "{\"claimId\":\"CLAIM\",\"expertKey\":\"edzo\","
                + "\"sentence\":\"Ha ma 6 óránál kevesebbet alszol, holnap kevesebbet alszol.\",\"metricKey\":\"sleep_avg\","
                + "\"targetOp\":\"lt\",\"targetValue\":6.5,\"dayOffset\":2,"
                + "\"condition\":{\"metricKey\":\"sleep_avg\",\"op\":\"lt\",\"value\":6}}");
        sleepData(owner, 12);

        Optional<PredictionEntity> saved = proposer.proposePrediction(owner, TODAY);

        assertThat(saved).isPresent();
        PredictionEntity p = expertPredictions(owner).getFirst();
        assertThat(p.getExpertKey()).isEqualTo("edzo");
        assertThat(p.getSourceClaimId()).isEqualTo(claim.getId());
        assertThat(p.getStatus()).isEqualTo("pending");
        assertThat(p.getMetricKey()).isEqualTo("sleep_avg");
        assertThat(p.getTargetOp()).isEqualTo("lt");
        assertThat(p.getTargetValue()).isEqualByComparingTo("6.5");
        assertThat(p.getValidFrom()).isEqualTo(TODAY.plusDays(2));
        assertThat(p.getValidTo()).isEqualTo(TODAY.plusDays(2));
        assertThat(p.getConditionMetric()).isEqualTo("sleep_avg");
        assertThat(p.getConditionDay()).isEqualTo(TODAY);
        assertThat(p.getConfidence()).isNull();
        assertThat(p.getBasis()).startsWith("Ha ma 6 óránál");
    }

    @Test
    void testPredict_shouldSaveWithoutCondition_whenUnscripted() {
        UUID owner = owner();
        claim(owner, "szomnologus", "Későn fekszel le.", false);
        sleepData(owner, 12);

        assertThat(proposer.proposePrediction(owner, TODAY)).isPresent();
        assertThat(expertPredictions(owner).getFirst().getConditionMetric()).isNull();
    }

    @Test
    void testPredict_shouldDiscard_whenValueImplausible() {
        UUID owner = owner();
        sleepData(owner, 12);
        scriptedPrediction(owner, "{\"claimId\":\"CLAIM\",\"expertKey\":\"edzo\",\"sentence\":\"Alszol.\","
                + "\"metricKey\":\"sleep_avg\",\"targetOp\":\"lt\",\"targetValue\":25,\"dayOffset\":1}");

        assertThat(proposer.proposePrediction(owner, TODAY)).isEmpty();
        assertThat(expertPredictions(owner)).isEmpty();
    }

    @Test
    void testPredict_shouldDiscard_whenExpertIsNotTheClaimsOwn() {
        UUID owner = owner();
        sleepData(owner, 12);
        scriptedPrediction(owner, "{\"claimId\":\"CLAIM\",\"expertKey\":\"doki\",\"sentence\":\"Alszol.\","
                + "\"metricKey\":\"sleep_avg\",\"targetOp\":\"lt\",\"targetValue\":6.5,\"dayOffset\":1}");

        assertThat(proposer.proposePrediction(owner, TODAY)).isEmpty();
    }

    @Test
    void testPredict_shouldDiscard_whenDayOffsetOutOfRange() {
        UUID owner = owner();
        sleepData(owner, 12);
        scriptedPrediction(owner, "{\"claimId\":\"CLAIM\",\"expertKey\":\"edzo\",\"sentence\":\"Alszol.\","
                + "\"metricKey\":\"sleep_avg\",\"targetOp\":\"lt\",\"targetValue\":6.5,\"dayOffset\":9}");

        assertThat(proposer.proposePrediction(owner, TODAY)).isEmpty();
    }

    @Test
    void testPredict_shouldSkip_whenThreePending() {
        UUID owner = owner();
        claim(owner, "szomnologus", "Későn fekszel le.", false);
        sleepData(owner, 12);
        for (int i = 1; i <= 3; i++) {
            PredictionEntity old = predictionPopulator.expert(owner, "edzo", "sleep_avg", "lt", "6.5", TODAY.plusDays(i));
            old.setGeneratedAt(Instant.now().minus(2, ChronoUnit.DAYS));
            predictions.saveAndFlush(old);
        }

        assertThat(proposer.proposePrediction(owner, TODAY)).isEmpty();
        assertThat(expertPredictions(owner)).hasSize(3);
    }

    @Test
    void testPredict_shouldSkip_whenAlreadyOneToday() {
        UUID owner = owner();
        claim(owner, "szomnologus", "Későn fekszel le.", false);
        sleepData(owner, 12);
        assertThat(proposer.proposePrediction(owner, TODAY)).isPresent();

        assertThat(proposer.proposePrediction(owner, TODAY)).isEmpty();
        assertThat(expertPredictions(owner)).hasSize(1);
    }

    @Test
    void testPredict_shouldSkip_whenCoverageBelowTen() {
        UUID owner = owner();
        claim(owner, "szomnologus", "Későn fekszel le.", false);
        sleepData(owner, 9);

        assertThat(proposer.proposePrediction(owner, TODAY)).isEmpty();
    }

    @Test
    void testPropose_shouldIgnoreExpiredOffer_forTheQuietPeriod() {
        UUID owner = owner();
        claim(owner, "szomnologus", "Későn fekszel le.", false);
        sleepData(owner, 12);
        ExperimentEntity expired = experimentPopulator.council(owner, "edzo", "energy", "up", null);
        expired.setStatus("dismissed");   // expired by the job: no decidedAt, so no „Most nem”
        experiments.saveAndFlush(expired);

        assertThat(proposer.proposeExperiment(owner, TODAY)).isPresent();
    }

    @Test
    void testPropose_shouldNotCountPausedDaysAsCoverage() {
        UUID owner = owner();
        claim(owner, "szomnologus", "Későn fekszel le.", false);
        sleepData(owner, 12);   // days -1 … -12: enough
        var zone = io.mrkuhne.mezo.feature.auth.service.LearningPauseService.ZONE;
        // pausing 3 of those days leaves 9 < 10
        pausePopulator.closed(owner, TODAY.minusDays(3).atStartOfDay(zone).toInstant(),
                TODAY.atStartOfDay(zone).toInstant());

        assertThat(proposer.proposeExperiment(owner, TODAY)).isEmpty();
        assertThat(council(owner)).isEmpty();
    }
}
