package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * Atlas 1.2 / 2.1 (mezo-r36n9.485.2, .485.20): „Ezt váltja: …" — the text of the fact a pending proposal would
 * replace, for every surface that shows the proposal (the Tudás list, the chat chip, A heted). Resolved live and
 * owner-checked; only while {@code supersede-on-correction} is on (off, accepting supersedes nothing, so no surface
 * may say it would) and only while the old fact is still current (accepting would change nothing otherwise).
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class CandidateReplacement {

    private final KnowledgeFactRepository knowledgeFactRepository;
    private final AtlasMemoryProperties atlas;
    private final OwnerToday ownerToday;

    private static final int MAX_SUCCESSOR_HOPS = 5;

    /** The replaced fact's current text, or {@code null} when the proposal replaces nothing (any more). */
    public String replacesText(UUID userId, LearnedFactEntity candidate) {
        KnowledgeFactEntity replaced = replaced(userId, candidate);
        return replaced == null ? null : replaced.getFactText();
    }

    /**
     * The current fact accepting the proposal supersedes, or {@code null}: the replacement the extractor or the decision
     * engine named, and — while {@code settle-conflicts} is on (mezo-r36n9.485.25) — the fact a REQUEST_CONFIRMATION
     * contradicts. The one answer for the card's line and for the accept itself. With that switch, a named fact that was
     * replaced since stands for the one that replaced it (of two open proposals against „3”, the second meets the first).
     */
    KnowledgeFactEntity replaced(UUID userId, LearnedFactEntity candidate) {
        boolean named = namesReplacement(candidate);
        boolean conflict = !named && atlas.settleConflicts() && isConflict(candidate);
        UUID id = named ? candidate.getReplacesFactId() : conflict ? candidate.getTargetFactId() : null;
        KnowledgeFactEntity fact = id == null ? null : owned(userId, id);
        if (atlas.settleConflicts() && candidate.getPromotedFactId() == null) {
            fact = liveSuccessor(userId, fact);
        }
        if (fact == null || !CurrentFactRule.isCurrent(fact, ownerToday.today())) {
            return null;
        }
        return conflict && outlives(fact, candidate) ? null : fact;
    }

    /** Whether the open proposal offers „Mindkettő igaz”: it would replace a fact only he can judge as contradicted. */
    public boolean canKeepBoth(UUID userId, LearnedFactEntity candidate) {
        return atlas.settleConflicts() && candidate.getUserDecision() == null && isConflict(candidate)
                && replaced(userId, candidate) != null;
    }

    /** Whether the extractor or the decision engine named a fact this proposal replaces, current or not. */
    boolean namesReplacement(LearnedFactEntity candidate) {
        return FactCandidateService.supersedes(candidate, atlas.supersedeOnCorrection());
    }

    private static boolean isConflict(LearnedFactEntity candidate) {
        return MemoryAction.REQUEST_CONFIRMATION.name().equals(candidate.getDecision());
    }

    /** „Ezen a héten ötször” does not end „hetente háromszor”: when the sentence is over, the fact holds again. */
    private static boolean outlives(KnowledgeFactEntity fact, LearnedFactEntity candidate) {
        return candidate.getValidTo() != null
                && (fact.getValidTo() == null || fact.getValidTo().isAfter(candidate.getValidTo()));
    }

    private KnowledgeFactEntity liveSuccessor(UUID userId, KnowledgeFactEntity fact) {
        KnowledgeFactEntity current = fact;
        for (int hop = 0; hop < MAX_SUCCESSOR_HOPS && current != null && current.getSupersededBy() != null; hop++) {
            current = owned(userId, current.getSupersededBy());
        }
        return current;
    }

    private KnowledgeFactEntity owned(UUID userId, UUID factId) {
        return knowledgeFactRepository.findByIdAndCreatedByAndDeletedFalse(factId, userId).orElse(null);
    }

    /**
     * Atlas 2.2 (mezo-r36n9.485.6): the whole line a proposal shows about the fact it acts on — „Ezt váltja: …"
     * (SUPERSEDE, the 1.2 line), „Ezt pontosítja: …" (CORRECT / REFINE), „Ezt zárja le: …" (ARCHIVE) — or
     * {@code null}. The app shows this line when present (the text comes from the server); an older app keeps
     * showing {@link #replacesText}.
     */
    public String relationLine(UUID userId, LearnedFactEntity candidate) {
        String decision = candidate.getDecision();
        String replaces = replacesText(userId, candidate);
        if (replaces != null && (candidate.getTargetFactId() == null || isConflict(candidate))) {
            return "Ezt váltja: " + replaces;
        }
        if (candidate.getTargetFactId() != null && decision != null) {
            String prefix = switch (decision) {
                case "CORRECT", "REFINE" -> "Ezt pontosítja: ";
                case "ARCHIVE" -> "Ezt zárja le: ";
                // a same-category „ugyanaz, de más az érték” that stays beside it
                case "REQUEST_CONFIRMATION" -> "Ehhez kapcsolódik: ";
                default -> null;
            };
            String text = prefix == null ? null : currentText(userId, candidate.getTargetFactId());
            return text == null ? null : prefix + text;
        }
        return null;
    }

    private String currentText(UUID userId, UUID factId) {
        return knowledgeFactRepository.findByIdAndCreatedByAndDeletedFalse(factId, userId)
                .filter(old -> CurrentFactRule.isCurrent(old, ownerToday.today()))
                .map(KnowledgeFactEntity::getFactText)
                .orElse(null);
    }
}
