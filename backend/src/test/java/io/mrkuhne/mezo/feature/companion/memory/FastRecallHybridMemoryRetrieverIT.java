package io.mrkuhne.mezo.feature.companion.memory;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.graph.entity.GraphEdgeEntity;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphNodeEntity;
import io.mrkuhne.mezo.feature.companion.memory.dto.ConsumerPolicy;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryRequest;
import io.mrkuhne.mezo.feature.companion.memory.dto.PreparedMemoryQuery;
import io.mrkuhne.mezo.feature.companion.memory.dto.QueryMode;
import io.mrkuhne.mezo.feature.companion.memory.dto.RetrievalInput;
import io.mrkuhne.mezo.feature.companion.memory.service.GraphMemoryRetriever;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.GraphPopulator;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 4.4 (mezo-r36n9.485.15): every boundary of the hybrid retrievers holds with the rank-first search; only the
 * graph's answer to a chat question is gone.
 */
@TestPropertySource(properties = "mezo.companion.atlas.fast-recall=true")
class FastRecallHybridMemoryRetrieverIT extends HybridMemoryRetrieverIT {

    @Autowired private GraphMemoryRetriever graphRetriever;
    @Autowired private DatabasePopulator users;
    @Autowired private GraphPopulator graphs;

    @Override
    @Test
    void testGraphRetrieve_shouldMapOwnerScopedNeighborhoodToStableEdgeCandidates() {
        UUID owner = users.populateUser("fast-graph@test.local");
        GraphNodeEntity from = graphs.createNode(owner, GraphNodeEntity.KIND_PERSON, "Boglárka");
        GraphNodeEntity to = graphs.createNode(owner, GraphNodeEntity.KIND_PERSON, "Kerámiakör");
        graphs.createEdge(owner, from.getId(), to.getId(), GraphEdgeEntity.KIND_RELATES_TO, "0.800");

        assertThat(graphRetriever.appliesTo(asked(owner, ConsumerPolicy.CHAT_AMBIENT))).isFalse();
        assertThat(graphRetriever.retrieve(asked(owner, ConsumerPolicy.CHAT_AMBIENT))).isEmpty();
        assertThat(graphRetriever.appliesTo(asked(owner, ConsumerPolicy.PERSONAL_CONTEXT))).isTrue();
        assertThat(graphRetriever.retrieve(asked(owner, ConsumerPolicy.PERSONAL_CONTEXT))).hasSize(1);
    }

    private static RetrievalInput asked(UUID owner, ConsumerPolicy policy) {
        String question = "Mit tudunk Boglárka köréről?";
        return new RetrievalInput(new MemoryRequest(owner, policy, question, List.of(), LocalDate.now(), 1200, null, false),
                new PreparedMemoryQuery(QueryMode.SELF_CONTAINED, question, question, Optional.empty(), Optional.empty()),
                "gemini-embedding-001-768-v1", 30, null, null);
    }
}
