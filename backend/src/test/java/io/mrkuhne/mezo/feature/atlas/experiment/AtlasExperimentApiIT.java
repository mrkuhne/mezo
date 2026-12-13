package io.mrkuhne.mezo.feature.atlas.experiment;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasExperiment;
import io.mrkuhne.mezo.api.dto.AtlasExperimentAbortRequest;
import io.mrkuhne.mezo.api.dto.AtlasExperimentDecisionRequest;
import io.mrkuhne.mezo.api.dto.AtlasExperimentDecisionResponse;
import io.mrkuhne.mezo.api.dto.AtlasExperimentDraft;
import io.mrkuhne.mezo.api.dto.AtlasExperimentDraftRequest;
import io.mrkuhne.mezo.api.dto.AtlasExperimentList;
import io.mrkuhne.mezo.api.dto.AtlasExperimentMetricInput;
import io.mrkuhne.mezo.api.dto.AtlasExperimentObservationRequest;
import io.mrkuhne.mezo.api.dto.AtlasExperimentResultView;
import io.mrkuhne.mezo.feature.atlas.core.repository.AtlasEventRepository;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.atlas.discovery.AtlasW4Support;
import io.mrkuhne.mezo.feature.atlas.experiment.entity.AtlasExperimentDayEntity;
import io.mrkuhne.mezo.feature.atlas.experiment.entity.AtlasExperimentEntity;
import io.mrkuhne.mezo.feature.atlas.experiment.entity.ExperimentMetricsJson;
import io.mrkuhne.mezo.feature.atlas.experiment.entity.ExperimentSafetyJson;
import io.mrkuhne.mezo.feature.atlas.experiment.repository.AtlasExperimentDayRepository;
import io.mrkuhne.mezo.feature.atlas.experiment.repository.AtlasExperimentRepository;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEventEntity;
import io.mrkuhne.mezo.feature.companion.repository.PatternEventRepository;
import io.mrkuhne.mezo.support.populator.ExperimentPopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;

/** HTTP round-trips through the generated AtlasExperimentApi: the life cycle, every verdict, write-back, read-only rows. */
class AtlasExperimentApiIT extends AtlasW4Support {

    @Autowired private AtlasExperimentRepository experiments;
    @Autowired private AtlasExperimentDayRepository days;
    @Autowired private AtlasEventRepository eventRepository;
    @Autowired private PatternEventRepository patternEvents;
    @Autowired private ExperimentPopulator proactiveExperiments;
    @Autowired private AtlasDataUseService dataUseService;

    private static AtlasExperimentDraftRequest draftRequest(String protocol, String metric, int plannedDays) {
        return AtlasExperimentDraftRequest.builder()
            .title("Korai lefekvés").hypothesis("Ha korábban fekszem le, alacsonyabb lesz a nyugalmi pulzusom.")
            .protocol(protocol).expectedDirection("down").plannedDays(plannedDays).baselineDays(7)
            .metrics(List.of(AtlasExperimentMetricInput.builder().metric(metric).primary(true).build())).build();
    }

    private static final String SAFE = "Este 30 perccel korábban fekszem le, és legalább 8 órát alszom.";

    private AtlasExperiment start(HttpHeaders auth, AtlasExperimentDraftRequest request) {
        return postForBody("/api/atlas/experiments", request, auth, HttpStatus.CREATED, AtlasExperiment.class);
    }

    /** An experiment whose whole window is already in the past, with a resting pulse series and the given followed days. */
    private AtlasExperimentEntity ended(UUID owner, UUID sourcePattern, String direction, int[] baseline, int[] during, boolean[] followed) {
        int planned = during.length;
        LocalDate start = ownerToday.today().minusDays(planned + 1L);
        AtlasExperimentEntity e = new AtlasExperimentEntity();
        e.setCreatedBy(owner);
        e.setTitle("Korai lefekvés");
        e.setHypothesis("Ha korábban fekszem le, alacsonyabb lesz a nyugalmi pulzusom.");
        e.setProtocol(SAFE);
        e.setMetrics(new ExperimentMetricsJson(List.of(new ExperimentMetricsJson.Item("resting-hr", true))));
        e.setExpectedDirection(direction);
        e.setStatus(AtlasExperimentEntity.STATUS_RUNNING);
        e.setStartDate(start);
        e.setPlannedDays(planned);
        e.setBaselineDays(baseline.length);
        e.setSourcePatternId(sourcePattern);
        e.setSafety(new ExperimentSafetyJson(true, List.of()));
        e = experiments.saveAndFlush(e);
        for (int i = 0; i < baseline.length; i++) {
            if (baseline[i] > 0) {
                dailyMetrics.createDay(owner, start.minusDays(baseline.length - i), 5000, baseline[i]);
            }
        }
        for (int i = 0; i < planned; i++) {
            if (during[i] > 0) {
                dailyMetrics.createDay(owner, start.plusDays(i), 5000, during[i]);
            }
            AtlasExperimentDayEntity day = new AtlasExperimentDayEntity();
            day.setCreatedBy(owner);
            day.setExperimentId(e.getId());
            day.setDay(start.plusDays(i));
            day.setFollowed(followed[i]);
            days.saveAndFlush(day);
        }
        return e;
    }

    private static boolean[] all(int n, boolean v) {
        boolean[] out = new boolean[n];
        java.util.Arrays.fill(out, v);
        return out;
    }

    private AtlasExperimentResultView result(HttpHeaders auth, UUID id) {
        return getForBody("/api/atlas/experiments/" + id + "/result", auth, HttpStatus.OK, AtlasExperimentResultView.class);
    }

    private static final int[] BASE = {70, 71, 69, 70, 72, 71, 70, 69, 71, 70};
    private static final int[] LOWER = {64, 65, 63, 64, 66, 65, 64, 63, 65, 64};

    // -------------------------------------------------------------------------------------------------- life cycle

    @Test
    void testStart_shouldCreateARunningExperimentWithABaselinePreview() {
        HttpHeaders auth = ownerAuthHeaders();
        AtlasExperimentDraft draft = postForBody("/api/atlas/experiments/drafts", draftRequest(SAFE, "resting-hr", 14), auth,
            HttpStatus.OK, AtlasExperimentDraft.class);
        assertThat(draft.getSafety().getAllowed()).isTrue();
        assertThat(draft.getBaselinePreview()).hasSize(1);
        assertThat(draft.getWarnings()).extracting(w -> w.getCode()).contains("no_baseline_data");

        AtlasExperiment started = start(auth, draftRequest(SAFE, "resting-hr", 14));

        assertThat(started.getSource()).isEqualTo("atlas");
        assertThat(started.getStatus()).isEqualTo("running");
        assertThat(started.getVerdict()).isEqualTo("running");
        assertThat(started.getEditable()).isTrue();
        assertThat(started.getPeriod().getPlannedDays()).isEqualTo(14);
        assertThat(getForBody("/api/atlas/experiments/" + started.getId(), auth, HttpStatus.OK, AtlasExperiment.class).getId())
            .isEqualTo(started.getId());
        assertThat(getForBody("/api/atlas/experiments?status=running", auth, HttpStatus.OK, AtlasExperimentList.class)
            .getExperiments()).extracting(AtlasExperiment::getId).contains(started.getId());
        assertThat(eventRepository.findByCreatedByAndOccurredAtGreaterThanAndDeletedFalseOrderByOccurredAtAscIdAsc(ownerId(), Instant.EPOCH,
            PageRequest.of(0, 50))).anySatisfy(e -> assertThat(e.getType()).isEqualTo("experiment_started"));
    }

    @Test
    void testStart_shouldRefuseAnUnsafeDraftWith409_andNeverStoreIt() {
        HttpHeaders auth = ownerAuthHeaders();

        AtlasExperimentDraft draft = postForBody("/api/atlas/experiments/drafts",
            draftRequest("Megduplázom a gyógyszer adagját.", "resting-hr", 14), auth, HttpStatus.OK, AtlasExperimentDraft.class);
        assertThat(draft.getSafety().getAllowed()).isFalse();
        assertThat(draft.getSafety().getReasons()).extracting(r -> r.getCode()).contains("medication_change");
        assertThat(draft.getSafety().getSafeAlternative()).isNotBlank();

        ResponseHolder r = new ResponseHolder(exchangeForResponse(HttpMethod.POST, "/api/atlas/experiments",
            draftRequest("Megduplázom a gyógyszer adagját.", "resting-hr", 14), auth));
        assertThat(r.status()).isEqualTo(HttpStatus.CONFLICT);
        assertThat(r.body()).contains("ATLAS_EXPERIMENT_UNSAFE");
        assertThat(experiments.findByCreatedByAndDeletedFalseOrderByStartDateDescCreatedAtDesc(ownerId())).isEmpty();
    }

    private record ResponseHolder(org.springframework.http.ResponseEntity<String> response) {
        HttpStatus status() {
            return HttpStatus.valueOf(response.getStatusCode().value());
        }

        String body() {
            return response.getBody();
        }
    }

    @Test
    void testStart_shouldAskForAnAcknowledgement_whenAnotherRunningExperimentSharesTheMetric() {
        HttpHeaders auth = ownerAuthHeaders();
        start(auth, draftRequest(SAFE, "resting-hr", 14));

        AtlasExperimentDraft draft = postForBody("/api/atlas/experiments/drafts", draftRequest(SAFE, "resting-hr", 14), auth,
            HttpStatus.OK, AtlasExperimentDraft.class);
        assertThat(draft.getOverlapsWith()).hasSize(1);

        assertThat(exchangeForResponse(HttpMethod.POST, "/api/atlas/experiments", draftRequest(SAFE, "resting-hr", 14), auth)
            .getStatusCode()).isEqualTo(HttpStatus.CONFLICT);

        AtlasExperimentDraftRequest acknowledged = draftRequest(SAFE, "resting-hr", 14);
        acknowledged.setAcknowledgeOverlap(true);
        AtlasExperiment second = start(auth, acknowledged);
        assertThat(second.getOverlapsWith()).hasSize(1);
    }

    @Test
    void testObservation_shouldCountAdherence_andRefuseDaysOutsideTheWindow() {
        HttpHeaders auth = ownerAuthHeaders();
        AtlasExperiment started = start(auth, draftRequest(SAFE, "resting-hr", 14));
        String base = "/api/atlas/experiments/" + started.getId() + "/observations/";
        LocalDate today = ownerToday.today();

        AtlasExperiment updated = putForBody(base + today, AtlasExperimentObservationRequest.builder().followed(true).note("ok").build(),
            auth, HttpStatus.OK, AtlasExperiment.class);
        assertThat(updated.getAdherence().getFollowedDays()).isEqualTo(1);

        putForBody(base + today.plusDays(1), AtlasExperimentObservationRequest.builder().followed(true).build(), auth,
            HttpStatus.BAD_REQUEST, String.class);
        putForBody(base + today.minusDays(1), AtlasExperimentObservationRequest.builder().followed(true).build(), auth,
            HttpStatus.BAD_REQUEST, String.class);
    }

    @Test
    void testAbort_shouldCloseTheExperiment_andTheResultSaysAborted() {
        HttpHeaders auth = ownerAuthHeaders();
        AtlasExperiment started = start(auth, draftRequest(SAFE, "resting-hr", 14));

        AtlasExperiment aborted = postForBody("/api/atlas/experiments/" + started.getId() + "/abort",
            AtlasExperimentAbortRequest.builder().reason("beteg lettem").build(), auth, HttpStatus.OK, AtlasExperiment.class);

        assertThat(aborted.getStatus()).isEqualTo("aborted");
        assertThat(aborted.getVerdict()).isEqualTo("aborted");
        assertThat(result(auth, started.getId()).getVerdict()).isEqualTo("aborted");
        assertThat(eventRepository.findByCreatedByAndOccurredAtGreaterThanAndDeletedFalseOrderByOccurredAtAscIdAsc(ownerId(), Instant.EPOCH,
            PageRequest.of(0, 50))).anySatisfy(e -> assertThat(e.getType()).isEqualTo("experiment_closed"));
        postForBody("/api/atlas/experiments/" + started.getId() + "/abort", null, auth, HttpStatus.CONFLICT, String.class);
    }

    @Test
    void testDecision_shouldNeedAnEndedExperiment_andExtendShouldAddDays() {
        HttpHeaders auth = ownerAuthHeaders();
        AtlasExperiment started = start(auth, draftRequest(SAFE, "resting-hr", 14));
        String url = "/api/atlas/experiments/" + started.getId() + "/decision";

        postForBody(url, AtlasExperimentDecisionRequest.builder().decision("keep").build(), auth, HttpStatus.CONFLICT, String.class);
        AtlasExperimentDecisionResponse extended = postForBody(url,
            AtlasExperimentDecisionRequest.builder().decision("extend").extraDays(7).build(), auth, HttpStatus.OK,
            AtlasExperimentDecisionResponse.class);
        assertThat(extended.getExperiment().getPeriod().getPlannedDays()).isEqualTo(21);
    }

    @Test
    void testDecision_extend_shouldRefuseAnExtensionPastTheSafetyMaxDays() {
        HttpHeaders auth = ownerAuthHeaders();
        AtlasExperiment started = start(auth, draftRequest(SAFE, "resting-hr", 21));
        String url = "/api/atlas/experiments/" + started.getId() + "/decision";

        postForBody(url, AtlasExperimentDecisionRequest.builder().decision("extend").extraDays(14).build(), auth,
            HttpStatus.CONFLICT, String.class);
        AtlasExperimentDecisionResponse extended = postForBody(url,
            AtlasExperimentDecisionRequest.builder().decision("extend").extraDays(7).build(), auth, HttpStatus.OK,
            AtlasExperimentDecisionResponse.class);
        assertThat(extended.getExperiment().getPeriod().getPlannedDays()).isEqualTo(28);
        postForBody(url, AtlasExperimentDecisionRequest.builder().decision("extend").extraDays(1).build(), auth,
            HttpStatus.CONFLICT, String.class);
    }

    // -------------------------------------------------------------------------------------------------- verdicts

    @Test
    void testResult_supported_shouldWriteTheResultBackToTheDiscoveryOnce() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID owner = ownerId();
        PatternEntity pattern = stepsToHr(owner, PatternEntity.STATUS_MONITORING, 42, 14);
        AtlasExperimentEntity e = ended(owner, pattern.getId(), "down", BASE, LOWER, all(10, true));

        AtlasExperimentResultView view = result(auth, e.getId());

        assertThat(view.getVerdict()).isEqualTo("supported");
        assertThat(view.getResult().getMetrics()).hasSize(1);
        assertThat(view.getResult().getMetrics().getFirst().getMagnitude()).isEqualTo("large");
        assertThat(view.getExperiment().getStatus()).isEqualTo("completed");
        assertThat(view.getView().getBlocks()).extracting(b -> b.getType()).containsExactly("experiment_result");
        assertThat(view.getDataQuality().getLevel()).isIn("low", "moderate");

        AtlasExperimentDecisionResponse decided = postForBody("/api/atlas/experiments/" + e.getId() + "/decision",
            AtlasExperimentDecisionRequest.builder().decision("keep").note("marad").build(), auth, HttpStatus.OK,
            AtlasExperimentDecisionResponse.class);
        assertThat(decided.getExperiment().getDecision()).isEqualTo("keep");
        assertThat(decided.getExperiment().getFollowUp()).isNotBlank();

        List<PatternEventEntity> replies = patternEvents.findByCreatedByAndPatternIdAndDeletedFalseOrderByOccurredAtAsc(owner, pattern.getId())
            .stream().filter(ev -> ev.getPayload() != null && "atlas_experiment".equals(ev.getPayload().channel())).toList();
        assertThat(replies).hasSize(1);
        assertThat(replies.getFirst().getPayload().choice()).isEqualTo("confirm");

        postForBody("/api/atlas/experiments/" + e.getId() + "/decision",
            AtlasExperimentDecisionRequest.builder().decision("drop").build(), auth, HttpStatus.CONFLICT, String.class);
        assertThat(patternEvents.findByCreatedByAndPatternIdAndDeletedFalseOrderByOccurredAtAsc(owner, pattern.getId()).stream()
            .filter(ev -> ev.getPayload() != null && "atlas_experiment".equals(ev.getPayload().channel())).count()).isEqualTo(1);
    }

    @Test
    void testResult_notSupported_shouldWriteARejectReply_andRepeatShouldReturnANextDraft() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID owner = ownerId();
        PatternEntity pattern = stepsToHr(owner, PatternEntity.STATUS_MONITORING, 42, 14);
        AtlasExperimentEntity e = ended(owner, pattern.getId(), "up", BASE, LOWER, all(10, true)); // wanted up, went down

        assertThat(result(auth, e.getId()).getVerdict()).isEqualTo("not_supported");
        AtlasExperimentDecisionResponse decided = postForBody("/api/atlas/experiments/" + e.getId() + "/decision",
            AtlasExperimentDecisionRequest.builder().decision("repeat").build(), auth, HttpStatus.OK, AtlasExperimentDecisionResponse.class);

        assertThat(decided.getNextDraft()).isNotNull();
        assertThat(decided.getNextDraft().getSourceDiscoveryId()).isEqualTo(pattern.getId());
        assertThat(patternEvents.findByCreatedByAndPatternIdAndDeletedFalseOrderByOccurredAtAsc(owner, pattern.getId()))
            .anySatisfy(ev -> {
                assertThat(ev.getPayload().channel()).isEqualTo("atlas_experiment");
                assertThat(ev.getPayload().choice()).isEqualTo("reject");
            });
    }

    @Test
    void testResult_shouldSayInconclusive_whenTheDifferenceCouldBeChance() {
        UUID owner = ownerId();
        // 5 vs 5 days, a few more higher ranks than lower ones, but nowhere near significant
        int[] baseline = {70, 72, 68, 71, 69, 0, 0, 0, 0, 0};
        int[] during = {71, 73, 70, 72, 68, 0, 0, 0, 0, 0};
        AtlasExperimentEntity e = ended(owner, null, "up", baseline, during, all(10, true));

        assertThat(result(ownerAuthHeaders(), e.getId()).getVerdict()).isEqualTo("inconclusive");
    }

    @Test
    void testResult_shouldNotShowValues_whenTheDataDomainWasSwitchedOffAfterTheStart() {
        UUID owner = ownerId();
        AtlasExperimentEntity e = ended(owner, null, "down", BASE, LOWER, all(10, true));
        dataUseService.set(owner, Map.of("recovery", false));
        try {
            AtlasExperimentResultView view = result(ownerAuthHeaders(), e.getId());

            assertThat(view.getVerdict()).isEqualTo("insufficient_data");
            assertThat(view.getResult().getMetrics().getFirst().getBaseline().getSampleSize()).isZero();
            assertThat(view.getResult().getMetrics().getFirst().getDuring().getSampleSize()).isZero();
        } finally {
            dataUseService.set(owner, Map.of("recovery", true));
        }
    }

    @Test
    void testResult_shouldSayNoChange_whenTheTwoPeriodsLookAlike() {
        UUID owner = ownerId();
        AtlasExperimentEntity e = ended(owner, null, "down", BASE, BASE, all(10, true));
        assertThat(result(ownerAuthHeaders(), e.getId()).getVerdict()).isEqualTo("no_change");
    }

    @Test
    void testResult_shouldSayInsufficientData_whenTheDuringPeriodHasTooFewDays() {
        UUID owner = ownerId();
        int[] sparse = {64, 65, 63, 0, 0, 0, 0, 0, 0, 0};
        AtlasExperimentEntity e = ended(owner, null, "down", BASE, sparse, all(10, true));

        AtlasExperimentResultView view = result(ownerAuthHeaders(), e.getId());

        assertThat(view.getVerdict()).isEqualTo("insufficient_data");
        assertThat(view.getDataQuality().getLevel()).isIn("high", "insufficient");
    }

    @Test
    void testResult_shouldSayNotFollowed_whenTheProtocolWasMostlySkipped() {
        UUID owner = ownerId();
        boolean[] followed = {true, true, true, false, false, false, false, false, false, false};
        AtlasExperimentEntity e = ended(owner, null, "down", BASE, LOWER, followed);

        AtlasExperimentResultView view = result(ownerAuthHeaders(), e.getId());

        assertThat(view.getVerdict()).isEqualTo("not_followed");
        assertThat(view.getExperiment().getAdherence().getShare().doubleValue()).isEqualTo(0.3);
        assertThat(view.getDataQuality().getReasons()).contains("not_followed");
    }

    @Test
    void testResult_shouldFlagOutliers_whenOneOddDayDecidesTheVerdict() {
        UUID owner = ownerId();
        // a rank test sees a clearly higher period, but one very low day drags the mean below the baseline:
        // with it the verdict is inconclusive, without it supported -> flagged
        int[] baseline = {60, 61, 62, 60, 61, 62, 60, 61, 62, 61};
        int[] during = {62, 63, 62, 63, 62, 63, 62, 63, 62, 20};
        AtlasExperimentEntity e = ended(owner, null, "up", baseline, during, all(10, true));

        AtlasExperimentResultView view = result(ownerAuthHeaders(), e.getId());

        assertThat(view.getDataQuality().getReasons()).contains("outliers");
        assertThat(view.getResult().getMetrics().getFirst().getOutliers()).isGreaterThan(0);
    }

    @Test
    void testResult_shouldNamePeriodsOfRecoveryAsAConfounder() {
        UUID owner = ownerId();
        AtlasExperimentEntity e = ended(owner, null, "down", BASE, LOWER, all(10, true));
        recoveryPeriods.ended(owner, io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Reason.ILLNESS,
            e.getStartDate().plusDays(2), e.getStartDate().plusDays(4));

        AtlasExperimentResultView view = result(ownerAuthHeaders(), e.getId());

        assertThat(view.getResult().getConfounders()).isNotEmpty();
        assertThat(view.getDataQuality().getReasons()).contains("confounded");
    }

    @Autowired private io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator recoveryPeriods;

    // -------------------------------------------------------------------------------------------------- read-only and access

    @Test
    void testForeignExperiments_shouldBeListedReadOnly_andRefuseEveryWrite() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID owner = ownerId();
        var proactive = proactiveExperiments.active(owner, "sleep-duration-h", "up", ownerToday.today().minusDays(2), 14);

        AtlasExperimentList list = getForBody("/api/atlas/experiments", auth, HttpStatus.OK, AtlasExperimentList.class);
        AtlasExperiment row = list.getExperiments().stream().filter(x -> x.getId().equals(proactive.getId())).findFirst().orElseThrow();
        assertThat(row.getSource()).isEqualTo("proactive");
        assertThat(row.getEditable()).isFalse();

        putForBody("/api/atlas/experiments/" + proactive.getId() + "/observations/" + ownerToday.today(),
            AtlasExperimentObservationRequest.builder().followed(true).build(), auth, HttpStatus.CONFLICT, String.class);
        postForBody("/api/atlas/experiments/" + proactive.getId() + "/abort", null, auth, HttpStatus.CONFLICT, String.class);
        postForBody("/api/atlas/experiments/" + proactive.getId() + "/decision",
            AtlasExperimentDecisionRequest.builder().decision("keep").build(), auth, HttpStatus.CONFLICT, String.class);
        getForBody("/api/atlas/experiments/" + proactive.getId() + "/result", auth, HttpStatus.CONFLICT, String.class);
        assertThat(getForBody("/api/atlas/experiments/" + proactive.getId(), auth, HttpStatus.OK, AtlasExperiment.class).getEditable()).isFalse();
    }

    @Test
    void testOverlapDraft_shouldSeeAForeignRunningExperimentOnTheSameMetric() {
        HttpHeaders auth = ownerAuthHeaders();
        proactiveExperiments.active(ownerId(), "resting-hr", "down", ownerToday.today().minusDays(1), 14);

        AtlasExperimentDraft draft = postForBody("/api/atlas/experiments/drafts", draftRequest(SAFE, "resting-hr", 14), auth,
            HttpStatus.OK, AtlasExperimentDraft.class);

        assertThat(draft.getOverlapsWith()).extracting(o -> o.getSource()).contains("proactive");
    }

    @Test
    void testEndpoints_shouldReturn401WithoutAToken_and404ForAnotherOwnersExperiment() {
        assertThat(exchangeForResponse(HttpMethod.GET, "/api/atlas/experiments", null, new HttpHeaders()).getStatusCode())
            .isEqualTo(HttpStatus.UNAUTHORIZED);
        assertThat(exchangeForResponse(HttpMethod.POST, "/api/atlas/experiments", draftRequest(SAFE, "resting-hr", 14), new HttpHeaders())
            .getStatusCode()).isEqualTo(HttpStatus.UNAUTHORIZED);

        AtlasExperiment mine = start(ownerAuthHeaders(), draftRequest(SAFE, "resting-hr", 14));
        RegisteredUser other = registerUser("experiment-b");
        String url = "/api/atlas/experiments/" + mine.getId();

        getForBody(url, other.headers(), HttpStatus.NOT_FOUND, String.class);
        getForBody(url + "/result", other.headers(), HttpStatus.NOT_FOUND, String.class);
        postForBody(url + "/abort", null, other.headers(), HttpStatus.NOT_FOUND, String.class);
        postForBody(url + "/decision", AtlasExperimentDecisionRequest.builder().decision("keep").build(), other.headers(),
            HttpStatus.NOT_FOUND, String.class);
        putForBody(url + "/observations/" + ownerToday.today(), AtlasExperimentObservationRequest.builder().followed(true).build(),
            other.headers(), HttpStatus.NOT_FOUND, String.class);
        assertThat(getForBody("/api/atlas/experiments", other.headers(), HttpStatus.OK, AtlasExperimentList.class).getExperiments()).isEmpty();
    }

    @Test
    void testStart_shouldReturn404ForAForeignSourceDiscovery_and400ForBadInput() {
        HttpHeaders auth = ownerAuthHeaders();
        PatternEntity foreign = stepsToHr(registerUser("experiment-c").id(), PatternEntity.STATUS_MONITORING, 42, 14);
        AtlasExperimentDraftRequest request = draftRequest(SAFE, "resting-hr", 14);
        request.setSourceDiscoveryId(foreign.getId());
        assertThat(exchangeForResponse(HttpMethod.POST, "/api/atlas/experiments/drafts", request, auth).getStatusCode())
            .isEqualTo(HttpStatus.NOT_FOUND);

        assertThat(exchangeForResponse(HttpMethod.POST, "/api/atlas/experiments/drafts", draftRequest(SAFE, "no-such-metric", 14), auth)
            .getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(exchangeForResponse(HttpMethod.POST, "/api/atlas/experiments/drafts", draftRequest(SAFE, "resting-hr", 1), auth)
            .getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
    }
}
