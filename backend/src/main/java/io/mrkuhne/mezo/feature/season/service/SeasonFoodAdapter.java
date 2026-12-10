package io.mrkuhne.mezo.feature.season.service;

import io.mrkuhne.mezo.api.dto.DietSettingsResponse;
import io.mrkuhne.mezo.api.dto.FuelSettingsResponse;
import io.mrkuhne.mezo.api.dto.SetDietSettingsRequest;
import io.mrkuhne.mezo.api.dto.SensitivityProfileRequest;
import io.mrkuhne.mezo.api.dto.SetFuelSettingsRequest;
import io.mrkuhne.mezo.feature.fuel.service.FuelSettingsService;
import io.mrkuhne.mezo.feature.meal.service.kaja.KajaGoalService;
import io.mrkuhne.mezo.feature.nutrition.service.DietSettingsService;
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
    private final DietSettingsService dietSettings;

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
    public void dietStyle(UUID owner, String style, Integer proteinGkgX10, Integer fatPctX10) {
        DietSettingsResponse now = dietSettings.getSettings(owner);
        boolean custom = "custom".equals(style);
        int fat = fatPctX10 == null ? 300 : fatPctX10;
        int protein = 300;   // custom's protein % is advisory — the g/kg override wins; keeps the 100 % sum
        dietSettings.setSettings(owner, SetDietSettingsRequest.builder()
            .splitPreset(SetDietSettingsRequest.SplitPresetEnum.fromValue(style))
            .proteinPctX10(custom ? protein : null)
            .carbsPctX10(custom ? 1000 - protein - fat : null)
            .fatPctX10(custom ? fat : null)
            .proteinTier(SetDietSettingsRequest.ProteinTierEnum.fromValue(now.getProteinTier().getValue()))
            .proteinGkgX10(proteinGkgX10)
            .waterMl(now.getWaterMl())
            .fiberG(now.getFiberG())
            .dayTypeShiftKcal(now.getDayTypeShiftKcal())
            .learningEnabled(now.getLearningEnabled())
            .build());
    }

    @Override
    public void goalOverride(UUID owner, String key, BigDecimal value) {
        kajaGoals.override(owner, key, value);
    }
}
