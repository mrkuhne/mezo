package io.mrkuhne.mezo.feature.companion.memory.service;

import io.mrkuhne.mezo.feature.companion.memory.config.MemoryPlatformProperties;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/** Physically removes expired retrieval traces; source-domain memories remain untouched. */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {
            FeaturesConfiguration.COMPANION_SWITCH,
            FeaturesConfiguration.MEMORY_RETRIEVAL_RETENTION_JOB_SWITCH
        },
        havingValue = "true")
public class MemoryRetrievalRetentionJob {

    private final MemoryRetrievalAuditWriter auditWriter;
    private final MemoryPlatformProperties properties;

    @Scheduled(cron = "${mezo.companion.memory-platform.audit.retention-cron}")
    public void run() {
        Instant cutoff = Instant.now().minus(properties.audit().retentionDays(), ChronoUnit.DAYS);
        // Retention is a cutoff over all audit rows, independent of login and account state.
        int deleted = auditWriter.expireAudits(cutoff);
        log.info("Memory retrieval retention removed {} expired runs", deleted);
    }
}
