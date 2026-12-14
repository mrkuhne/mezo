package io.mrkuhne.mezo.feature.credit.config;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.web.SecurityFilterChain;

/**
 * mezo-r36n9.458 Task 10: App Store Server Notifications arrive without a user token. This chain matches ONLY that
 * path and lets it through; the signed payload is the proof — {@code ApplePurchaseService} verifies the JWS chain up to
 * Apple's root and changes nothing for anything that does not verify (400). Every other path stays on the main JWT
 * chain.
 */
@Configuration
public class AppleNotificationSecurityConfig {

    public static final String NOTIFICATION_PATH = "/api/credit/apple/notifications";

    @Bean
    @Order(Ordered.HIGHEST_PRECEDENCE + 11)
    SecurityFilterChain appleNotificationChain(HttpSecurity http) throws Exception {
        http
            .securityMatcher(NOTIFICATION_PATH)
            .csrf(csrf -> csrf.disable())
            .cors(cors -> cors.disable())
            .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
            .requestCache(c -> c.disable())
            .authorizeHttpRequests(auth -> auth.anyRequest().permitAll());
        return http.build();
    }
}
