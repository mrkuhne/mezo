package io.mrkuhne.mezo.feature.atlas.discovery;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasDiscovery;
import io.mrkuhne.mezo.api.dto.AtlasDiscoveryDetail;
import io.mrkuhne.mezo.api.dto.AtlasDiscoveryFeedbackRequest;
import io.mrkuhne.mezo.api.dto.AtlasDiscoveryList;
import io.mrkuhne.mezo.api.dto.AtlasExperimentDraft;
import io.mrkuhne.mezo.feature.atlas.core.entity.AtlasEventEntity;
import io.mrkuhne.mezo.feature.atlas.core.repository.AtlasEventRepository;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEventEntity;
import io.mrkuhne.mezo.feature.companion.entity.TestPlanEnvelope;
import io.mrkuhne.mezo.feature.companion.repository.PatternEventRepository;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Reason;
import io.mrkuhne.mezo.support.populator.PausePopulator;
import io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator;
import java.time.Instant;
import java.time.ZoneId;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;

/** HTTP round-trips through the generated AtlasDiscoveryApi, over synthetic day series. */
class AtlasDiscoveryApiIT extends AtlasW4Support {

    private static final List<String> CAUSAL = List.of("okozza", "okozó", "emiatt", "causes", "caused by", "because of", "leads to");

    @Autowired private AtlasEventRepository eventRepository;
    @Autowired private AtlasDataUseService dataUse;
    @Autowired private PatternEventRepository patternEvents;
    @Autowired private PausePopulator pauses;
    @Autowired private RecoveryPeriodPopulator recoveryPeriods;
    @Autowired private io.mrkuhne.mezo.support.populator.SleepLogPopulator sleepLogs;

    private AtlasDiscoveryList list(HttpHeaders auth, String query) {
        return getForBody("/api/atlas/discoveries" + query, auth, HttpStatus.OK, AtlasDiscoveryList.class);
    }

    @Test
    void testList_shouldShowAStrongAssociationWithItsNumbers_inAssociativeWords() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID owner = ownerId();
        seedStrongPair(owner, 30);
        PatternEntity row = stepsToHr(owner, PatternEntity.STATUS_MONITORING, 42, 14);

        AtlasDiscoveryList result = list(auth, "");

        assertThat(result.getDiscoveries()).hasSize(1);
        AtlasDiscovery d = result.getDiscoveries().getFirst();
        assertThat(d.getId()).isEqualTo(row.getId());
        assertThat(d.getStatus()).isEqualTo("watching");
        assertThat(d.getDirection()).isEqualTo("negative");
        assertThat(d.getEffect().getMeasure()).isEqualTo("pearson_r");
        assertThat(d.getEffect().getValue().doubleValue()).isBetween(-1.0, -0.9);
        assertThat(d.getEffect().getMagnitude()).isEqualTo("large");
        assertThat(d.getEffect().getIntervalLow()).isNotNull();
        assertThat(d.getEffect().getIntervalHigh().doubleValue()).isLessThan(0.0);
        assertThat(d.getSampleSize()).isEqualTo(30);
        assertThat(d.getSignificance().getSurvivesCorrection()).isTrue();
        assertThat(d.getSignificance().getTestedTogether()).isEqualTo(1);
        assertThat(d.getVariables()).extracting(v -> v.getMetric()).containsExactly("steps", "resting-hr");
        assertThat(d.getStatement()).containsIgnoringCase("együtt jár").doesNotContain(CAUSAL.toArray(String[]::new));
        assertThat(d.getAlternativeExplanations()).isNotEmpty();
        assertThat(d.getEvidenceRefs()).isNotEmpty();
        assertThat(d.getUncertainty().getLevel()).isIn("low", "moderate");
    }

    @Test
    void testList_shouldKeepAChanceLevelPairButLabelItExploratory() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID owner = ownerId();
        seedChancePair(owner);
        stepsToHr(owner, PatternEntity.STATUS_PROPOSED, 14, 10);

        AtlasDiscovery d = list(auth, "").getDiscoveries().getFirst();

        assertThat(d.getSignificance().getSurvivesCorrection()).isFalse();
        assertThat(d.getSignificance().getpValue().doubleValue()).isGreaterThan(0.1);
        assertThat(d.getUncertainty().getLevel()).isIn("high", "insufficient");
        assertThat(d.getUncertainty().getNote()).containsIgnoringCase("véletlen");
        assertThat(d.getStatus()).isEqualTo("new");
    }

    @Test
    void testList_shouldHideTrivialRejectedAndDuplicatePairs() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID owner = ownerId();
        seedStrongPair(owner, 30);
        patterns.reflection(owner, new TestPlanEnvelope("steps", "active-kcal", 0, "positive", 14, 3, 42), PatternEntity.STATUS_MONITORING);
        patterns.reflection(owner, new TestPlanEnvelope("steps", "resting-hr", 0, "positive", 14, 3, 42), PatternEntity.STATUS_REJECTED);
        assertThat(list(auth, "").getDiscoveries()).isEmpty();

        // the same pair written in both orders is one discovery, the stronger row
        stepsToHr(owner, PatternEntity.STATUS_MONITORING, 42, 14);
        patterns.reflection(owner, new TestPlanEnvelope("resting-hr", "steps", 0, "negative", 14, 3, 42), PatternEntity.STATUS_MONITORING);
        assertThat(list(auth, "").getDiscoveries()).hasSize(1);
    }

    @Test
    void testList_shouldFilterByStatusAndHonourTheLimit() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID owner = ownerId();
        seedStrongPair(owner, 30);
        stepsToHr(owner, PatternEntity.STATUS_MONITORING, 42, 14);

        assertThat(list(auth, "?status=watching").getDiscoveries()).hasSize(1);
        assertThat(list(auth, "?status=new").getDiscoveries()).isEmpty();
        getForBody("/api/atlas/discoveries?limit=0", auth, HttpStatus.BAD_REQUEST, String.class);
        getForBody("/api/atlas/discoveries?status=other", auth, HttpStatus.BAD_REQUEST, String.class);
    }

    @Test
    void testList_shouldLeavePausedDaysOut() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID owner = ownerId();
        seedStrongPair(owner, 30);
        stepsToHr(owner, PatternEntity.STATUS_MONITORING, 42, 14);
        int before = list(auth, "").getDiscoveries().getFirst().getSampleSize();

        Instant start = yesterday().minusDays(9).atStartOfDay(ZoneId.of("Europe/Budapest")).toInstant();
        Instant end = yesterday().minusDays(4).atStartOfDay(ZoneId.of("Europe/Budapest")).toInstant();
        pauses.closed(owner, start, end);

        assertThat(list(auth, "").getDiscoveries().getFirst().getSampleSize()).isEqualTo(before - 5);
    }

    @Test
    void testList_shouldHideADiscoveryWhoseDataTheOwnerSwitchedOff() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID owner = ownerId();
        seedStrongPair(owner, 30);
        stepsToHr(owner, PatternEntity.STATUS_MONITORING, 42, 14);
        dataUse.set(owner, Map.of("body", false));

        assertThat(list(auth, "").getDiscoveries()).isEmpty();
    }

    @Test
    void testList_shouldRecordDiscoveryNewOnlyOnce() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID owner = ownerId();
        seedStrongPair(owner, 30);
        PatternEntity row = stepsToHr(owner, PatternEntity.STATUS_MONITORING, 42, 14);

        list(auth, "");
        list(auth, "");

        List<AtlasEventEntity> mine = eventRepository
            .findByCreatedByAndOccurredAtGreaterThanAndDeletedFalseOrderByOccurredAtAscIdAsc(owner, Instant.EPOCH, org.springframework.data.domain.PageRequest.of(0, 100)).stream()
            .filter(e -> "discovery_new".equals(e.getType())).toList();
        assertThat(mine).hasSize(1);
        assertThat(mine.getFirst().getObjectId()).isEqualTo(row.getId());
    }

    @Test
    void testDetail_shouldReturnInsightEvidenceAndTimeSeriesBlocks() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID owner = ownerId();
        seedStrongPair(owner, 30);
        PatternEntity row = stepsToHr(owner, PatternEntity.STATUS_MONITORING, 42, 14);

        AtlasDiscoveryDetail detail = getForBody("/api/atlas/discoveries/" + row.getId(), auth, HttpStatus.OK, AtlasDiscoveryDetail.class);

        assertThat(detail.getDiscovery().getId()).isEqualTo(row.getId());
        assertThat(detail.getView().getBlocks()).extracting(b -> b.getType())
            .containsExactly("insight", "evidence", "time_series");
        assertThat(detail.getView().getBlocks()).allSatisfy(b -> assertThat(b.getFallbackText()).isNotBlank());
        assertThat(detail.getView().getEvidence()).isNotEmpty();
    }

    @Test
    void testFeedback_shouldReachThePatternStore_andHideAWrongOrObviousDiscovery() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID owner = ownerId();
        seedStrongPair(owner, 30);
        PatternEntity row = stepsToHr(owner, PatternEntity.STATUS_PROPOSED, 42, 14);

        AtlasDiscovery useful = postForBody("/api/atlas/discoveries/" + row.getId() + "/feedback",
            AtlasDiscoveryFeedbackRequest.builder().verdict("useful").note("tetszik").build(), auth, HttpStatus.OK, AtlasDiscovery.class);
        assertThat(useful.getFeedback().getState()).isEqualTo("useful");
        assertThat(useful.getStatus()).isEqualTo("watching");
        List<PatternEventEntity> events = patternEvents.findByCreatedByAndPatternIdAndDeletedFalseOrderByOccurredAtAsc(owner, row.getId());
        assertThat(events).anySatisfy(e -> {
            assertThat(e.getKind()).isEqualTo(PatternEventEntity.KIND_USER_REPLY);
            assertThat(e.getPayload().channel()).isEqualTo("atlas_discovery");
            assertThat(e.getPayload().choice()).isEqualTo("useful");
        });

        postForBody("/api/atlas/discoveries/" + row.getId() + "/feedback",
            AtlasDiscoveryFeedbackRequest.builder().verdict("obvious").build(), auth, HttpStatus.OK, AtlasDiscovery.class);
        assertThat(list(auth, "").getDiscoveries()).isEmpty();
        getForBody("/api/atlas/discoveries/" + row.getId(), auth, HttpStatus.NOT_FOUND, String.class);
    }

    @Test
    void testFeedback_wrong_shouldReachTheEngineAsANegativeReply_andNotNow_shouldOnlySnooze() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID owner = ownerId();
        seedStrongPair(owner, 30);
        PatternEntity first = stepsToHr(owner, PatternEntity.STATUS_MONITORING, 42, 14);

        postForBody("/api/atlas/discoveries/" + first.getId() + "/feedback",
            AtlasDiscoveryFeedbackRequest.builder().verdict("not_now").build(), auth, HttpStatus.OK, AtlasDiscovery.class);
        assertThat(list(auth, "").getDiscoveries()).isEmpty();
        assertThat(patternRepositoryRow(first.getId()).getStatus()).isEqualTo(PatternEntity.STATUS_MONITORING);

        postForBody("/api/atlas/discoveries/" + first.getId() + "/feedback",
            AtlasDiscoveryFeedbackRequest.builder().verdict("wrong").build(), auth, HttpStatus.OK, AtlasDiscovery.class);
        // through the engine's own path: a first "reject" is a negative reply (the second one refutes), not a status jump
        assertThat(patternEvents.findByCreatedByAndPatternIdAndDeletedFalseOrderByOccurredAtAsc(owner, first.getId()))
            .anySatisfy(e -> assertThat(e.getPayload().choice()).isEqualTo("reject"));
        assertThat(list(auth, "").getDiscoveries()).isEmpty();

        postForBody("/api/atlas/discoveries/" + first.getId() + "/feedback",
            AtlasDiscoveryFeedbackRequest.builder().verdict("bogus").build(), auth, HttpStatus.BAD_REQUEST, String.class);
    }

    @Test
    void testExperimentDraft_shouldBuildASafeTemplateTiedToTheDiscovery() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID owner = ownerId();
        seedStrongPair(owner, 30);
        PatternEntity row = stepsToHr(owner, PatternEntity.STATUS_MONITORING, 42, 14);

        AtlasExperimentDraft draft = postForBody("/api/atlas/discoveries/" + row.getId() + "/experiment-draft", null, auth,
            HttpStatus.OK, AtlasExperimentDraft.class);

        assertThat(draft.getSourceDiscoveryId()).isEqualTo(row.getId());
        assertThat(draft.getSafety().getAllowed()).isTrue();
        assertThat(draft.getMetrics()).extracting(m -> m.getMetric()).containsExactly("resting-hr");
        assertThat(draft.getExpectedDirection()).isEqualTo("down");
    }

    @Test
    void testConfounders_shouldSkipTheRecoveryMarker_whenTheRecoveryDomainIsSwitchedOff() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID owner = ownerId();
        // steps against sleep: neither side is recovery data, so the pair itself stays visible with "recovery" switched off
        for (int i = 0; i < 30; i++) {
            java.time.LocalDate day = yesterday().minusDays(29L - i);
            dailyMetrics.createDay(owner, day, 5000 + i * 300 + ((i * 7) % 5) * 50, 60);
            sleepLogs.createSleepLog(owner, day, java.math.BigDecimal.valueOf(8.0 - i * 0.04 + ((i * 3) % 4) * 0.05), 3);
        }
        recoveryPeriods.ended(owner, Reason.ILLNESS, yesterday().minusDays(14), yesterday().minusDays(8));
        patterns.reflection(owner, new TestPlanEnvelope("steps", "sleep-duration-h", 0, "negative", 14, 3, 42),
            PatternEntity.STATUS_MONITORING);

        assertThat(list(auth, "").getDiscoveries().getFirst().getConfounders())
            .extracting(c -> c.getMetric()).contains("recovery_days");

        dataUse.set(owner, Map.of("recovery", false));

        assertThat(list(auth, "").getDiscoveries().getFirst().getConfounders())
            .extracting(c -> c.getMetric()).doesNotContain("recovery_days");
    }

    @Test
    void testEndpoints_shouldReturn401WithoutAToken_and404ForAnotherOwnersDiscovery() {
        assertThat(exchangeForResponse(HttpMethod.GET, "/api/atlas/discoveries", null, new HttpHeaders()).getStatusCode())
            .isEqualTo(HttpStatus.UNAUTHORIZED);

        UUID owner = ownerId();
        seedStrongPair(owner, 30);
        PatternEntity row = stepsToHr(owner, PatternEntity.STATUS_MONITORING, 42, 14);
        RegisteredUser other = registerUser("discovery-b");

        getForBody("/api/atlas/discoveries/" + row.getId(), other.headers(), HttpStatus.NOT_FOUND, String.class);
        postForBody("/api/atlas/discoveries/" + row.getId() + "/feedback",
            AtlasDiscoveryFeedbackRequest.builder().verdict("useful").build(), other.headers(), HttpStatus.NOT_FOUND, String.class);
        postForBody("/api/atlas/discoveries/" + row.getId() + "/experiment-draft", null, other.headers(), HttpStatus.NOT_FOUND, String.class);
        assertThat(list(other.headers(), "").getDiscoveries()).isEmpty();
    }

    private PatternEntity patternRepositoryRow(UUID id) {
        return patternRepository.findById(id).orElseThrow();
    }

    @Autowired private io.mrkuhne.mezo.feature.companion.repository.PatternRepository patternRepository;
}
