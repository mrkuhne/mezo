package io.mrkuhne.mezo.feature.companion.eval;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;

/** The ledger books embeddings on the OpenAI line, so the meter has to hand them out apart (mezo-r36n9.534). */
class ModelCompareMeterTest {

    @Test
    void await_shouldReturnTheEmbeddingCostApart_whenTheItemEmbedded() {
        JdbcTemplate jdbc = mock(JdbcTemplate.class);
        when(jdbc.queryForList(anyString(), org.mockito.ArgumentMatchers.<Object>any(),
            org.mockito.ArgumentMatchers.<Object>any())).thenAnswer(call -> {
                String sql = call.getArgument(0);
                return sql.contains("not like 'EMBED%'")
                    ? List.of(Map.<String, Object>of("cost_usd", new BigDecimal("0.02"), "served_model", "claude",
                        "status", "SUCCESS"))
                    : List.of(Map.<String, Object>of("cost_usd", new BigDecimal("0.000003")),
                        Map.<String, Object>of("cost_usd", new BigDecimal("0.000001")));
            });

        ModelCompareMeter.Usage usage =
            new ModelCompareMeter(jdbc).await(UUID.randomUUID(), Instant.now(), Duration.ofSeconds(5));

        assertThat(usage.costUsd()).isEqualByComparingTo("0.02");
        assertThat(usage.calls()).isEqualTo(1);
        assertThat(usage.embeddingCostUsd()).isEqualByComparingTo("0.000004");
    }
}
