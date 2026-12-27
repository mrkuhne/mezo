package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.assertj.core.api.Assertions.within;

import io.mrkuhne.mezo.feature.companion.entity.MemoryEmbeddingEntity;
import io.mrkuhne.mezo.feature.companion.repository.MemoryEmbeddingRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.MemoryEmbeddingPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.UUID;

/**
 * V2.1 vector layer proof: the pgvector extension is live, the entity round-trips through
 * hibernate-vector and the (kind, ref) pair is unique (no embedding provider anywhere near these tests).
 */
@Transactional
class MemoryEmbeddingRepositoryIT extends AbstractIntegrationTest {

    private static final LocalDate DAY = LocalDate.of(2026, 6, 20);

    @Autowired private MemoryEmbeddingRepository memoryEmbeddingRepository;
    @Autowired private MemoryEmbeddingPopulator memoryEmbeddingPopulator;
    @Autowired private UserPopulator userPopulator;
    @Autowired private JdbcTemplate jdbcTemplate;

    @Test
    void testMigration_shouldHaveVectorExtension_whenChangelogApplied() {
        String version = jdbcTemplate.queryForObject(
            "select extversion from pg_extension where extname = 'vector'", String.class);
        assertThat(version).isNotBlank();
    }

    /** A filtered vector query must not silently lose rows: every pooled connection scans HNSW iteratively. */
    @Test
    void testConnection_shouldScanHnswIteratively_whenTakenFromThePool() {
        assertThat(jdbcTemplate.queryForObject("select current_setting('hnsw.iterative_scan')", String.class))
            .isEqualTo("strict_order");
    }

    @Test
    void testSave_shouldRoundTripVector_whenPersistedViaJpa() {
        UUID owner = userPopulator.createUser().getId();
        float[] vector = MemoryEmbeddingPopulator.blendVector(3, 7);

        MemoryEmbeddingEntity saved = memoryEmbeddingPopulator.embedding(
            owner, MemoryEmbeddingEntity.KIND_DAILY_SUMMARY, UUID.randomUUID(), "kemény leg-day volt", DAY, vector);

        MemoryEmbeddingEntity reloaded = memoryEmbeddingRepository.findById(saved.getId()).orElseThrow();
        assertThat(reloaded.getEmbedding()).hasSize(EmbeddingPort.DIMENSIONS);
        assertThat(reloaded.getEmbedding()[3]).isCloseTo(vector[3], within(1e-6f));
        assertThat(reloaded.getEmbedding()[7]).isCloseTo(vector[7], within(1e-6f));
        assertThat(reloaded.getOccurredOn()).isEqualTo(DAY);
    }

    @Test
    void testSave_shouldRejectDuplicate_whenSameKindAndRefId() {
        UUID owner = userPopulator.createUser().getId();
        UUID refId = UUID.randomUUID();
        memoryEmbeddingPopulator.embedding(owner, MemoryEmbeddingEntity.KIND_CHAT_TURN, refId, "első", DAY,
            MemoryEmbeddingPopulator.axisVector(0));

        assertThatThrownBy(() -> memoryEmbeddingPopulator.embedding(
                owner, MemoryEmbeddingEntity.KIND_CHAT_TURN, refId, "második", DAY,
                MemoryEmbeddingPopulator.axisVector(1)))
            .isInstanceOf(DataIntegrityViolationException.class);
    }
}
