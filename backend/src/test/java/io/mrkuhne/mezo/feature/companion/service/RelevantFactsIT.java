package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import io.mrkuhne.mezo.feature.companion.entity.ChatMemoryItem;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.RecalledMemoriesEnvelope;
import io.mrkuhne.mezo.feature.companion.memory.repository.KnowledgeFactRetrievalQuery;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.transaction.annotation.Transactional;

/** mezo-r36n9.18: the „Tudom rólad” disclosure — the confirmed facts that bear on one question, at most six. */
@Transactional
class RelevantFactsIT extends AbstractIntegrationTest {

    @Autowired private RelevantFacts relevantFacts;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private KnowledgeFactPopulator factPopulator;

    @Test
    void testForTurn_shouldReturnMatchingFacts_whenQuestionMentionsThem() {
        UUID user = databasePopulator.populateUser("relevant-facts@test.local");
        factPopulator.fact(user, "Laktózérzékeny", "health", 1);
        KnowledgeFactEntity training = factPopulator.fact(user, "Este edzés után nehezen alszik el", "train", 1);
        factPopulator.fact(user, "Két macskája van", "life", 1);

        List<RecalledMemoriesEnvelope.Item> facts =
                relevantFacts.forTurn(user, "miért fáradtam el az edzés után este?", LocalDate.now(), List.of());

        assertThat(facts).isNotEmpty();
        assertThat(facts.getFirst().refId()).isEqualTo(training.getId());
        assertThat(facts).allSatisfy(item -> {
            assertThat(item.kind()).isEqualTo(ChatMemoryItem.KIND_KNOWLEDGE_FACT);
            assertThat(item.similarity()).isBetween(0.0, 1.0);
        });
        assertThat(facts).extracting(RecalledMemoriesEnvelope.Item::gist).doesNotContain("Két macskája van");
    }

    @Test
    void testForTurn_shouldCapAtSix_whenManyMatch() {
        UUID user = databasePopulator.populateUser("relevant-facts-cap@test.local");
        for (int i = 0; i < 9; i++) {
            factPopulator.fact(user, "Edzés szabály " + i, "train", 1);
        }

        assertThat(relevantFacts.forTurn(user, "edzés", LocalDate.now(), List.of())).hasSize(RelevantFacts.MAX);
    }

    @Test
    void testForTurn_shouldKeepRecalledFactsFirst_andReturnThemWhenSearchThrows() {
        KnowledgeFactRetrievalQuery failing = mock(KnowledgeFactRetrievalQuery.class);
        when(failing.search(any(), any(), any(), anyInt())).thenThrow(new IllegalStateException("db down"));
        RecalledMemoriesEnvelope.Item recalled = new RecalledMemoriesEnvelope.Item(ChatMemoryItem.KIND_KNOWLEDGE_FACT,
                UUID.randomUUID(), LocalDate.now(), "health", "Laktózérzékeny", 0.8);
        RecalledMemoriesEnvelope.Item journal = new RecalledMemoriesEnvelope.Item("journal_entry",
                UUID.randomUUID(), LocalDate.now(), "napló", "valami", 0.9);

        List<RecalledMemoriesEnvelope.Item> facts = new RelevantFacts(failing)
                .forTurn(UUID.randomUUID(), "tej?", LocalDate.now(), List.of(journal, recalled));

        assertThat(facts).containsExactly(recalled);
        assertThat(new RelevantFacts(failing).forTurn(UUID.randomUUID(), "tej?", LocalDate.now(), List.of())).isEmpty();
    }
}
