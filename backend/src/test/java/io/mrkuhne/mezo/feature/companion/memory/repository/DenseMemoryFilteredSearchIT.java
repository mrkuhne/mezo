package io.mrkuhne.mezo.feature.companion.memory.repository;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.memory.config.AtlasSwitches;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryItemEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

/**
 * mezo-r36n9.485.44: a filtered search over the HNSW index still returns {@code k} rows when more rows than the index's
 * search frontier ({@code hnsw.ef_search}, 40 by default) lie closer but belong to another owner or another
 * embedding version. Without {@code hnsw.iterative_scan} (set on every pooled connection) it silently returns fewer; the
 * test proves it bites by turning the setting off.
 */
@Transactional
@ActiveProfiles("companion-fake")
class DenseMemoryFilteredSearchIT extends AbstractIntegrationTest {

    private static final String VERSION = "gemini-embedding-001-768-v1";
    private static final LocalDate DAY = LocalDate.of(2026, 9, 4);

    @Autowired private NamedParameterJdbcTemplate jdbc;
    @Autowired private DatabasePopulator users;
    @Autowired private MemoryItemPopulator memories;

    @Test
    void testNearest_shouldReturnKRows_whenMoreCloserRowsThanTheFrontierAreFilteredOut() {
        UUID owner = users.populateUser("dense-filter@test.local");
        UUID other = users.populateUser("dense-filter-other@test.local");
        for (int i = 0; i < 50; i++) {
            memory(other, VERSION, MemoryItemEntity.STATE_ACTIVE, i);
            memory(owner, "retired-embedding-v0", MemoryItemEntity.STATE_ACTIVE, i);
        }
        memory(owner, VERSION, MemoryItemEntity.STATE_SUPPRESSED, 499);
        for (int i = 0; i < 5; i++) {
            memory(owner, VERSION, MemoryItemEntity.STATE_ACTIVE, 500 + i);
        }
        jdbc.getJdbcTemplate().execute("analyze memory_vector");
        assertThat(new DenseMemoryQuery(jdbc, AtlasSwitches.only()).nearest(owner, literal(0), VERSION, DAY, null, 5, null))
                .hasSize(5);
        assertThat(new DenseMemoryQuery(jdbc, AtlasSwitches.only("fast-recall"))
                .nearest(owner, literal(0), VERSION, DAY, null, 5, null)).hasSize(5);

        // On a table this small the planner ranks the owner's rows without the vector index. The rest pins what the index
        // does with the same filter; the dropped indexes and settings are rolled back with the test.
        var db = jdbc.getJdbcTemplate();
        db.execute("drop index idx_memory_vector_created_by_version_status");
        db.execute("drop index idx_memory_vector_created_by_item_version");
        db.execute("set local enable_seqscan = off");
        db.execute("set local enable_sort = off");
        assertThat(String.join("\n", db.queryForList("explain " + filteredIndexSearch(owner), String.class)))
                .contains("idx_memory_vector_embedding_hnsw");

        assertThat(db.queryForList(filteredIndexSearch(owner))).as("the pool's setting scans on until k rows pass the filter")
                .hasSize(5);
        db.execute("set local hnsw.iterative_scan = off");
        assertThat(db.queryForList(filteredIndexSearch(owner))).as("without it the filtered search comes back short")
                .hasSizeLessThan(5);
    }

    private static String filteredIndexSearch(UUID owner) {
        return "select id from memory_vector where created_by = '" + owner + "' and embedding_version = '" + VERSION
                + "' and is_deleted = false and status = 'ready' and embedding is not null"
                + " order by embedding <=> cast('" + literal(0) + "' as vector) limit 5";
    }

    private void memory(UUID owner, String version, String state, int distance) {
        MemoryItemEntity item = memories.item(owner, "journal_entry", UUID.randomUUID(), "emlék " + distance, DAY);
        item.setState(state);
        memories.vector(item, version, vector(distance));
    }

    /** The further {@code distance}, the larger the angle to {@code vector(0)}. */
    private static float[] vector(int distance) {
        float[] v = new float[768];
        v[0] = 1f;
        v[1] = distance / 1000f;
        return v;
    }

    private static String literal(int distance) {
        return java.util.Arrays.toString(vector(distance)).replace(" ", "");
    }
}
