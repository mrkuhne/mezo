package io.mrkuhne.mezo.feature.meal.service.kaja;

import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotEmpty;
import java.util.List;
import java.util.Map;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/**
 * Kaja score tuning (mezo-r36n9.288.8, spec §5.2/§5.7): positive weights (renormalised over the contributors that
 * have data), negative caps (subtracted in full), the lock share of the kcal target, the per-meal protein floor and
 * the plant-category target.
 */
@Validated
@ConfigurationProperties(prefix = "mezo.fuel.kaja")
public record KajaProperties(
    @DecimalMin("0.0") @DecimalMax("1.0") double lockShare,
    @NotEmpty Map<String, Integer> positive,
    @NotEmpty Map<String, Integer> negative,
    @Min(1) int proteinFloorG,
    @Min(1) int plantTarget,
    @NotEmpty List<String> plantCategories
) {
}
