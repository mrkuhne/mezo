package io.mrkuhne.mezo.feature.proactive;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.proactive.service.FeedGenerationService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import java.time.LocalDate;
import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * mezo-r36n9.485.51: the message generator itself marks what it reads as started by Atlas, so a memory tool it uses recalls
 * in the background. {@code LlmCallContextTaggingIT} covers the tools; this pins the marker, which the similar-days tool
 * also needs for its sensitivity limit.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.feature.contextual-feed.enabled=true")
class StartedByAtlasRecallIT extends AbstractIntegrationTest {

    private static final String QUESTION = "Mi történt Boglárkával a parton?";

    @Autowired private FeedGenerationService generator;
    @Autowired private DatabasePopulator users;
    @Autowired private LabelledEmbeddings embeddings;

    @Test
    void testGenerate_shouldRecallInTheBackground_whenTheMessageLooksForSimilarDays() {
        var user = users.populateUser("started-by-atlas@test.local");

        var message = generator.generate(user, LocalDate.now(), "weight",
                "[fake-tool:find_similar_past_days {\"description\":\"" + QUESTION + "\"}]");

        assertThat(message).isNotNull();
        assertThat(message.trace().toolCalls().calls()).extracting(c -> c.name()).containsExactly("find_similar_past_days");
        assertThat(embeddings.operationsOf(QUESTION)).containsExactly("recall_embed_background");
    }

    /**
     * Notes under which operation each question was embedded, as the real adapter would log it. Exact text only: the
     * generator also recalls on its own, with the whole prompt as the question.
     */
    static class LabelledEmbeddings implements EmbeddingPort {

        private record Embedded(String text, String operation) {
        }

        private final LlmCallContextHolder context;
        private final List<Embedded> embedded = new CopyOnWriteArrayList<>();

        LabelledEmbeddings(LlmCallContextHolder context) {
            this.context = context;
        }

        List<String> operationsOf(String text) {
            return embedded.stream().filter(e -> e.text().equals(text)).map(Embedded::operation).toList();
        }

        @Override
        public List<float[]> embedDocuments(List<String> texts) {
            return texts.stream().map(text -> unitVector()).toList();
        }

        @Override
        public float[] embedQuery(String text) {
            embedded.add(new Embedded(text, context.get().operation()));
            return unitVector();
        }

        private static float[] unitVector() {
            float[] vector = new float[EmbeddingPort.DIMENSIONS];
            vector[0] = 1f;
            return vector;
        }
    }

    @TestConfiguration
    static class LabelledEmbeddingsConfiguration {

        @Bean
        @Primary
        LabelledEmbeddings labelledEmbeddings(LlmCallContextHolder context) {
            return new LabelledEmbeddings(context);
        }
    }
}
