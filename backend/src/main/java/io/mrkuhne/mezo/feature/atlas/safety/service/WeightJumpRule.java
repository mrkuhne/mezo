package io.mrkuhne.mezo.feature.atlas.safety.service;

import io.mrkuhne.mezo.api.dto.WeightLogResponse;
import io.mrkuhne.mezo.feature.atlas.safety.config.SafetyProperties;
import io.mrkuhne.mezo.feature.biometrics.weight.service.WeightLogService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/** A weigh-in far from the previous one is probably a typo or a different scale: ask, never refuse (it is a record). */
@Component
@RequiredArgsConstructor
class WeightJumpRule implements SafetyRule {

    static final String CODE = "ATLAS_SAFETY_WEIGHT_JUMP";

    private final WeightLogService weights;
    private final OwnerToday today;
    private final SafetyProperties properties;

    @Override
    public List<SafetyFinding> evaluate(UUID owner, String type, Map<String, Object> payload) {
        Double kg = "weight".equals(type) ? Fields.num(payload, "weightKg") : null;
        if (kg == null) {
            return List.of();
        }
        LocalDate date = payload.get("date") == null ? today.today() : Fields.date(payload, "date");
        if (date == null) {
            return List.of();
        }
        return weights.list(owner).stream().filter(w -> !w.getDate().isAfter(date))
            .max(Comparator.comparing(WeightLogResponse::getDate)).map(last -> {
                long days = Math.max(1, ChronoUnit.DAYS.between(last.getDate(), date));
                double delta = Math.abs(kg - last.getValue().doubleValue());
                return delta / days > properties.weight().maxKgPerDay()
                    ? List.of(SafetyFinding.confirm(CODE, "weightKg", Fields.fmt(delta), Long.toString(days)))
                    : List.<SafetyFinding>of();
            }).orElse(List.of());
    }
}
