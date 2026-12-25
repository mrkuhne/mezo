package io.mrkuhne.mezo.feature.companion.memory.config;

import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.web.SecurityFilterChain;

/**
 * Atlas 5.1 (mezo-r36n9.485.16): the memory health status is read by a watcher that has no user token. This chain
 * matches ONLY that path and lets it through; {@code MemoryHealthController} checks the shared secret and answers 404
 * to everything else. Every other path stays on the main JWT chain. Same shape as
 * {@code AppleNotificationSecurityConfig}.
 */
@Configuration
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class MemoryHealthSecurityConfig {

    public static final String STATUS_PATH = "/api/companion/memory/health/status";

    @Bean
    @Order(Ordered.HIGHEST_PRECEDENCE + 12)
    SecurityFilterChain memoryHealthStatusChain(HttpSecurity http) throws Exception {
        http
            .securityMatcher(STATUS_PATH)
            .csrf(csrf -> csrf.disable())
            .cors(cors -> cors.disable())
            .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
            .requestCache(c -> c.disable())
            .authorizeHttpRequests(auth -> auth.anyRequest().permitAll());
        return http.build();
    }
}
