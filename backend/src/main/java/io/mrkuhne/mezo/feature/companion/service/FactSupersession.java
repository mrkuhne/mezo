package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Component;

/**
 * Atlas 1.2 (mezo-r36n9.485.2): the ONE writer of "this fact was replaced by a newer one" — used by a drift card's
 * confirm (S6) and by an accepted correction candidate. The old fact stays (history is never deleted): muted with the
 * visible reason {@code superseded} (the Tudás hub's "felülírta egy újabb"), linked to its successor, and its
 * validity closed the day before the successor became true. A merge is NOT a supersession (duplicates are not
 * history): it keeps writing {@code superseded_by} + {@code merged} itself, without a validity end. The reverse, for a
 * released original, is {@link KnowledgeFactEntity#releaseSuccessor()}.
 */
@Component
@RequiredArgsConstructor
public class FactSupersession {

    private final KnowledgeFactRepository repository;
    private final ApplicationEventPublisher eventPublisher;

    /**
     * Supersedes {@code old} by {@code successorId}. {@code successorFrom} is the day the successor became true (null:
     * no validity end is written); an end the old fact already had is never moved forward. Idempotent: an already superseded fact is left exactly as it is.
     *
     * @return true when this call changed {@code old}
     */
    public boolean supersede(UUID userId, KnowledgeFactEntity old, UUID successorId, LocalDate successorFrom) {
        if (old.getId().equals(successorId)
                || (!old.isIncludeInPrompt() && KnowledgeFactEntity.MUTED_SUPERSEDED.equals(old.getMutedReason()))) {
            return false;
        }
        old.mute(KnowledgeFactEntity.MUTED_SUPERSEDED, Instant.now());
        LocalDate ownEnd = old.getValidTo();
        old.replaceBy(successorId);
        if (successorFrom != null) {
            LocalDate end = successorFrom.minusDays(1);
            if (ownEnd != null && ownEnd.isBefore(end)) {
                end = ownEnd; // it had already ended on its own: being replaced later never makes it true for longer
            }
            // a successor stated the same day as the original: the window cannot end before it began
            old.setValidTo(old.getValidFrom() != null && end.isBefore(old.getValidFrom()) ? old.getValidFrom() : end);
        }
        repository.save(old);
        eventPublisher.publishEvent(new KnowledgeFactChangedEvent(userId, old.getId()));
        return true;
    }
}
