package io.mrkuhne.mezo.feature.atlas.safety.service;

import io.mrkuhne.mezo.feature.atlas.core.turn.AtlasTurnGuidance;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/** Leads the turn's guidance (negative order) when the owner's message is worrying; nothing otherwise. */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_SAFETY_GUARD_SWITCH, havingValue = "true")
public class HealthConcernGuidance implements AtlasTurnGuidance {

    static final int ORDER = -1000;

    private final HealthConcernScreen screen;

    @Override
    public Optional<String> guidance(UUID owner, String userMessage) {
        return screen.guidance(userMessage);
    }

    @Override
    public int order() {
        return ORDER;
    }
}
