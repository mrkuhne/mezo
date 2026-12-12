package io.mrkuhne.mezo.feature.atlas.safety.service;

import io.mrkuhne.mezo.feature.atlas.safety.service.SafetyFinding.Kind;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/**
 * The one central health guard (mezo-r36n9.420). It stands in front of every action card (a decorator around each
 * handler's {@code prepare}) and answers {@code /api/atlas/safety/check}. Health rules are code: a rule asks for explicit
 * confirmation when the entry only records something unusual, and refuses only what would be harmful to DO.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_SAFETY_GUARD_SWITCH, havingValue = "true")
public class HealthSafetyGuard {

    private final List<SafetyRule> rules;

    /** All findings for the entry; writes nothing. */
    public SafetyVerdict evaluate(UUID owner, String actionType, Map<String, Object> payload) {
        List<SafetyFinding> all = new ArrayList<>();
        for (SafetyRule rule : rules) {
            all.addAll(rule.evaluate(owner, actionType, payload == null ? Map.of() : payload));
        }
        return all.isEmpty() ? SafetyVerdict.CLEAR : new SafetyVerdict(List.copyOf(all));
    }

    /** As {@link #evaluate}, but a blocked entry is a {@code 422} carrying the first reason's message code. */
    public SafetyVerdict check(UUID owner, String actionType, Map<String, Object> payload) {
        SafetyVerdict verdict = evaluate(owner, actionType, payload);
        verdict.findings().stream().filter(f -> f.kind() == Kind.BLOCKED).findFirst().ifPresent(f -> {
            throw new SystemRuntimeErrorException(SystemMessage.error(f.code()).params(f.args()).build(),
                HttpStatus.UNPROCESSABLE_ENTITY);
        });
        return verdict;
    }
}
