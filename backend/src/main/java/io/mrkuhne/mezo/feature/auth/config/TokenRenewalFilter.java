package io.mrkuhne.mezo.feature.auth.config;

import io.mrkuhne.mezo.feature.auth.service.AuthService;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.time.Duration;
import java.time.Instant;
import lombok.RequiredArgsConstructor;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

/**
 * mezo-r36n9.381 — a login in use never runs out. Runs after the security chain (a plain servlet filter, ordered
 * after Spring Security's), so the request is already authenticated: when its token is older than
 * {@link #RENEW_AFTER}, a fresh 30-day token rides back in {@value #HEADER} and the app swaps it in. The owner's
 * phone token (issued 2026-11-11) ran out on 2026-12-11 and every call failed silently.
 */
@Component
@RequiredArgsConstructor
public class TokenRenewalFilter extends OncePerRequestFilter {

    public static final String HEADER = "X-Mezo-Token";
    static final Duration RENEW_AFTER = Duration.ofDays(1);

    private final AuthService authService;

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
            throws ServletException, IOException {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth instanceof JwtAuthenticationToken jwtAuth) {
            Jwt jwt = jwtAuth.getToken();
            Instant issued = jwt.getIssuedAt();
            if (issued == null || issued.isBefore(Instant.now().minus(RENEW_AFTER))) {
                response.setHeader(HEADER, authService.issueToken(jwt.getSubject(), jwt.getClaimAsString("email")));
            }
        }
        chain.doFilter(request, response);
    }
}
