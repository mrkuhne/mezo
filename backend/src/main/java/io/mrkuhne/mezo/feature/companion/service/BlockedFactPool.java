package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.memory.config.MemoryPlatformProperties;
import io.mrkuhne.mezo.feature.companion.repository.ForgetPropagationQuery;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.service.FactNeighbourLookup.PoolEntry;
import io.mrkuhne.mezo.feature.companion.service.MemoryDecisionEngine.Neighbour;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * Atlas memória B3 (mezo-r36n9.485.23): the texts the owner turned down, as BLOCKED neighbour-pool entries — a
 * rejected chat proposal, a muted fact (silenced by the owner or refuted, never one the system merged or superseded
 * away), and a forget veto that has no vector for the serving embedding version (a rejection's veto carries none on
 * purpose; a forget whose embedding step failed has none yet). A candidate near one of them is not novel, so it is
 * proposed and never auto-learned. These entries only guard novelty: they never become an action's target, never reach
 * the relation call and never hide a message. Every read is owner-scoped.
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class BlockedFactPool {

    private final KnowledgeFactRepository knowledgeFactRepository;
    private final LearnedFactRepository learnedFactRepository;
    private final ForgetPropagationQuery forgetQuery;
    private final MemoryPlatformProperties platform;

    public List<PoolEntry> entries(UUID userId, LocalDate today) {
        List<PoolEntry> out = new ArrayList<>();
        Set<String> seen = new HashSet<>();
        for (LearnedFactEntity rejected : learnedFactRepository
                .findByCreatedByAndUserDecisionAndDeletedFalse(userId, LearnedFactEntity.DECISION_REJECT)) {
            if (!LearnedFactEntity.SOURCE_MERGE.equals(rejected.getSource())) { // „Maradjon külön” is no forget
                add(out, seen, rejected.getId(), rejected.getCategory(), rejected.getCandidateText());
            }
        }
        for (KnowledgeFactEntity fact : knowledgeFactRepository
                .findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(userId)) {
            if (!fact.isIncludeInPrompt() && !KnowledgeFactEntity.MUTED_MERGED.equals(fact.getMutedReason())
                    && !KnowledgeFactEntity.MUTED_SUPERSEDED.equals(fact.getMutedReason())
                    && CurrentFactRule.isCurrent(fact, today)) {
                add(out, seen, fact.getId(), fact.getCategory(), fact.getFactText());
            }
        }
        for (String key : forgetQuery.vetoKeysWithoutVector(userId, platform.servingEmbeddingVersion())) {
            add(out, seen, UUID.randomUUID(), null, key); // the veto key IS the normalised text
        }
        return out;
    }

    private static void add(List<PoolEntry> out, Set<String> seen, UUID id, String category, String text) {
        if (text != null && !text.isBlank() && seen.add(text.trim().toLowerCase().replaceAll("\\s+", " "))) {
            out.add(new PoolEntry(Neighbour.Kind.BLOCKED, id, category, text));
        }
    }
}
