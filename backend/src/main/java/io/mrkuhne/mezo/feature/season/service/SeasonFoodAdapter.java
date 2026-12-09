package io.mrkuhne.mezo.feature.season.service;

import io.mrkuhne.mezo.api.dto.FuelSettingsResponse;
import io.mrkuhne.mezo.api.dto.SensitivityProfileRequest;
import io.mrkuhne.mezo.api.dto.SetFuelSettingsRequest;
import io.mrkuhne.mezo.feature.fuel.service.FuelSettingsService;
import io.mrkuhne.mezo.feature.meal.service.kaja.KajaGoalService;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityService;
import io.mrkuhne.mezo.feature.season.port.SeasonFoodPort;
import java.math.BigDecimal;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Component;

/** {@link SeasonFoodPort} over the owning features' services (fuel settings, sensitivity profile, Kaja goals). */
@Component
@RequiredArgsConstructor
public class SeasonFoodAdapter implements SeasonFoodPort {

    /** Absent when {@code mezo.feature.fuel-settings.enabled} is off: the meals-per-day write is then skipped. */
    private final ObjectProvider<FuelSettingsService> fuelSettings;
    private final SensitivityService sensitivityService;
    private final KajaGoalService kajaGoals;

    @Override
    public void mealsPerDay(UUID owner, int meals) {
        fuelSettings.ifAvailable(service -> {
            FuelSettingsResponse now = service.getSettings(owner);
            service.setSettings(owner, new SetFuelSettingsRequest().mealsPerDay(meals)
                .caffeineCutoff(now.getCaffeineCutoff()));
        });
    }

    @Override
    public void sensitivity(UUID owner, SensitivityProfileRequest profile) {
        sensitivityService.setResponse(owner, profile);
    }

    @Override
    public void goalOverride(UUID owner, String key, BigDecimal value) {
        kajaGoals.override(owner, key, value);
    }
}
