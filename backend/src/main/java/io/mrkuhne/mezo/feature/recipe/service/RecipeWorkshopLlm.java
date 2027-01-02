package io.mrkuhne.mezo.feature.recipe.service;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import java.util.UUID;

/**
 * Recipe-owned LLM port for the Receptműhely turn (ADR 0012, mezo-92pb). The companion feature
 * provides the adapter; recipe never imports {@code feature.companion}. An absent bean
 * (companion off) degrades the endpoint to a clean 503 via ObjectProvider.
 */
public interface RecipeWorkshopLlm {

    /** @param feature which of the two recipe helpers asks; it decides what of {@code user}'s life comes along */
    String complete(AiFeature feature, UUID user, String systemPrompt, String userMessage);
}
