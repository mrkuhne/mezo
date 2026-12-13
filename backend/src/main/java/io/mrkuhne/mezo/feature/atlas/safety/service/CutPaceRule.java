package io.mrkuhne.mezo.feature.atlas.safety.service;

import io.mrkuhne.mezo.feature.atlas.safety.config.SafetyProperties;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/** A cut faster than the existing limit (percent of body weight per week) is refused: it would cost muscle. */
@Component
@RequiredArgsConstructor
class CutPaceRule implements SafetyRule {

    static final String CODE = "ATLAS_SAFETY_CUT_PACE";

    private final SafetyProperties properties;

    @Override
    public List<SafetyFinding> evaluate(UUID owner, String type, Map<String, Object> payload) {
        Double start = Fields.num(payload, "startKg");
        Double target = Fields.num(payload, "targetWeightKg");
        Double weeks = Fields.num(payload, "weeks");
        if (!"cut".equals(payload.get("goalKind")) || start == null || target == null || weeks == null || weeks <= 0
            || start <= 0) {
            return List.of();
        }
        double pct = (start - target) / start * 100 / weeks;
        return pct > properties.cut().maxPctPerWeek()
            ? List.of(SafetyFinding.blocked(CODE, "targetWeightKg", Fields.fmt(Math.round(pct * 10) / 10.0),
                Fields.fmt(properties.cut().maxPctPerWeek())))
            : List.of();
    }
}
