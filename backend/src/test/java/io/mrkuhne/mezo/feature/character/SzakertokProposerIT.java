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
    @Autowired private CharacterDimensionRepository dimensions;
    @Autowired private CharacterClaimRepository claims;
    @Autowired private SeasonFixture fixture;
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
}
