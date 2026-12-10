package io.mrkuhne.mezo.feature.companion.memory.service;

import io.mrkuhne.mezo.feature.companion.memory.config.MemoryPlatformProperties;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryCandidate;
import io.mrkuhne.mezo.feature.companion.memory.dto.RetrievalInput;
import io.mrkuhne.mezo.feature.companion.memory.repository.KnowledgeFactRetrievalQuery;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/** Confirmed-fact retrieval; facts have stable IDs but no canonical memory_item identity. */
@Service("facts")
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class FactMemoryRetriever implements MemoryRetriever {

    private final KnowledgeFactRetrievalQuery query;
    private final MemoryPlatformProperties properties;

    @Override
    public String name() {
        return "facts";
    }

    /** A confirmed fact is never a {@code memory_item} of any source kind, so a kind-scoped run
     *  (SIMILAR_DAYS) has nothing to find here — skip it instead of spending a pooled JDBC
     *  connection and a slice of the shared deadline on a query whose every row would be
     *  discarded downstream (mezo-eq85.10 FIX 1). Expressed as {@code appliesTo} rather than an
     *  early {@code return List.of()} inside {@link #retrieve} because the coordinator must be able
     *  to tell "never asked" from "asked, found nothing" — see {@link MemoryRetriever#appliesTo}
     *  (fix round 2, FIX A). */
    @Override
    public boolean appliesTo(RetrievalInput input) {
        // mezo-r36n9.371: the chat recall skips facts — every confirmed fact already rides in the chat prompt, and
        // these trigram matches crowded every real memory out of the budget (101 facts, 0 memories in production).
        return input.sourceKind() == null
                && !properties.recallShapeFor(input.request().consumerPolicy()).skippedRetrievers().contains(name());
    }

    @Override
    public List<MemoryCandidate> retrieve(RetrievalInput input) {
        return query.search(
                        input.request().userId(), input.query().rawQuery(),
                        input.request().asOf(), input.candidateLimit())
                .stream()
                .map(hit -> new MemoryCandidate(
                        name(), "knowledge_fact", hit.id(), null, hit.id(), "knowledge_fact",
                        hit.category(), hit.factText(), hit.occurredOn(), hit.score(),
                        hit.pinned(), hit.conflicting(), 1.0, null, hit.conflictingWithId()))
                .toList();
    }
}
