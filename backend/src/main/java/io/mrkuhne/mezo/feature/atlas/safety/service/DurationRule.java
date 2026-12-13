package io.mrkuhne.mezo.feature.atlas.safety.service;

import io.mrkuhne.mezo.feature.atlas.safety.config.SafetyProperties;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/** A sport or workout beyond the cap: a record to confirm, a plan refused. */
@Component
@RequiredArgsConstructor
class DurationRule implements SafetyRule {

    static final String CODE = "ATLAS_SAFETY_DURATION_CAP";

    private final SafetyProperties properties;

    @Override
    public List<SafetyFinding> evaluate(UUID owner, String type, Map<String, Object> payload) {
        if (!properties.duration().types().contains(type)) {
            return List.of();
        }
        Double minutes = Fields.num(payload, "durationMin");
        if (minutes == null || minutes <= properties.duration().maxMinutes()) {
            return List.of();
        }
        String cap = Integer.toString(properties.duration().maxMinutes());
        return List.of(properties.recordTypes().contains(type)
            ? SafetyFinding.confirm(CODE, "durationMin", Fields.fmt(minutes), cap)
            : SafetyFinding.blocked(CODE, "durationMin", Fields.fmt(minutes), cap));
    }
}
