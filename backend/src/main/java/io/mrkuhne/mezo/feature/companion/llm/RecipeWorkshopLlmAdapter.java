package io.mrkuhne.mezo.feature.companion.llm;

import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.recipe.service.RecipeWorkshopLlm;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * Companion-side adapter for the recipe-owned {@link RecipeWorkshopLlm} port (ADR 0012).
 * Companion off -> no bean -> the workshop endpoint degrades to a clean 503.
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class RecipeWorkshopLlmAdapter implements RecipeWorkshopLlm {

    private final CompanionLlm companionLlm;
    private final HelperContext context;

    @Override
    public String complete(AiFeature feature, UUID user, String systemPrompt, String userMessage) {
        return companionLlm.complete(systemPrompt, context.before(feature, user, userMessage));
    }
}
