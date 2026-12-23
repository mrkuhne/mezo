package io.mrkuhne.mezo.feature.companion.memory.service;

import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryCandidate;
import io.mrkuhne.mezo.feature.companion.memory.dto.RetrievalInput;
import io.mrkuhne.mezo.feature.companion.memory.repository.LexicalMemoryQuery;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/** Exact-term and fuzzy lexical retrieval over canonical memory items. */
@Service("lexical")
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class LexicalMemoryRetriever implements MemoryRetriever {

    private final LexicalMemoryQuery query;

    @Override
    public String name() {
        return "lexical";
    }

    @Override
    public List<MemoryCandidate> retrieve(RetrievalInput input) {
        return query.search(
                        input.request().userId(), input.query().denseQuery(), input.request().asOf(),
                        input.request().conversationId(), input.candidateLimit(), input.sourceKind(), input.window())
                .stream()
                .map(hit -> new MemoryCandidate(
                        name(), "memory_item", hit.itemId(), hit.itemId(), hit.sourceId(),
                        hit.sourceKind(), hit.label(), hit.content(), hit.occurredOn(), hit.score(),
                        false, false, hit.salience().doubleValue(), hit.diversityGroupId(), null))
                .toList();
    }
}
