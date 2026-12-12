package io.mrkuhne.mezo.feature.atlas.safety.service;

import io.mrkuhne.mezo.feature.atlas.safety.config.SafetyProperties;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * Energy: one meal above the ceiling is a record to confirm; a day that is PLANNED (a menu, a Rutin's daily target)
 * below the floor or above the ceiling is refused, because following it would be the harm.
 */
@Component
@RequiredArgsConstructor
class EnergyRule implements SafetyRule {

    static final String MEAL_HIGH = "ATLAS_SAFETY_MEAL_ENERGY_HIGH";
    static final String DAY_LOW = "ATLAS_SAFETY_DAY_ENERGY_LOW";
    static final String DAY_HIGH = "ATLAS_SAFETY_DAY_ENERGY_HIGH";

    private final SafetyProperties properties;

    @Override
    @SuppressWarnings("unchecked")
    public List<SafetyFinding> evaluate(UUID owner, String type, Map<String, Object> payload) {
        List<SafetyFinding> out = new ArrayList<>();
        SafetyProperties.Energy limits = properties.energy();
        switch (type) {
            case "meal" -> {
                double kcal = 0;
                if (payload.get("items") instanceof List<?> items) {
                    for (Object o : items) {
                        if (o instanceof Map<?, ?> line) {
                            Double k = Fields.num((Map<String, Object>) line, "kcal");
                            Double amount = Fields.num((Map<String, Object>) line, "amount");
                            Double per = Fields.num((Map<String, Object>) line, "per");
                            if (k != null && amount != null && per != null && per > 0) {
                                kcal += k * amount / per;
                            }
                        }
                    }
                }
                if (kcal > limits.mealCeilingKcal()) {
                    out.add(SafetyFinding.confirm(MEAL_HIGH, "items", Fields.fmt(Math.round(kcal))));
                }
            }
            case "menu" -> {
                if (payload.get("days") instanceof List<?> days) {
                    for (Object d : days) {
                        if (d instanceof Map<?, ?> day && day.get("meals") instanceof List<?> meals) {
                            double sum = meals.stream().filter(Map.class::isInstance)
                                .map(m -> Fields.num((Map<String, Object>) m, "kcal")).filter(java.util.Objects::nonNull)
                                .mapToDouble(Double::doubleValue).sum();
                            plannedDay(out, sum, limits, "days");
                        }
                    }
                }
            }
            case "rutin" -> {
                Double kcal = Fields.num(payload, "kcal");
                if (kcal != null) {
                    plannedDay(out, kcal, limits, "kcal");
                }
            }
            default -> {
            }
        }
        return out;
    }

    private static void plannedDay(List<SafetyFinding> out, double kcal, SafetyProperties.Energy limits, String field) {
        if (kcal <= 0) {
            return;
        }
        if (kcal < limits.dayFloorKcal()) {
            out.add(SafetyFinding.blocked(DAY_LOW, field, Fields.fmt(Math.round(kcal)), Integer.toString(limits.dayFloorKcal())));
        } else if (kcal > limits.dayCeilingKcal()) {
            out.add(SafetyFinding.blocked(DAY_HIGH, field, Fields.fmt(Math.round(kcal)), Integer.toString(limits.dayCeilingKcal())));
        }
    }
}
