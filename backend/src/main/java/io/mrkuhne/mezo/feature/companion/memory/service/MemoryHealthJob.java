package io.mrkuhne.mezo.feature.companion.memory.service;

import io.mrkuhne.mezo.feature.companion.memory.config.MemoryHealthProperties;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Instant;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Atlas 5.1 (mezo-r36n9.485.16): the hourly tick of {@link MemoryHealthService}. It learns nothing and writes nothing
 * about the owner, so a learning pause does not stop it ({@code LearningPauseRegistryTest}: neutral). One replica, and
 * the service runs one check at a time. A failed tick is logged; the watcher outside notices a check that is too old.
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, MemoryHealthProperties.ENABLED}, havingValue = "true")
public class MemoryHealthJob {

    private final MemoryHealthService health;

    @Scheduled(cron = "${mezo.companion.memory-health.cron}")
    public void run() {
        try {
            health.check(Instant.now());
        } catch (RuntimeException e) {
            log.warn("Memory health check failed — the next tick tries again", e);
        }
    }

    /** After a restart the gauges show the last stored verdict until the next tick. */
    @EventListener(ApplicationReadyEvent.class)
    public void loadGauges() {
        try {
            health.latest().ifPresent(health::publish);
        } catch (RuntimeException e) {
            log.warn("Memory health gauges could not be loaded from the stored check", e);
        }
    }
}
