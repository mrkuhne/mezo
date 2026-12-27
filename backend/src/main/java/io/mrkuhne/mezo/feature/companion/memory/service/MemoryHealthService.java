package io.mrkuhne.mezo.feature.companion.memory.service;

import io.micrometer.core.instrument.Gauge;
import io.micrometer.core.instrument.MeterRegistry;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.memory.config.MemoryHealthProperties;
import io.mrkuhne.mezo.feature.companion.memory.config.MemoryPlatformProperties;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthFacts;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthFinding;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthReport;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthSignal;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthStatus;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryHealthCheckStore;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryHealthSignalQuery;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Instant;
import java.util.EnumMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicLong;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * Atlas 5.1 (mezo-r36n9.485.16, switch {@code memory-health}): one health check of the memory. It reads what the
 * tables already record ({@link MemoryHealthSignalQuery}), sends the canary ({@link EmbeddingCanary}), lets
 * {@link MemoryHealthRules} judge, and stores the verdict — keys and numbers, never text. The watcher outside the
 * cluster, the morning report and the gauges below all read that one stored row.
 *
 * <p>The bean exists only with the switch on: off means no check, no row and no meter. It changes nothing in what
 * Atlas answers and writes nothing into the memory it watches.
 */
@Slf4j
@Service
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, MemoryHealthProperties.ENABLED}, havingValue = "true")
public class MemoryHealthService {

    public static final String STATUS_GAUGE = "mezo.memory.health.status";
    public static final String SIGNAL_GAUGE = "mezo.memory.health.signal";
    public static final String LAST_CHECK_GAUGE = "mezo.memory.health.last.check.seconds";

    private final MemoryHealthSignalQuery query;
    private final MemoryHealthCheckStore store;
    private final EmbeddingCanary canary;
    private final RecallFallbackCounter fallbacks;
    private final MemoryHealthProperties properties;
    private final MemoryPlatformProperties platform;
    private final AtlasMemoryProperties atlas;

    private final AtomicBoolean running = new AtomicBoolean();
    private final AtomicLong status = new AtomicLong();
    private final AtomicLong lastCheckSeconds = new AtomicLong();
    private final Map<MemoryHealthSignal, AtomicLong> fired = new EnumMap<>(MemoryHealthSignal.class);

    public MemoryHealthService(MemoryHealthSignalQuery query, MemoryHealthCheckStore store, EmbeddingCanary canary,
            RecallFallbackCounter fallbacks, MemoryHealthProperties properties, MemoryPlatformProperties platform,
            AtlasMemoryProperties atlas, MeterRegistry registry) {
        this.query = query;
        this.store = store;
        this.canary = canary;
        this.fallbacks = fallbacks;
        this.properties = properties;
        this.platform = platform;
        this.atlas = atlas;
        Gauge.builder(STATUS_GAUGE, status, AtomicLong::get)
                .description("Verdict of the last memory health check: 0 green, 1 yellow, 2 red")
                .register(registry);
        Gauge.builder(LAST_CHECK_GAUGE, lastCheckSeconds, AtomicLong::get)
                .description("Unix time of the last memory health check, 0 before the first one")
                .register(registry);
        for (MemoryHealthSignal signal : MemoryHealthSignal.values()) {
            AtomicLong value = new AtomicLong();
            fired.put(signal, value);
            Gauge.builder(SIGNAL_GAUGE, value, AtomicLong::get)
                    .description("1 when this signal fired in the last memory health check, else 0")
                    .tag("signal", signal.key())
                    .register(registry);
        }
    }

    /**
     * Runs one check and stores it. One at a time: a second caller gets empty. Old rows go with the same call.
     */
    public Optional<MemoryHealthReport> check(Instant now) {
        if (!running.compareAndSet(false, true)) {
            return Optional.empty();
        }
        try {
            boolean previousCanaryOk = store.latest().map(MemoryHealthReport::canaryOk).orElse(true);
            EmbeddingCanary.Result probe = canary.probe();
            MemoryHealthSignalQuery.Numbers n = query.read(now, platform.servingEmbeddingVersion());
            // Drained after the read: a failing query must not swallow the hour's count.
            int fellBack = fallbacks.drain();
            MemoryHealthFacts facts = new MemoryHealthFacts(
                    probe.ok(), previousCanaryOk, n.embedFailures(), n.embedRecovered(), n.embedLastFailureAt(),
                    n.vectorsMissing(),
                    n.writesLost(), n.jobsDead(), atlas.backgroundSynthesis(), n.synthesisLastDone(),
                    platform.servingEmbeddingVersion(), properties.measuredEmbeddingVersion(),
                    n.recalls(), n.recallsPartial(), n.storedFallbacks() + fellBack,
                    n.coldEmbedSamples(), n.coldEmbedP50Ms(), n.attributed(), n.attributionFailed(), n.shown(), n.used(),
                    atlas.sensitivityGate(), n.unlabelled(), n.longestMessages(), n.longestChars(), n.lastQuestionAt());
            List<MemoryHealthFinding> findings = MemoryHealthRules.evaluate(facts, now);
            MemoryHealthReport report = new MemoryHealthReport(
                    now, MemoryHealthRules.status(findings), probe.ok(), probe.millis(), fellBack, findings);
            store.save(report);
            store.purgeBefore(now.minus(properties.retention()));
            publish(report);
            log.info("Memory health check: {} (red {}, yellow {})", report.status().key(),
                    report.fired(MemoryHealthStatus.RED),
                    report.fired(MemoryHealthStatus.YELLOW));
            return Optional.of(report);
        } finally {
            running.set(false);
        }
    }

    /** The newest stored check. */
    public Optional<MemoryHealthReport> latest() {
        return store.latest();
    }

    /** Loads a stored check into the gauges (also after a restart, before the first new check). */
    public void publish(MemoryHealthReport report) {
        status.set(report.status().ordinal());
        lastCheckSeconds.set(report.checkedAt().getEpochSecond());
        fired.values().forEach(value -> value.set(0));
        for (MemoryHealthFinding finding : report.findings()) {
            fired.get(finding.signal()).set(finding.fired() ? 1 : 0);
        }
    }
}
