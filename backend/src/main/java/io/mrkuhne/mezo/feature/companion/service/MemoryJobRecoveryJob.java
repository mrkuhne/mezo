package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Instant;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Atlas 2.4 (mezo-r36n9.485.8): the scheduled tick of {@link MemoryJobRecovery} — a fixed delay (one minute in
 * production), one replica, so no lock. Gated by its own cron switch; with {@code durable-jobs} off a tick is a no-op.
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.MEMORY_JOB_RECOVERY_JOB_SWITCH},
        havingValue = "true")
public class MemoryJobRecoveryJob {

    private final MemoryJobRecovery recovery;
    private final MemoryLabeller labeller;

    @Scheduled(fixedDelayString = "${mezo.companion.memory-jobs.recovery-delay-ms}",
            initialDelayString = "${mezo.companion.memory-jobs.recovery-delay-ms}")
    public void run() {
        try {
            recovery.sweep(Instant.now());
        } catch (RuntimeException e) {
            log.warn("Memory job recovery sweep failed — the next tick tries again", e);
        }
        try {
            labeller.sweep(Instant.now()); // Atlas 4.2: the memories still without a sensitivity label
        } catch (RuntimeException e) {
            log.warn("Memory label sweep failed — the next tick tries again", e);
        }
    }
}
