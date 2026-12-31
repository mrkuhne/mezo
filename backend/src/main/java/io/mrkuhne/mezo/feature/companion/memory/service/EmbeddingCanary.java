package io.mrkuhne.mezo.feature.companion.memory.service;

import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.companion.memory.config.MemoryPlatformProperties;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryHealthSignalQuery;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.concurrent.TimeUnit;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Service;

/**
 * Atlas 5.1 (mezo-r36n9.485.16): the canary of the memory health check. With a few questions a day, „no embedding
 * failed” says nothing — on 2026-10-21 every call failed for three weeks and no row showed it, because a failed write
 * leaves no row. So each check sends one real embedding of a fixed neutral sentence through the production provider
 * and asks the vector index one nearest-neighbour question with it.
 *
 * <p>It writes nothing: no memory, no vector, no retrieval run. The only trace is the provider call in
 * {@code llm_log_history} under its own feature, so the timings of real questions stay theirs alone. It never throws.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class EmbeddingCanary {

    /** What the provider sees. Never anything personal. */
    public static final String SENTENCE = "Atlas memória próba";

    private static final LlmCallContext CALL_CONTEXT =
            LlmCallContext.of(AiFeature.MEMORY_HEALTH);

    /** Returns at most one id; the answer is not looked at, only that the index path answers. */
    private static final String NEAREST = """
        select v.id from memory_vector v
        where v.is_deleted = false and v.status = 'ready' and v.embedding_version = :version
        order by v.embedding <=> cast(:q as vector) limit 1
        """;

    private final EmbeddingPort embeddingPort;
    private final LlmCallContextHolder llmCallContextHolder;
    private final MemoryPlatformProperties platform;
    private final NamedParameterJdbcTemplate jdbc;

    public Result probe() {
        long started = System.nanoTime();
        try {
            float[] vector = llmCallContextHolder.runWith(CALL_CONTEXT, () -> embeddingPort.embedQuery(SENTENCE));
            if (vector == null || vector.length != EmbeddingPort.DIMENSIONS) {
                log.warn("Memory health canary: the embedding has {} dimensions, {} expected",
                        vector == null ? 0 : vector.length, EmbeddingPort.DIMENSIONS);
                return new Result(false, elapsedMs(started));
            }
            jdbc.queryForList(NEAREST, new MapSqlParameterSource()
                    .addValue("version", platform.servingEmbeddingVersion())
                    .addValue("q", literal(vector)), java.util.UUID.class);
            return new Result(true, elapsedMs(started));
        } catch (RuntimeException e) {
            log.warn("Memory health canary failed ({})", e.getClass().getSimpleName());
            return new Result(false, elapsedMs(started));
        }
    }

    private static int elapsedMs(long started) {
        return (int) TimeUnit.NANOSECONDS.toMillis(System.nanoTime() - started);
    }

    private static String literal(float[] vector) {
        StringBuilder literal = new StringBuilder("[");
        for (int i = 0; i < vector.length; i++) {
            if (i > 0) {
                literal.append(',');
            }
            literal.append(vector[i]);
        }
        return literal.append(']').toString();
    }

    /** {@code ok}: the provider answered with a vector of the right size and the index answered the query. */
    public record Result(boolean ok, int millis) {
    }
}
