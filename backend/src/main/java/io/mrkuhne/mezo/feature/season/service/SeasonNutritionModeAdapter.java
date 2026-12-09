package io.mrkuhne.mezo.feature.season.service;

import io.mrkuhne.mezo.feature.nutrition.port.NutritionModePort;
import io.mrkuhne.mezo.feature.nutrition.service.NutritionMode;
import io.mrkuhne.mezo.feature.season.repository.SeasonRepository;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/** {@link NutritionModePort} over the active season's draft (the Rutin's step 12 choice). */
@Component
@RequiredArgsConstructor
public class SeasonNutritionModeAdapter implements NutritionModePort {

    private final SeasonRepository seasonRepository;

    @Override
    public NutritionMode modeOf(UUID owner) {
        return seasonRepository.findActive(owner)
            .map(s -> s.getDraft() == null ? null : s.getDraft().nutritionMode())
            .map(NutritionMode::of)
            .orElse(NutritionMode.BY_DAY);
    }
}
