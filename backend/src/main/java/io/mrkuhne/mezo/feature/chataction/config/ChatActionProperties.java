package io.mrkuhne.mezo.feature.chataction.config;

import jakarta.validation.constraints.NotNull;
import java.time.Duration;
import java.util.Set;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/** Boop's action cards in the chat (mezo-r36n9.407). */
@Validated
@ConfigurationProperties(prefix = "mezo.companion.actions")
public record ChatActionProperties(
    /** Kill switch, also read by {@code FeaturesConfiguration.CHAT_ACTIONS_SWITCH}. */
    boolean enabled,
    /** The card types on offer; one left out is neither proposed nor executed. */
    @NotNull Set<String> types,
    /** How long an executed card can be taken back. */
    @NotNull Duration undoWindow,
    /** An untapped card lives until the end of the owner's day, but at least this long. */
    @NotNull Duration minValidity
) {
}
