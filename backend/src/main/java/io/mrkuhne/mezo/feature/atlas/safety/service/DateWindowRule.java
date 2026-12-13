package io.mrkuhne.mezo.feature.atlas.safety.service;

import io.mrkuhne.mezo.feature.atlas.safety.config.SafetyProperties;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/** A record dated in the future never happened; one past the look-back window cannot be written. Both are refused. */
@Component
@RequiredArgsConstructor
class DateWindowRule implements SafetyRule {

    static final String FUTURE = "ATLAS_SAFETY_DATE_FUTURE";
    static final String TOO_OLD = "ATLAS_SAFETY_DATE_TOO_OLD";

    private final OwnerToday today;
    private final SafetyProperties properties;

    @Override
    public List<SafetyFinding> evaluate(UUID owner, String type, Map<String, Object> payload) {
        LocalDate date = properties.recordTypes().contains(type) ? Fields.date(payload, "date") : null;
        if (date == null) {
            return List.of();
        }
        if (date.isAfter(today.today())) {
            return List.of(SafetyFinding.blocked(FUTURE, "date"));
        }
        if (date.isBefore(today.today().minusDays(properties.dates().lookBackDays()))) {
            return List.of(SafetyFinding.blocked(TOO_OLD, "date", Integer.toString(properties.dates().lookBackDays())));
        }
        return List.of();
    }
}
