package io.mrkuhne.mezo.feature.companion.service;

import java.time.LocalDate;
import java.util.List;
import java.util.Set;
import java.util.UUID;

/**
 * Atlas 1.3 (mezo-r36n9.485.3, {@code forget-v2}): something was forgotten — published inside the forget's transaction,
 * handled after its commit by {@link ForgetPropagationListener}, which carries the forget into every derived copy.
 *
 * @param days       the owner's calendar days whose chat material was forgotten (their summaries go stale); empty for a
 *                   Tudás fact forget, which no summary quotes
 * @param vetoTexts  the forgotten texts whose {@code fact_text} veto also gets an embedding (the relearn guard)
 */
public record MemoryForgottenEvent(UUID userId, Set<LocalDate> days, List<String> vetoTexts) {

    public MemoryForgottenEvent {
        days = days == null ? Set.of() : Set.copyOf(days);
        vetoTexts = vetoTexts == null ? List.of() : List.copyOf(vetoTexts);
    }
}
