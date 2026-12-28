package io.mrkuhne.mezo.feature.companion.service;

import jakarta.persistence.EntityManager;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * mezo-r36n9.485.26: one owner's learning writes happen one after the other — two overlapping extractions, a double tap
 * on "Megjegyzem", a forget next to a decision. Without it both sides read "not there yet" and mint the fact twice.
 * Lock order: this first, then the {@code ai_message} row lock of the extraction gate; every caller that takes both
 * must keep it. Never taken around a model call on the decision-engine path.
 */
@Component
@RequiredArgsConstructor
public class FactOwnerLock {

    private final EntityManager entityManager;

    /** The caller holds the write transaction; PostgreSQL releases the lock with it. Re-entrant in one transaction. */
    public void lock(UUID owner) {
        // PostgreSQL advisory locks have no JPQL equivalent
        entityManager.createNativeQuery(
                "select pg_advisory_xact_lock(hashtextextended('companion-facts:' || cast(:owner as text), 0))")
                .setParameter("owner", owner.toString()).getSingleResult();
    }
}
