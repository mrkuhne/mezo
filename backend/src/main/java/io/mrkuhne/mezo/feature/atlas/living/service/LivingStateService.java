package io.mrkuhne.mezo.feature.atlas.living.service;

import io.mrkuhne.mezo.feature.atlas.core.stats.UncertaintyRules;
import io.mrkuhne.mezo.feature.atlas.living.config.LivingProperties;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * The living state of one day (mezo-r36n9.420 W2): a deterministic read model over the owner's existing data. No model
 * call, nothing stored. The dashboard decision builds on {@link #state}.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_LIVING_SWITCH, havingValue = "true")
public class LivingStateService {

    private final LivingInputReader reader;
    private final LivingProperties properties;
    private final UncertaintyRules uncertaintyRules;

    /** The owner's day for {@code date} (null = today); a future date is a 400. */
    public LivingState state(UUID owner, LocalDate date) {
        LocalDate day = reader.requireDate(date);
        return LivingRules.derive(reader.read(owner, day), properties, uncertaintyRules);
    }
}
