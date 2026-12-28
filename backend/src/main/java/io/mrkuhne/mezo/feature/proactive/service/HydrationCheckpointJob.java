package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.auth.service.UserFanOut;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.concurrent.atomic.AtomicInteger;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Round 2 S2 (bd mezo-d58h.7.2, spec §12): the ~15:00 training-day hydration checkpoint. Emits nothing on a day without a
 * shortfall, and is never made up later: at 22:00 it would nag about a day that is already over. Its own switch since
 * mezo-r36n9.574, because the three daily messages came back on the phone and this card did not.
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.PROACTIVE_SWITCH,
                FeaturesConfiguration.HYDRATION_CHECKPOINT_JOB_SWITCH},
        havingValue = "true")
public class HydrationCheckpointJob {

    private final UserFanOut userFanOut;
    private final CompanionMessageGenerator companionMessageGenerator;

    @Scheduled(cron = "${mezo.proactive.hydration.checkpoint-cron}")
    public void run() {
        LocalDate today = LocalDate.now();
        AtomicInteger generated = new AtomicInteger();
        userFanOut.forEachActiveUser("Companion-feed hydration checkpoint", user -> {
            try {
                if (companionMessageGenerator.generateHydrationCheckpoint(user.getId(), today) != null) {
                    generated.incrementAndGet();
                }
            } catch (Exception e) {
                log.warn("Hydration-checkpoint generation failed for user {} on {}", user.getId(), today, e);
            }
        });
        log.info("Hydration checkpoint run for {}: {} message(s) present", today, generated.get());
    }
}
