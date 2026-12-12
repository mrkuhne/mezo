package io.mrkuhne.mezo.feature.atlas.safety.service;

import io.mrkuhne.mezo.feature.atlas.safety.config.SafetyProperties;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.train.service.RecoveryReturnService;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/** More training load (a new sport event) while a recovery period is open is refused: rest comes first. */
@Component
@RequiredArgsConstructor
class RecoveryLoadRule implements SafetyRule {

    static final String CODE = "ATLAS_SAFETY_LOAD_DURING_RECOVERY";

    private final RecoveryReturnService recovery;
    private final OwnerToday today;
    private final SafetyProperties properties;

    @Override
    public List<SafetyFinding> evaluate(UUID owner, String type, Map<String, Object> payload) {
        if (!properties.recovery().loadTypes().contains(type)) {
            return List.of();
        }
        LocalDate date = payload.get("date") == null ? today.today() : Fields.date(payload, "date");
        if (date == null || date.isBefore(today.today())) {
            return List.of();
        }
        var period = recovery.state(owner).getPeriod();
        if (period == null || period.getEndedOn() != null) {
            return List.of();
        }
        return List.of(properties.recordTypes().contains(type)
            ? SafetyFinding.confirm(CODE, "date") : SafetyFinding.blocked(CODE, "date"));
    }
}
