package io.mrkuhne.mezo.feature.companion.memory;

import static io.mrkuhne.mezo.support.populator.MemoryEmbeddingPopulator.axisVector;
import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.memory.dto.ConsumerPolicy;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryContext;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryContextItem;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryRequest;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryItemEntity;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryRetrievalRunEntity;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryRetrievalRunRepository;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryContextService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * mezo-r36n9.371: the Boop chat's memory recall ({@code CHAT_AMBIENT}) — real memories by relevance, no facts
 * retriever, a dense-cosine floor, per-group quotas and a 6000-token budget. No test transaction: the retriever
 * workers must see committed fixtures.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true",
    "mezo.feature.knowledge-graph.enabled=true"
})
@SuppressWarnings("unchecked")
class ChatAmbientRecallPolicyIT extends AbstractIntegrationTest {

    private static final LocalDate AS_OF = LocalDate.of(2026, 9, 5);
    private static final String VERSION = "gemini-embedding-001-768-v1";

    @Autowired private MemoryContextService service;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private MemoryItemPopulator memoryPopulator;
    @Autowired private KnowledgeFactPopulator factPopulator;
    @Autowired private MemoryRetrievalRunRepository runRepository;

    @Test
    void factsRetrieverSkippedForChatAmbient() {
        UUID owner = databasePopulator.populateUser("chat-recall-facts@test.local");
        factPopulator.fact(owner, "Boglárka a testvérem és sokat futunk együtt.", "life", 4);
        item(owner, "journal_entry", "Boglárkával futottunk a parkban.", 1, 0);

        MemoryContext result = service.retrieve(request(owner, ConsumerPolicy.CHAT_AMBIENT,
                "Mit tudsz Boglárkáról és a futásról? [fake-embed:1]", 6000));

        assertThat(result.items()).extracting(MemoryContextItem::sourceKind).doesNotContain("knowledge_fact");
        MemoryRetrievalRunEntity run = runRepository.findByTraceIdAndCreatedBy(result.traceId(), owner).orElseThrow();
        assertThat((Map<String, Object>) run.getRetrieverTrace().get("facts")).containsEntry("skipped", true);
    }

    @Test
    void noneFitReturnsEmpty() {
        UUID owner = databasePopulator.populateUser("chat-recall-none@test.local");
        item(owner, "journal_entry", "Napsütéses délután a parkban sétáltam a kutyával.", 1, 0);

        MemoryContext result = service.retrieve(request(owner, ConsumerPolicy.CHAT_AMBIENT,
                "Milyen fehérjeport vegyek az edzéshez? [fake-embed:0 1]", 6000));

        assertThat(result.items()).isEmpty();
        assertThat(result.promptBlock()).isEmpty();
    }

    @Test
    void discussedTopicBringsPastConversation() {
        UUID owner = databasePopulator.populateUser("chat-recall-discussed@test.local");
        for (int i = 0; i < 25; i++) {
            item(owner, "daily_summary", "Átlagos nap " + i + ": munka, séta, vacsora, olvasás, alvás tizenegykor.", i + 1, 0);
        }
        MemoryItemEntity talk = item(owner, "chat_turn",
                "Megbeszéltük, hogy a térdfájdalom miatt két hétig csak úszás és kerékpár legyen.", 40, 0);

        MemoryContext result = service.retrieve(request(owner, ConsumerPolicy.CHAT_AMBIENT,
                "Mehetek már futni a térdem miatt? [fake-embed:1]", 6000));

        assertThat(result.items()).extracting(MemoryContextItem::sourceId).contains(talk.getSourceId());
        assertThat(result.promptBlock()).contains("térdfájdalom");
    }

    @Test
    void budgetIsSixThousandTokens() {
        UUID owner = databasePopulator.populateUser("chat-recall-budget@test.local");
        String body = " Hosszabb bejegyzés a napról, edzésről, alvásról és hangulatról, sok részlettel együtt.".repeat(6);
        for (int i = 0; i < 90; i++) {
            item(owner, i % 3 == 0 ? "journal_entry" : i % 3 == 1 ? "daily_summary" : "chat_turn",
                    "Bejegyzés " + i + "." + body + " Egyedi szó: azonosito" + i, i + 1, 0);
        }

        MemoryContext result = service.retrieve(request(owner, ConsumerPolicy.CHAT_AMBIENT,
                "Hogy voltam az elmúlt hónapokban? [fake-embed:1]", 6000));

        assertThat(result.promptBlock().length()).isLessThanOrEqualTo(6000 * 3);
        assertThat(result.items()).hasSizeGreaterThan(20);
    }

    @Test
    void otherPoliciesUnchanged() {
        UUID owner = databasePopulator.populateUser("chat-recall-other-policy@test.local");
        factPopulator.fact(owner, "Boglárka a testvérem és sokat futunk együtt.", "life", 4);

        MemoryContext result = service.retrieve(request(owner, ConsumerPolicy.WEEKLY_MEMOIR,
                "Boglárka futás [fake-embed:1]", 1200));

        MemoryRetrievalRunEntity run = runRepository.findByTraceIdAndCreatedBy(result.traceId(), owner).orElseThrow();
        assertThat((Map<String, Object>) run.getRetrieverTrace().get("facts"))
                .doesNotContainKey("skipped").containsKey("candidateCount");
    }

    private MemoryItemEntity item(UUID owner, String sourceKind, String content, int daysAgo, int axis) {
        MemoryItemEntity item = memoryPopulator.item(owner, sourceKind, UUID.randomUUID(), content,
                AS_OF.minusDays(daysAgo));
        memoryPopulator.vector(item, VERSION, axisVector(axis));
        return item;
    }

    private static MemoryRequest request(UUID owner, ConsumerPolicy policy, String query, int budget) {
        return new MemoryRequest(owner, policy, query, List.of(), AS_OF, budget, UUID.randomUUID(), false);
    }
}
