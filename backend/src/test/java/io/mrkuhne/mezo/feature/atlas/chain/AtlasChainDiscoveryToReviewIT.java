package io.mrkuhne.mezo.feature.atlas.chain;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasDiscoveryList;
import io.mrkuhne.mezo.api.dto.AtlasExperimentDecisionRequest;
import io.mrkuhne.mezo.api.dto.AtlasExperimentDecisionResponse;
import io.mrkuhne.mezo.api.dto.AtlasExperimentDraft;
import io.mrkuhne.mezo.api.dto.AtlasExperimentResultView;
import io.mrkuhne.mezo.api.dto.AtlasReviewScene;
import io.mrkuhne.mezo.api.dto.AtlasReviewStoryboard;
import io.mrkuhne.mezo.api.dto.AtlasTwin;
import io.mrkuhne.mezo.api.dto.AtlasTwinNodeDetail;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.atlas.discovery.AtlasW4Support;
import io.mrkuhne.mezo.feature.atlas.experiment.entity.AtlasExperimentDayEntity;
import io.mrkuhne.mezo.feature.atlas.experiment.entity.AtlasExperimentEntity;
import io.mrkuhne.mezo.feature.atlas.experiment.entity.ExperimentMetricsJson;
import io.mrkuhne.mezo.feature.atlas.experiment.entity.ExperimentSafetyJson;
import io.mrkuhne.mezo.feature.atlas.experiment.repository.AtlasExperimentDayRepository;
import io.mrkuhne.mezo.feature.atlas.experiment.repository.AtlasExperimentRepository;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;

/**
 * The integrated flow of brief §17 on one synthetic owner, every hop over HTTP: a statistical observation is listed as
 * a discovery, the twin holds it under the same id, a personal experiment tests it, its result and the owner's decision
 * are recorded, the period review shows that result, and the twin holds the finished experiment as confirmed knowledge
 * with evidence that points back at the discovery. No model call: every number is read by code.
 */
class AtlasChainDiscoveryToReviewIT extends AtlasW4Support {

    @Autowired private AtlasExperimentRepository experiments;
    @Autowired private AtlasExperimentDayRepository days;
    @Autowired private AtlasEventService events;

    /** Ten followed days that ended two days ago, on top of the seeded series, testing the given discovery. */
    private AtlasExperimentEntity endedExperiment(UUID owner, UUID sourcePattern) {
        int planned = 10;
        LocalDate start = ownerToday.today().minusDays(planned + 1L);
        AtlasExperimentEntity e = new AtlasExperimentEntity();
        e.setCreatedBy(owner);
        e.setTitle("Több lépés");
        e.setHypothesis("Ha többet lépek, alacsonyabb lesz a nyugalmi pulzusom.");
        e.setProtocol("Naponta legalább ezer lépéssel többet teszek meg, mint az előző héten.");
        e.setMetrics(new ExperimentMetricsJson(List.of(new ExperimentMetricsJson.Item("resting-hr", true))));
        e.setExpectedDirection("down");
        e.setStatus(AtlasExperimentEntity.STATUS_RUNNING);
        e.setStartDate(start);
        e.setPlannedDays(planned);
        e.setBaselineDays(7);
        e.setSourcePatternId(sourcePattern);
        e.setSafety(new ExperimentSafetyJson(true, List.of()));
        e = experiments.saveAndFlush(e);
        for (int i = 0; i < planned; i++) {
            AtlasExperimentDayEntity day = new AtlasExperimentDayEntity();
            day.setCreatedBy(owner);
            day.setExperimentId(e.getId());
            day.setDay(start.plusDays(i));
            day.setFollowed(true);
            days.saveAndFlush(day);
        }
        return e;
    }

    @Test
    void testChain_shouldCarryOneObservationFromDiscoveryToTheReviewAndTheTwin() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID owner = ownerId();
        seedStrongPair(owner, 30); // steps rise and the resting pulse falls for 30 days ending yesterday
        PatternEntity pattern = stepsToHr(owner, PatternEntity.STATUS_MONITORING, 42, 14);
        String patternNode = "pattern:" + pattern.getId();

        // 1-2. the observation is a discovery with evidence
        AtlasDiscoveryList discoveries = getForBody("/api/atlas/discoveries", auth, HttpStatus.OK, AtlasDiscoveryList.class);
        assertThat(discoveries.getDiscoveries()).anySatisfy(d -> {
            assertThat(d.getId()).isEqualTo(pattern.getId());
            assertThat(d.getEvidenceRefs()).isNotEmpty();
        });

        // 3. the twin holds the same observation under the same id, not yet as confirmed knowledge
        AtlasTwin twin = getForBody("/api/atlas/twin", auth, HttpStatus.OK, AtlasTwin.class);
        assertThat(twin.getNodes()).anySatisfy(n -> {
            assertThat(n.getId()).isEqualTo(patternNode);
            assertThat(n.getCategory()).isNotEqualTo("confirmed_insight");
        });

        // 6. a safe experiment is offered for it (nothing is created by the offer)
        AtlasExperimentDraft draft = postForBody("/api/atlas/discoveries/" + pattern.getId() + "/experiment-draft", null, auth,
            HttpStatus.OK, AtlasExperimentDraft.class);
        assertThat(draft).isNotNull();
        assertThat(experiments.findByCreatedByAndDeletedFalseOrderByStartDateDescCreatedAtDesc(owner)).isEmpty();

        // 7-9. the experiment ran and ended; its result is computed from the owner's own baseline
        AtlasExperimentEntity experiment = endedExperiment(owner, pattern.getId());
        AtlasExperimentResultView result = getForBody("/api/atlas/experiments/" + experiment.getId() + "/result", auth,
            HttpStatus.OK, AtlasExperimentResultView.class);
        assertThat(result.getExperiment().getStatus()).isEqualTo("completed");
        assertThat(result.getVerdict()).isEqualTo("supported");

        AtlasExperimentDecisionResponse decided = postForBody("/api/atlas/experiments/" + experiment.getId() + "/decision",
            AtlasExperimentDecisionRequest.builder().decision("keep").build(), auth, HttpStatus.OK,
            AtlasExperimentDecisionResponse.class);
        assertThat(decided.getExperiment().getDecision()).isEqualTo("keep");
        assertThat(events.recent(owner, Set.of(AtlasEventService.EXPERIMENT_CLOSED), Instant.EPOCH, Instant.now().plusSeconds(60)))
            .anySatisfy(ev -> assertThat(ev.getObjectId()).isEqualTo(experiment.getId()));

        // 10. the review of the period shows that result, with the experiment as its evidence
        LocalDate today = ownerToday.today();
        AtlasReviewStoryboard review = getForBody("/api/atlas/reviews/storyboard?kind=custom&from=" + today.minusDays(21)
            + "&to=" + today.minusDays(1), auth, HttpStatus.OK, AtlasReviewStoryboard.class);
        AtlasReviewScene scene = review.getScenes().stream().filter(s -> "experiment_results".equals(s.getKind())).findFirst()
            .orElseThrow(() -> new AssertionError("no experiment_results scene in " + review.getScenes().stream()
                .map(AtlasReviewScene::getKind).toList()));
        assertThat(scene.getBlocks()).anySatisfy(b -> {
            assertThat(b.getType()).isEqualTo("experiment_result");
            assertThat(String.valueOf(b.getPayload().get("experimentId"))).isEqualTo(experiment.getId().toString());
            assertThat(b.getPayload()).containsEntry("verdict", "supported").containsEntry("decision", "keep");
            assertThat(b.getEvidenceRefs()).contains("experiment:" + experiment.getId());
        });

        // 11. the knowledge picture now holds the finished experiment as confirmed, pointing back at the discovery
        AtlasTwinNodeDetail node = getForBody("/api/atlas/twin/nodes/experiment/" + experiment.getId(), auth, HttpStatus.OK,
            AtlasTwinNodeDetail.class);
        assertThat(node.getNode().getCategory()).isEqualTo("confirmed_insight");
        assertThat(node.getNode().getEvidenceRefs()).extracting(r -> r.getId())
            .contains("experiment:" + experiment.getId(), patternNode);
        assertThat(node.getNode().getAllowedActions()).isEmpty(); // actions belong to the experiment screen
    }
}
