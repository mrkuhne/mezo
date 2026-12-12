package io.mrkuhne.mezo.feature.atlas.safety.service;

import io.mrkuhne.mezo.feature.atlas.safety.config.SafetyProperties;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.meal.service.WaterLogService;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/** A day's water above the cap: ask for confirmation. */
@Component
@RequiredArgsConstructor
class WaterCapRule implements SafetyRule {

    static final String CODE = "ATLAS_SAFETY_WATER_DAILY_CAP";

    private final WaterLogService water;
    private final OwnerToday today;
    private final SafetyProperties properties;

    @Override
    public List<SafetyFinding> evaluate(UUID owner, String type, Map<String, Object> payload) {
        Double amount = "water".equals(type) ? Fields.num(payload, "amountMl") : null;
        if (amount == null) {
            return List.of();
        }
        LocalDate date = payload.get("date") == null ? today.today() : Fields.date(payload, "date");
        if (date == null) {
            return List.of();
        }
        double total = water.sumForDay(owner, date) + amount;
        return total > properties.water().dailyCapMl()
            ? List.of(SafetyFinding.confirm(CODE, "amountMl", Fields.fmt(total))) : List.of();
    }
}
