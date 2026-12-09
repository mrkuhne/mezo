package io.mrkuhne.mezo.feature.companion.service;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.feature.companion.entity.ChatMemoryItem;
import io.mrkuhne.mezo.feature.companion.entity.RecalledMemoriesEnvelope;
import io.mrkuhne.mezo.feature.companion.memory.repository.KnowledgeFactRetrievalQuery;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

/**
 * The confirmed facts that bear on one question (mezo-r36n9.18) — what the chat's „Tudom rólad” bubble shows.
 *
 * <p>Every confirmed fact already sits in the prompt (facts-always, ADR 0043 amendment); this only REPORTS the few
 * that match the question, as {@code kind = knowledge_fact} items of the turn's recalled-memories disclosure. The
 * ones recall already returned come first, topped up from the lexical fact search. A failing search reports
 * nothing and never fails the turn.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class RelevantFacts {

    public static final int MAX = 6;
    /** The lexical search scores any trigram overlap above zero; below this a fact does not bear on the question. */
    static final double MIN_SCORE = 0.08;

    private final KnowledgeFactRetrievalQuery factQuery;

    public List<RecalledMemoriesEnvelope.Item> forTurn(UUID userId, String question, LocalDate today,
            List<RecalledMemoriesEnvelope.Item> recalled) {
        List<RecalledMemoriesEnvelope.Item> facts = new ArrayList<>();
        Set<UUID> seen = new HashSet<>();
        for (RecalledMemoriesEnvelope.Item item : recalled) {
            if (ChatMemoryItem.KIND_KNOWLEDGE_FACT.equals(item.kind()) && seen.add(item.refId()) && facts.size() < MAX) {
                facts.add(item);
            }
        }
        if (facts.size() >= MAX) {
            return List.copyOf(facts);
        }
        try {
            for (KnowledgeFactRetrievalQuery.Hit hit : factQuery.search(userId, question, today, MAX)) {
                if (hit.score() >= MIN_SCORE && seen.add(hit.id()) && facts.size() < MAX) {
                    facts.add(new RecalledMemoriesEnvelope.Item(ChatMemoryItem.KIND_KNOWLEDGE_FACT, hit.id(),
                            hit.occurredOn(), hit.category(), hit.factText(), Math.clamp(hit.score(), 0.0, 1.0)));
                }
            }
        } catch (RuntimeException e) {
            log.warn("Relevant-facts search failed; the turn reports none", e);
        }
        return List.copyOf(facts);
    }
}
