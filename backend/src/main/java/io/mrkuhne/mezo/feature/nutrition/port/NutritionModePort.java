package io.mrkuhne.mezo.feature.nutrition.port;

import io.mrkuhne.mezo.feature.nutrition.service.NutritionMode;
import java.util.UUID;

/** The nutrition mode of the owner's running Rutin (season); {@link NutritionMode#BY_DAY} when there is none. */
public interface NutritionModePort {

    NutritionMode modeOf(UUID owner);
}
