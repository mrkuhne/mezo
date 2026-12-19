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
        if (!FactCandidateService.supersedes(candidate, atlas.supersedeOnCorrection())) {
            return null;
        }
        return currentText(userId, candidate.getReplacesFactId());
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
                case "REQUEST_CONFIRMATION" -> "Ehhez kapcsolódik: "; // a same-category „ugyanaz, de más az érték”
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
