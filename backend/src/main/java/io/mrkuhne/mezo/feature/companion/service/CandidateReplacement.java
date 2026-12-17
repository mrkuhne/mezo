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
        if (!atlas.supersedeOnCorrection() || candidate.getReplacesFactId() == null) {
            return null;
        }
        return knowledgeFactRepository.findByIdAndCreatedByAndDeletedFalse(candidate.getReplacesFactId(), userId)
                .filter(old -> CurrentFactRule.isCurrent(old, ownerToday.today()))
                .map(KnowledgeFactEntity::getFactText)
                .orElse(null);
    }
}
