package io.mrkuhne.mezo.feature.meal.service.kaja;

import java.math.BigDecimal;

/**
 * One Kaja goal of the day (mezo-r36n9.288.8, spec 2026-12-07-boop-kaja-design §5): the live automatic target, the
 * owner's own value when he set one, and which of the three groups it sits in.
 *
 * @param target     the effective target (own value when {@code own}, else {@code autoTarget})
 * @param autoTarget the live automatic value — what „vissza az automatikusra” restores
 */
public record KajaGoal(String key, Group group, String unit, BigDecimal target, boolean own, BigDecimal autoTarget) {

    /** Energia és makrók · Érd el · Ne lépd túl. */
    public enum Group { ENERGY, TARGET, LIMIT }
}
