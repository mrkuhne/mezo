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
    private final io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties atlas;
    private final org.springframework.beans.factory.ObjectProvider<
            io.mrkuhne.mezo.feature.companion.usermodel.service.UserModelService> userModel;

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
        // Atlas 3.1 (user-model): the compact picture no longer carries every fact, so the facts that fell out of it
        // come back here — only those, and only a few (see retrieve)
        return input.sourceKind() == null && (!skippedForPolicy(input) || atlas.userModel());
    }

    private boolean skippedForPolicy(RetrievalInput input) {
        return properties.recallShapeFor(input.request().consumerPolicy()).skippedRetrievers().contains(name());
    }

    /** Atlas 3.1: for a policy that skips facts, only the facts outside this question's prompt, capped. */
    private List<KnowledgeFactRetrievalQuery.Hit> outsideThePrompt(RetrievalInput input,
            List<KnowledgeFactRetrievalQuery.Hit> hits) {
        if (!skippedForPolicy(input)) {
            return hits;
        }
        var picture = userModel.getIfAvailable();
        if (picture == null) {
            return List.of(); // no picture bean: the dump still carries every fact
        }
        var allowed = picture.recallableFactIds(input.request().userId(), input.query().rawQuery());
        return hits.stream().filter(hit -> allowed.contains(hit.id()))
                .limit(atlas.userModelBudget().recallFacts()).toList();
    }

    @Override
    public List<MemoryCandidate> retrieve(RetrievalInput input) {
        return outsideThePrompt(input, query.search(
                        input.request().userId(), input.query().rawQuery(),
                        input.request().asOf(), input.candidateLimit()))
                .stream()
                .map(hit -> new MemoryCandidate(
                        name(), "knowledge_fact", hit.id(), null, hit.id(), "knowledge_fact",
                        hit.category(), hit.factText(), hit.occurredOn(), hit.score(),
                        hit.pinned(), hit.conflicting(), 1.0, null, hit.conflictingWithId()))
                .toList();
    }
}
