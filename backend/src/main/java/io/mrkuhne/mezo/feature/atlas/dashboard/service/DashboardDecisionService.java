package io.mrkuhne.mezo.feature.atlas.dashboard.service;

import io.mrkuhne.mezo.api.dto.AtlasDashboardDecision;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasPreferenceService;
import io.mrkuhne.mezo.feature.atlas.dashboard.config.DashboardProperties;
import io.mrkuhne.mezo.feature.atlas.living.service.LivingState;
import io.mrkuhne.mezo.feature.atlas.living.service.LivingStateService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * The explainable home-screen decision (mezo-r36n9.420 W2). A deterministic read model over the living state and a
 * few signals; no model call. The only stored value is the owner's opt-out (key {@value #PREFERENCE_KEY}).
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_LIVING_SWITCH, FeaturesConfiguration.ATLAS_DASHBOARD_SWITCH},
    havingValue = "true")
public class DashboardDecisionService {

    public static final String PREFERENCE_KEY = "dashboard.personalised";

    private final LivingStateService livingState;
    private final DashboardSignalReader signalReader;
    private final AtlasPreferenceService preferences;
    private final DashboardProperties properties;

    /** The decision for {@code date} (null = today); a future date is a 400. */
    public AtlasDashboardDecision decide(UUID owner, LocalDate date) {
        LivingState living = livingState.state(owner, date);
        boolean personalised = personalised(owner);
        DashboardSignals signals = living.facts().today() && personalised
            ? signalReader.read(owner, living.date(), living.updatedAt()) : DashboardSignals.none();
        return DashboardRules.decide(living, signals, personalised, properties);
    }

    /** True until the owner switches personalisation off. */
    public boolean personalised(UUID owner) {
        return Boolean.TRUE.equals(preferences.get(owner, PREFERENCE_KEY, Boolean.class, Boolean.TRUE));
    }

    public boolean setPersonalised(UUID owner, boolean personalised) {
        preferences.put(owner, PREFERENCE_KEY, personalised);
        return personalised;
    }
}
