package io.mrkuhne.mezo.feature.atlas.core.config;

/** What a model call is for; {@code mezo.atlas.routing.tiers} maps each class to a model tier (architecture §5). */
public enum AtlasTaskClass {
    EXTRACTION,
    CLASSIFICATION,
    INTENT_ROUTING,
    STRUCTURED_PARSING,
    SUMMARIZATION,
    MULTIMODAL,
    COMPLEX_REASONING,
    AGENT_PLANNING,
    LONG_CONTEXT,
    PERSONAL_SYNTHESIS
}
