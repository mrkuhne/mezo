package io.mrkuhne.mezo.feature.companion.service;

import java.util.Collection;
import java.util.Set;
import java.util.UUID;
import org.springframework.lang.Nullable;

/**
 * Atlas 5.3 ({@code forget-v2}): these rows, or this text, were forgotten. Published inside the forget's transaction and
 * handled in it, by the features outside the companion that keep a copy of the sentence (the companion cannot call them).
 *
 * @param refIds  the forgotten facts, proposals or patterns
 * @param textKey the forgotten text's {@code fact_text} veto key; null when only the rows went
 */
public record ForgottenTextEvent(UUID userId, Set<UUID> refIds, @Nullable String textKey) {

    public ForgottenTextEvent(UUID userId, Collection<UUID> refIds, @Nullable String textKey) {
        this(userId, Set.copyOf(refIds), textKey);
    }
}
