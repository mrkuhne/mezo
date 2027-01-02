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

    /** The replaced fact's current text, or {@code null} when the proposal replaces nothing (any more). */
    public String replacesText(UUID userId, LearnedFactEntity candidate) {
        UUID replaced = replacedFactId(candidate);
        return replaced == null ? null : currentText(userId, replaced);
    }

    /**
     * The fact accepting the proposal supersedes (if it is still current), or {@code null}: the replacement the
     * extractor or the decision engine named, and — while {@code settle-conflicts} is on (mezo-r36n9.485.25) — the fact
     * a REQUEST_CONFIRMATION contradicts. The one answer for the card's line and for the accept itself.
     */
    UUID replacedFactId(LearnedFactEntity candidate) {
        if (FactCandidateService.supersedes(candidate, atlas.supersedeOnCorrection())) {
            return candidate.getReplacesFactId();
        }
        return atlas.settleConflicts() && MemoryAction.REQUEST_CONFIRMATION.name().equals(candidate.getDecision())
                ? candidate.getTargetFactId() : null;
    }

    /** Whether the open proposal offers „Mindkettő igaz”: it would replace a fact only he can judge as contradicted. */
    public boolean canKeepBoth(UUID userId, LearnedFactEntity candidate) {
        return atlas.settleConflicts() && candidate.getUserDecision() == null
                && MemoryAction.REQUEST_CONFIRMATION.name().equals(candidate.getDecision())
                && candidate.getTargetFactId() != null
                && currentText(userId, candidate.getTargetFactId()) != null;
    }

    /**
     * Atlas 2.2 (mezo-r36n9.485.6): the whole line a proposal shows about the fact it acts on — „Ezt váltja: …"
     * (SUPERSEDE, the 1.2 line), „Ezt pontosítja: …" (CORRECT / REFINE), „Ezt zárja le: …" (ARCHIVE) — or
     * {@code null}. The app shows this line when present (the text comes from the server); an older app keeps
     * showing {@link #replacesText}.
     */
    public String relationLine(UUID userId, LearnedFactEntity candidate) {
        String decision = candidate.getDecision();
        if (candidate.getTargetFactId() != null && decision != null) {
            String prefix = switch (decision) {
                case "CORRECT", "REFINE" -> "Ezt pontosítja: ";
                case "ARCHIVE" -> "Ezt zárja le: ";
                // a same-category „ugyanaz, de más az érték”
                case "REQUEST_CONFIRMATION" -> atlas.settleConflicts() ? "Ezt váltja: " : "Ehhez kapcsolódik: ";
                default -> null;
            };
            String text = prefix == null ? null : currentText(userId, candidate.getTargetFactId());
            return text == null ? null : prefix + text;
        }
        String replaces = replacesText(userId, candidate);
        return replaces == null ? null : "Ezt váltja: " + replaces;
    }

    private String currentText(UUID userId, UUID factId) {
        return knowledgeFactRepository.findByIdAndCreatedByAndDeletedFalse(factId, userId)
                .filter(old -> CurrentFactRule.isCurrent(old, ownerToday.today()))
                .map(KnowledgeFactEntity::getFactText)
                .orElse(null);
    }
}
