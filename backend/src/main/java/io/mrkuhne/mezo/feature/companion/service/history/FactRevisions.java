package io.mrkuhne.mezo.feature.companion.service.history;

import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity;
import io.mrkuhne.mezo.feature.companion.repository.FactRevisionQuery;
import io.mrkuhne.mezo.feature.companion.repository.MemoryForgetVetoRepository;
import io.mrkuhne.mezo.feature.companion.service.ForgetVetoVectors;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Component;

/**
 * Atlas 3.3 (mezo-r36n9.485.11): the ONE writer of {@code knowledge_fact_revision}. The two places that rewrite a
 * fact's text in place — accepting a CORRECT / REFINE proposal and the Tudás editor — hand the fact over BEFORE they
 * change it, in their own transaction. Recording is not behind the {@code change-history} switch (bookkeeping no
 * reader shows while it is off); forgetting is not either: a forgotten fact takes its earlier wordings with it, and a
 * forgotten text is never kept as somebody's earlier wording.
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class FactRevisions {

    /** Revisions checked against the paraphrase guard per forget (each check may embed one text). */
    static final int SEMANTIC_HEAL_BUDGET = 40;

    private final FactRevisionQuery query;
    private final MemoryForgetVetoRepository vetoRepository;
    private final ObjectProvider<ForgetVetoVectors> vetoVectors;

    /**
     * Keeps {@code fact}'s current wording as an earlier version — call it before the text is replaced by
     * {@code newText}. Nothing is written when the wording does not really change, when the old wording is itself a
     * forgotten text, or when {@code candidateId}'s proposal already left its revision on this fact (a replay).
     *
     * @return true when a revision was written
     */
    public boolean record(UUID userId, KnowledgeFactEntity fact, String newText, String kind, UUID candidateId) {
        String before = fact.getFactText();
        if (before == null || before.isBlank() || fact.getId() == null) {
            return false;
        }
        String key = MemoryForgetVetoEntity.factTextVetoKey(before);
        if (newText != null && key.equals(MemoryForgetVetoEntity.factTextVetoKey(newText))) {
            return false; // same sentence (case / spacing): not a change worth a history line
        }
        if (vetoRepository.existsByCreatedByAndDomainAndVetoKeyAndDeletedFalse(
                userId, MemoryForgetVetoEntity.DOMAIN_FACT_TEXT, key)) {
            return false;
        }
        return query.insert(userId, fact.getId(), before, fact.getValidFrom(), kind, candidateId);
    }

    /** The fact was forgotten: every earlier wording of it goes (hard delete). */
    public void forgetOfFact(UUID userId, UUID factId) {
        query.deleteOfFact(userId, factId);
    }

    /** A replaced fact's row goes while its successor stays: its earlier wordings become the successor's. */
    public void passTo(UUID userId, UUID factId, UUID successorId) {
        query.moveToFact(userId, factId, successorId);
    }

    /** A text was forgotten (a veto row was written for it): no fact keeps it as an earlier wording. */
    public void forgetText(UUID userId, String vetoKey) {
        List<UUID> same = query.of(userId).stream()
                .filter(r -> vetoKey.equals(MemoryForgetVetoEntity.factTextVetoKey(r.textBefore())))
                .map(FactRevisionQuery.Revision::id).toList();
        query.delete(userId, same);
    }

    /**
     * The repair after a forget and every night: revisions of a soft-deleted fact, revisions whose wording is a
     * forgotten text, and — {@code semantic}, after a forget — revisions that restate a forgotten text in other words
     * (the paraphrase guard of {@code forget-v2}; an outage keeps the row for the next run, the exact-text rule and
     * the read-side check still hold).
     *
     * @return how many rows went
     */
    public int heal(UUID userId, boolean semantic) {
        int gone = query.deleteOrphans(userId);
        Set<String> vetoed = vetoKeys(userId);
        List<FactRevisionQuery.Revision> left = query.of(userId);
        List<UUID> drop = left.stream()
                .filter(r -> vetoed.contains(MemoryForgetVetoEntity.factTextVetoKey(r.textBefore())))
                .map(FactRevisionQuery.Revision::id).collect(Collectors.toList());
        ForgetVetoVectors vectors = semantic ? vetoVectors.getIfAvailable() : null;
        if (vectors != null) {
            left.stream().filter(r -> !drop.contains(r.id()))
                    .sorted((a, b) -> b.changedAt().compareTo(a.changedAt())).limit(SEMANTIC_HEAL_BUDGET)
                    .filter(r -> vectors.check(userId, r.textBefore()) == ForgetVetoVectors.Check.RESTATES)
                    .forEach(r -> drop.add(r.id()));
        }
        gone += query.delete(userId, drop);
        if (gone > 0) {
            log.info("Fact history heal for user {}: {} earlier wording(s) removed", userId, gone);
        }
        return gone;
    }

    /** The owner's forgotten fact texts, as veto keys. */
    Set<String> vetoKeys(UUID userId) {
        return vetoRepository.findByCreatedByAndDomainAndDeletedFalse(userId, MemoryForgetVetoEntity.DOMAIN_FACT_TEXT)
                .stream().map(MemoryForgetVetoEntity::getVetoKey).collect(Collectors.toSet());
    }
}
