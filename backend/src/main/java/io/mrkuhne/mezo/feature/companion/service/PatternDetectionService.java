package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEventEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEventPayloadEnvelope;
import io.mrkuhne.mezo.feature.companion.entity.PatternEvidenceEnvelope;
import io.mrkuhne.mezo.feature.companion.entity.TestPlanEnvelope;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternEventRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.appnotification.config.NotificationFeedProperties;
import io.mrkuhne.mezo.feature.appnotification.domain.AppNotificationKind;
import io.mrkuhne.mezo.feature.appnotification.service.AppNotificationEmitter;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.time.LocalDate;
import java.util.EnumMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;

/**
 * V3.1 detection: for every catalog pair, lag-align the two per-day series over the lookback
 * window, gate on total sample size and binary-group balance, run the pure Pearson math, and
 * UPSERT the statistical pattern row by {@code (user, kind, pair_key)}. Stats refresh while a row is {@code proposed} or
 * {@code monitoring}; a user-judged {@code confirmed}/{@code rejected} row is never auto-touched
 * (V3.3 hooks confirmed-recurrence into fact reinforcement). {@code confidence} stays null —
 * honest small-n (spec §6/§8); everything rendered here is deterministic code, no LLM anywhere.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class PatternDetectionService {

    private final MetricSeriesService metricSeriesService;
    private final PatternRepository patternRepository;
    private final KnowledgeFactRepository knowledgeFactRepository;
    private final PatternEventRepository patternEventRepository;
    /** S4 (mezo-eq85.4): the ONE way a pattern_event is written — see {@link PatternEventAppender}. */
    private final PatternEventAppender patternEventAppender;
    private final CompanionProperties properties;
    private final AppNotificationEmitter appNotificationEmitter;
    private final SensitivityGate gate;
    private final NotificationFeedProperties feedProperties;
    private final LearningPauseService learningPause;
    private final io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties atlas;
    private final OwnerToday ownerToday;
    private final io.mrkuhne.mezo.feature.companion.repository.FactReinforceQuery factReinforce;

    /**
     * Runs detection for one user over the finished-days window; returns pairs upserted.
     * Deliberately NOT @Transactional: each repository call runs its own transaction, so one
     * pair's DB failure (e.g. a rare uq race on the partial index) cannot mark a shared
     * transaction rollback-only and silently discard every other pair's upsert — the per-pair
     * catch below then isolates for real (review finding).
     */
    public int detect(UUID userId) {
        if (learningPause.isPausedDay(userId, LocalDate.now().minusDays(1)) || learningPause.isPausedDay(userId, LocalDate.now())) {
            // mezo-rrjxe ("Most ne tanulj"): a paused day yields no persisted conclusion
            return 0;
        }
        CompanionProperties.Patterns config = properties.patterns();
        LocalDate to = LocalDate.now().minusDays(1);
        LocalDate from = to.minusDays(config.lookbackDays() - 1L);
        int maxLag = config.pairs().stream()
                .mapToInt(CompanionProperties.PatternPair::lagDays).max().orElse(0);
        // Futás-szintű sorozat-cache (V3.4, spec §4): metrikánként EGY series()-hívás az uniós
        // [from, to+maxLag] ablakra — a 29 pár legtöbbje osztozik metrikán.
        Map<MetricKey, Map<LocalDate, Double>> cache = new EnumMap<>(MetricKey.class);
        int upserted = 0;
        for (CompanionProperties.PatternPair pair : config.pairs()) {
            try {
                if (detectPair(userId, pair, from, to, config.minN(), config.minGroupN(), cache, maxLag)) {
                    upserted++;
                }
            } catch (Exception e) {
                log.warn("Pattern detection failed for pair {} of user {}", pair.key(), userId, e);
            }
        }
        return upserted;
    }

    private boolean detectPair(UUID userId, CompanionProperties.PatternPair pair,
                               LocalDate from, LocalDate to, int minN, int minGroupN,
                               Map<MetricKey, Map<LocalDate, Double>> cache, int maxLag) {
        Map<LocalDate, Double> seriesA = PatternGate.window(
                cached(cache, userId, pair.metricA(), from, to, maxLag), from, to);
        Map<LocalDate, Double> seriesB = PatternGate.window(
                cached(cache, userId, pair.metricB(), from, to, maxLag),
                from.plusDays(pair.lagDays()), to.plusDays(pair.lagDays()));
        // A kapu KÖZÖS a monitorral (PatternMonitorService) — a diagnosztika ettől hiteles.
        PatternGate.Outcome outcome = PatternGate.evaluate(seriesA, seriesB, pair.lagDays(),
                minN, minGroupN, pair.metricA().valueKind());
        if (outcome.verdict() != PatternGate.Verdict.LIVE) {
            putToSleep(userId, pair.key()); // no new claim outside the gate, and the old one no longer stands
            return false;
        }
        upsert(userId, pair, outcome.result(), from, to);
        return true;
    }

    /**
     * mezo-r36n9.585: the days behind a pattern can disappear (deleted, corrected, left the window). An undecided
     * row then goes dormant instead of being offered with its old numbers; the owner's own verdicts never move.
     */
    private void putToSleep(UUID userId, String pairKey) {
        patternRepository.findByCreatedByAndKindAndPairKeyAndDeletedFalse(userId, PatternEntity.KIND_STATISTICAL, pairKey)
                .filter(p -> PatternEntity.STATUS_PROPOSED.equals(p.getStatus())
                        || PatternEntity.STATUS_MONITORING.equals(p.getStatus()))
                .ifPresent(p -> {
                    String previous = p.getStatus();
                    // the event first: without it nobody could tell what to wake the row up to
                    patternEventAppender.append(userId, p.getId(), PatternEventEntity.KIND_DORMANT,
                            PatternEventPayloadEnvelope.dormant(previous));
                    p.setStatus(PatternEntity.STATUS_DORMANT);
                    patternRepository.saveAndFlush(p);
                });
    }

    private String statusBeforeSleep(PatternEntity pattern) {
        return patternEventRepository.findFirstByCreatedByAndPatternIdAndKindAndDeletedFalseOrderByOccurredAtDesc(
                        pattern.getCreatedBy(), pattern.getId(), PatternEventEntity.KIND_DORMANT)
                .map(event -> event.getPayload().previousStatus())
                .orElse(PatternEntity.STATUS_PROPOSED);
    }

    private Map<LocalDate, Double> cached(Map<MetricKey, Map<LocalDate, Double>> cache, UUID userId,
                                          MetricKey metric, LocalDate from, LocalDate to, int maxLag) {
        return cache.computeIfAbsent(metric,
                m -> metricSeriesService.series(userId, m, from, to.plusDays(maxLag)));
    }

    private void upsert(UUID userId, CompanionProperties.PatternPair pair,
                        PearsonCorrelation.Result result, LocalDate from, LocalDate to) {
        PatternEntity pattern = patternRepository
                .findByCreatedByAndKindAndPairKeyAndDeletedFalse(
                        userId, PatternEntity.KIND_STATISTICAL, pair.key())
                .orElse(null);
        if (pattern != null && PatternEntity.STATUS_CONFIRMED.equals(pattern.getStatus())) {
            // V3.3: re-detecting a CONFIRMED pattern (same direction) reinforces its promoted
            // fact — the stats themselves stay frozen (the user judged THAT correlation).
            // Monitoring rows do NOT reinforce (decision: silent monitoring stays silent).
            reinforcePromotedFact(pattern, result);
            recordSnapshot(pattern, result);
            return;
        }
        if (pattern != null && PatternEntity.STATUS_REJECTED.equals(pattern.getStatus())) {
            return; // user-judged — frozen for the nightly job
        }
        boolean isNew = pattern == null;
        if (pattern == null) {
            pattern = new PatternEntity();
            pattern.setCreatedBy(userId);
            pattern.setKind(PatternEntity.KIND_STATISTICAL);
            pattern.setPairKey(pair.key());
            pattern.setStatus(PatternEntity.STATUS_PROPOSED);
        } else if (PatternEntity.STATUS_DORMANT.equals(pattern.getStatus())) {
            pattern.setStatus(statusBeforeSleep(pattern));
        }
        pattern.setCategory(pair.category());
        pattern.setCategoryLabel(pair.label());
        pattern.setTitle(PatternWording.title(pair, result.r()));
        pattern.setMechanism(PatternWording.mechanism(pair, result.r(), result.n(),
                properties.patterns().lookbackDays()));
        pattern.setEvidence(new PatternEvidenceEnvelope(evidence(result, from, to)));
        pattern.setR(BigDecimal.valueOf(result.r()).setScale(4, RoundingMode.HALF_UP));
        pattern.setN(result.n());
        pattern.setP(BigDecimal.valueOf(result.p()).setScale(6, RoundingMode.HALF_UP));
        pattern.setConfidence(null); // honest small-n — V3.2's critique fills it for hypotheses
        stampTestPlan(pattern, pair);
        tallyEvidence(pattern, result);
        pattern.setLastDetectedAt(Instant.now().truncatedTo(ChronoUnit.MICROS)); // timestamptz stores micros — truncate so the persisted row equals the in-memory one (mezo-mfmb)
        patternRepository.saveAndFlush(pattern);
        recordSnapshot(pattern, result);
        if (isNew && passesInboxGate(result)) {
            appNotificationEmitter.emit(userId, AppNotificationKind.PATTERN_INBOX,
                    "Új minta vár döntésre",
                    "„" + pattern.getTitle() + "” — erős jel rajzolódik ki. Döntsd el, figyeljük-e.",
                    AppNotificationKind.PATTERN_INBOX.deeplink() + pair.key(),
                    pattern.getId(), "pattern_inbox:" + pair.key());
        }
    }

    /**
     * S2 (mezo-eq85.2): the catalog pair IS a test plan — spelling it out on the row makes every
     * pattern kind describable the same way on the wire ("what would falsify this?"). Display
     * only: the nightly Pearson job keeps owning these rows, and
     * {@code HypothesisEvaluationService} skips {@code statistical} for exactly that reason.
     * Written once — an existing plan is left alone so a config re-lag never rewrites history.
     */
    private void stampTestPlan(PatternEntity pattern, CompanionProperties.PatternPair pair) {
        if (pattern.getTestPlan() != null) {
            return;
        }
        CompanionProperties.Patterns config = properties.patterns();
        pattern.setTestPlan(new TestPlanEnvelope(pair.metricA().wireKey(), pair.metricB().wireKey(),
                pair.lagDays(), pair.expectedDirection(), config.minN(), config.minGroupN(),
                config.lookbackDays()));
        pattern.setHypothesisKey("pair:" + pair.key());
        pattern.setOrigin(PatternEntity.ORIGIN_PAIR_CATALOG);
    }

    /**
     * mezo-a80d0: one hit-or-miss per LIVE night on a still-undecided row — the catalog pair's
     * own evidence tally, the same bookkeeping {@code HypothesisEvaluationService} keeps for the
     * reflection rows (which skips {@code statistical} because THIS job owns them). Without it
     * every catalog row sat at 0/0 forever and the detail hero could never say "nem igazolódik".
     * A hit is a reading strong enough for the decision inbox (the FE {@code STRONG_SIGNAL} twin,
     * so the list and the tally never disagree) pointing the plan's expected way. Only reached
     * past the LIVE gate: "we could not tell" is not a miss.
     */
    private void tallyEvidence(PatternEntity pattern, PearsonCorrelation.Result result) {
        boolean hit = passesInboxGate(result) && pattern.getTestPlan().directionMatches(result.r());
        if (hit) {
            pattern.setEvidenceHits(pattern.getEvidenceHits() + 1);
        } else {
            pattern.setEvidenceMisses(pattern.getEvidenceMisses() + 1);
        }
    }

    /** S1 (mezo-tk88.1): one history snapshot per LIVE evaluation — the detail chart's raw data.
     *  Feed (mezo-gzhp.1): a band crossing on a still-undecided row also emits a pattern_signal
     *  notification — the SAME |r| bands the FE strengthWord uses (0.3/0.6), config-pinned. */
    private void recordSnapshot(PatternEntity pattern, PearsonCorrelation.Result result) {
        var previous = patternEventRepository
                .findFirstByCreatedByAndPatternIdAndKindAndDeletedFalseOrderByOccurredAtDesc(
                        pattern.getCreatedBy(), pattern.getId(), PatternEventEntity.KIND_SNAPSHOT);
        patternEventAppender.append(pattern.getCreatedBy(), pattern.getId(),
                PatternEventEntity.KIND_SNAPSHOT,
                PatternEventPayloadEnvelope.snapshot(result.r(), result.n(), result.p()));

        boolean undecided = PatternEntity.STATUS_PROPOSED.equals(pattern.getStatus())
                || PatternEntity.STATUS_MONITORING.equals(pattern.getStatus());
        if (undecided && previous.isPresent() && previous.get().getPayload().r() != null) {
            int prevBand = band(previous.get().getPayload().r());
            int newBand = band(result.r());
            if (prevBand != newBand) {
                boolean strengthened = newBand > prevBand;
                appNotificationEmitter.emit(pattern.getCreatedBy(), AppNotificationKind.PATTERN_SIGNAL,
                        "Egy minta jele " + (strengthened ? "erősödött" : "gyengült"),
                        "„" + pattern.getTitle() + "” — átlépett egy erősség-sávot.",
                        AppNotificationKind.PATTERN_SIGNAL.deeplink() + pattern.getPairKey(),
                        pattern.getId(),
                        "pattern_signal:" + pattern.getPairKey() + ":" + LocalDate.now());
            }
        }
    }

    /** |r| → band index 0/1/2 — MUST mirror the FE strengthWord thresholds (findings.ts). */
    private int band(double r) {
        double abs = Math.abs(r);
        if (abs < feedProperties.bandPromising()) {
            return 0;
        }
        return abs < feedProperties.bandStrong() ? 1 : 2;
    }

    private boolean passesInboxGate(PearsonCorrelation.Result result) {
        return Math.abs(result.r()) >= feedProperties.inboxMinAbsR()
                && result.p() <= feedProperties.inboxMaxP();
    }

    /** Same-direction re-detection bumps the promoted fact's reinforcement (V3.3). */
    private void reinforcePromotedFact(PatternEntity pattern, PearsonCorrelation.Result result) {
        if (pattern.getPromotedFactId() == null || pattern.getR() == null) {
            return;
        }
        if (Math.signum(result.r()) != Math.signum(pattern.getR().doubleValue())) {
            return; // direction flipped — that is NOT the confirmed pattern recurring
        }
        Instant cooldownFloor = Instant.now().minus(
                properties.patterns().reinforceCooldownDays(), ChronoUnit.DAYS);
        if (atlas.backgroundSynthesis()) {
            // Atlas 3.2 residual (mezo-r36n9.485.31): one guarded UPDATE — the owner's edit, mute, forget or
            // replacement that lands at any moment is never overwritten, and a fact he closed is not strengthened
            factReinforce.reinforce(pattern.getCreatedBy(), pattern.getPromotedFactId(), ownerToday.today(),
                    cooldownFloor, Instant.now()).ifPresent(done -> announceReinforced(pattern, pattern.getPromotedFactId(),
                    done.count(), done.factText()));
            return;
        }
        knowledgeFactRepository.findById(pattern.getPromotedFactId()).ifPresent(fact -> {
            if (fact.getLastReinforcedAt() != null && fact.getLastReinforcedAt().isAfter(cooldownFloor)) {
                return; // the sliding window re-counts the SAME evidence — cool down (review finding)
            }
            fact.setReinforcementCount(fact.getReinforcementCount() + 1);
            fact.setLastReinforcedAt(Instant.now());
            knowledgeFactRepository.saveAndFlush(fact);
            announceReinforced(pattern, fact.getId(), fact.getReinforcementCount(), fact.getFactText());
        });
    }

    private void announceReinforced(PatternEntity pattern, UUID factId, int count, String factText) {
        patternEventAppender.append(pattern.getCreatedBy(), pattern.getId(),
                PatternEventEntity.KIND_REINFORCED, PatternEventPayloadEnvelope.reinforced(count));
        log.info("Confirmed pattern {} recurred — fact {} reinforced to {}", pattern.getPairKey(), factId, count);
        appNotificationEmitter.emit(pattern.getCreatedBy(), AppNotificationKind.FACT_REINFORCED,
                "Egy tudás megerősödött ×" + count,
                gate.notice("„" + factText + "” — újra előjött ugyanabban az irányban.",
                        SensitivityGate.OPEN_APP),
                AppNotificationKind.FACT_REINFORCED.deeplink(), factId,
                "fact_reinforced:" + factId + ":" + count);
    }

    private List<String> evidence(PearsonCorrelation.Result result, LocalDate from, LocalDate to) {
        return List.of(
                String.format(Locale.ROOT, "r=%.2f", result.r()),
                "n=" + result.n() + " nap",
                String.format(Locale.ROOT, "p=%.3f", result.p()),
                from + " – " + to);
    }
}
