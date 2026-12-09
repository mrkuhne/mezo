package io.mrkuhne.mezo.feature.companion.config;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

/**
 * Ambient memory recall on the conversation-first chat path (mezo-r36n9.18, Boop "Az egy AI" slice 1).
 *
 * @param enabled false restores the pre-slice behaviour (no recall, no {@code [Emlékek]} block, no
 *                disclosure) without a release — the rollback switch
 */
@ConfigurationProperties(prefix = "mezo.companion.conversation.recall")
public record ConversationRecallProperties(@DefaultValue("true") boolean enabled) {}
