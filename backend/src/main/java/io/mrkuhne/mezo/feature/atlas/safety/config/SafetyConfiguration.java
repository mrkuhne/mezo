package io.mrkuhne.mezo.feature.atlas.safety.config;

import io.mrkuhne.mezo.feature.atlas.safety.service.HealthSafetyGuard;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** Registers the guard decorator while the safety switch is on. */
@Configuration
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_SAFETY_GUARD_SWITCH, havingValue = "true")
public class SafetyConfiguration {

    /** Static: a post-processor must exist before the beans it wraps. The guard is looked up lazily at call time. */
    @Bean
    public static GuardedHandlerPostProcessor guardedHandlerPostProcessor(ObjectProvider<HealthSafetyGuard> guard) {
        return new GuardedHandlerPostProcessor(guard);
    }
}
