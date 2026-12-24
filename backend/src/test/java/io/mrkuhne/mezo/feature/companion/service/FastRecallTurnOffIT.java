package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doAnswer;

import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphEdgeEntity;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphNodeEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeEmbeddingAdapter;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.GraphPopulator;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

/**
 * Atlas 4.4 (mezo-r36n9.485.15), switch off (the default): the question is embedded when the recall gets to it and the
 * chat recall carries the graph's links.
 */
@ActiveProfiles("companion-fake")
@Import(FastRecallTurnOffIT.Config.class)
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true",
    "mezo.feature.knowledge-graph.enabled=true",
    "mezo.companion.conversation.enabled=true",
    "mezo.companion.memory-platform.serving-mode=NEW",
    "mezo.companion.memory-platform.execution.retriever-timeout-ms=5000"
})
class FastRecallTurnOffIT extends AbstractIntegrationTest {

    static final String QUESTION = "Mit csinált Boglárka a kerámiakörben?";

    @Autowired private ChatService chat;
    @Autowired private Recorder embedded;
    @Autowired private DatabasePopulator users;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private MemoryItemPopulator memories;
    @Autowired private GraphPopulator graphs;
    @MockitoSpyBean private KnowledgeFactService facts;

    private UUID user;
    private volatile boolean underWay;

    /** Overridden by the switched-on twin. */
    boolean on() {
        return false;
    }

    @BeforeEach
    void seed() {
        user = users.populateUser("fast-turn-" + UUID.randomUUID() + "@example.com");
        var item = memories.item(user, "journal_entry", UUID.randomUUID(), "Boglárkával bögrét korongoztunk.",
                LocalDate.now().minusDays(3));
        memories.vector(item, "gemini-embedding-001-768-v1", new FakeEmbeddingAdapter().embedQuery(QUESTION));
        GraphNodeEntity from = graphs.createNode(user, GraphNodeEntity.KIND_PERSON, "Boglárka");
        GraphNodeEntity to = graphs.createNode(user, GraphNodeEntity.KIND_PERSON, "Kerámiakör");
        graphs.createEdge(user, from.getId(), to.getId(), GraphEdgeEntity.KIND_RELATES_TO, "0.800");
        embedded.reset();
        // the picture is read before the recall: by then an early start has already left
        doAnswer(call -> {
            underWay = embedded.started.await(on() ? 5_000 : 200, TimeUnit.MILLISECONDS);
            return call.callRealMethod();
        }).when(facts).turnPicture(any(), any(), any());
    }

    @Test
    void testTurn_shouldEmbedTheQuestionOnce_andStartEarlyOnlyWhenOn() {
        String prompt = ask(conversations.conversation(user), QUESTION);

        assertThat(embedded.texts).containsExactly(QUESTION);
        assertThat(underWay).isEqualTo(on());
        assertThat(prompt).contains("Boglárkával bögrét korongoztunk.");
        assertThat(prompt.contains("--RELATES_TO-->")).isEqualTo(!on());
    }

    @Test
    void testTurn_shouldNotStartEarly_whenTheQuestionLeansOnTheConversationOrNeedsNoMemory() {
        AiConversationEntity thread = conversations.conversation(user);
        messages.message(thread, "user", "Beszéljünk a kerámiakörről.");
        ask(thread, "És azzal mi lett?");
        assertThat(underWay).isFalse();
        assertThat(embedded.texts).as("only the rewritten question").hasSize(1).doesNotContain("És azzal mi lett?");

        embedded.reset();
        ask(conversations.conversation(user), "Köszönöm!");
        assertThat(embedded.texts).isEmpty();
    }

    @Test
    void testTurn_shouldStillAnswerFromTheOtherSearches_whenTheEmbeddingFails() {
        embedded.broken = true;

        assertThat(ask(conversations.conversation(user), QUESTION + " Bögrét korongoztunk?"))
                .contains("Boglárkával bögrét korongoztunk.");
        assertThat(embedded.texts).hasSize(1);
    }

    private String ask(AiConversationEntity conversation, String question) {
        var turn = chat.prepareTurn(user, conversation.getId(), SendMessageRequest.builder().content(question).build());
        return turn.systemPrompt() + turn.turnContext();
    }

    /** The fake provider, remembering what it was asked. */
    static class Recorder extends FakeEmbeddingAdapter {
        final List<String> texts = new CopyOnWriteArrayList<>();
        volatile boolean broken;
        volatile CountDownLatch started = new CountDownLatch(1);

        void reset() {
            texts.clear();
            broken = false;
            started = new CountDownLatch(1);
        }

        @Override
        public float[] embedQuery(String text) {
            texts.add(text);
            started.countDown();
            if (broken) {
                throw new IllegalArgumentException("provider down");
            }
            return super.embedQuery(text);
        }
    }

    @TestConfiguration
    static class Config {
        @Bean
        @Primary
        Recorder recordingEmbeddings() {
            return new Recorder();
        }
    }
}
