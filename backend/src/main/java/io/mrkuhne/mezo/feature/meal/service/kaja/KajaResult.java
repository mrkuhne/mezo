package io.mrkuhne.mezo.feature.meal.service.kaja;

import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * The scored day. {@code score} is null while locked. Positive contributor points are on the 100-scale (renormalised
 * weight × fraction), so the positives add up to the quality part of the score; negative points are subtracted as is.
 *
 * @param quality       Σ⁺ / Σw available (0..1), null while locked
 * @param glucoseBands  meal id → low|mid|high for meals with known carbs
 */
public record KajaResult(boolean locked, int kcalToUnlock, Integer score, Double quality, List<Contributor> contributors,
                         Map<UUID, String> glucoseBands) {

    /** {@code sign} +1 / −1; {@code points} ≥ 0 (the sign carries the direction); {@code mealIds} largest effect first. */
    public record Contributor(String key, int sign, double points, double max, String valueText, List<UUID> mealIds) {
    }
}
