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
 * history): it keeps writing {@code superseded_by} + {@code merged} itself, without a validity end.
 */
@Component
@RequiredArgsConstructor
public class FactSupersession {

    private final KnowledgeFactRepository repository;
    private final ApplicationEventPublisher eventPublisher;

    /**
     * Supersedes {@code old} by {@code successorId}. {@code successorFrom} is the day the successor became true (null:
     * no validity end is written). Idempotent: an already superseded fact is left exactly as it is.
     *
     * @return true when this call changed {@code old}
     */
    public boolean supersede(UUID userId, KnowledgeFactEntity old, UUID successorId, LocalDate successorFrom) {
        if (old.getId().equals(successorId)
                || (!old.isIncludeInPrompt() && KnowledgeFactEntity.MUTED_SUPERSEDED.equals(old.getMutedReason()))) {
            return false;
        }
        old.mute(KnowledgeFactEntity.MUTED_SUPERSEDED, Instant.now());
        old.setSupersededBy(successorId);
        if (successorFrom != null) {
            LocalDate end = successorFrom.minusDays(1);
            // a successor stated the same day as the original: the window cannot end before it began
            old.setValidTo(old.getValidFrom() != null && end.isBefore(old.getValidFrom()) ? old.getValidFrom() : end);
        }
        repository.save(old);
        eventPublisher.publishEvent(new KnowledgeFactChangedEvent(userId, old.getId()));
        return true;
    }

    /**
     * The reverse, for a released original (its successor was forgotten, or the owner re-enabled it): the validity end
     * the supersession wrote is cleared with the link. Only a {@code superseded} row carries a supersession end — a
     * merged-away loser never got one — so the reason is checked BEFORE the caller rewrites it.
     */
    public static void clearSupersessionEnd(KnowledgeFactEntity fact) {
        if (KnowledgeFactEntity.MUTED_SUPERSEDED.equals(fact.getMutedReason())) {
            fact.setValidTo(null);
        }
    }
}
