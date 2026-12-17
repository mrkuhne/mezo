package io.mrkuhne.mezo.feature.companion.memory;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryRetrievalRunEntity;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryRetrievalRunRepository;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryRetrievalRetentionJob;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;

/** Atlas 1.3 (F07, {@code forget-v2}): retention is a cutoff over every owner's rows — an inactive account included. */
@TestPropertySource(properties = "mezo.companion.atlas.forget-v2=true")
class MemoryRetrievalRetentionForgetV2IT extends MemoryRetrievalRetentionIT {

    @Autowired private MemoryRetrievalRetentionJob job;
    @Autowired private UserPopulator users;
    @Autowired private MemoryItemPopulator memory;
    @Autowired private MemoryRetrievalRunRepository runs;
    @Autowired private JdbcTemplate jdbc;

    @Test
    void testRun_shouldExpireRuns_ofAnInactiveOwnerToo() {
        UUID owner = users.createUser().getId();
        jdbc.update("update app_user set onboarded_at = null where id = ?", owner); // outside the active fan-out
        MemoryRetrievalRunEntity expired = memory.run(owner, UUID.randomUUID());
        MemoryRetrievalRunEntity recent = memory.run(owner, UUID.randomUUID());
        jdbc.update("update memory_retrieval_run set created_at = ? where id = ?",
                Timestamp.from(Instant.now().minus(31, ChronoUnit.DAYS)), expired.getId());

        job.run();

        assertThat(runs.findById(expired.getId())).isEmpty();
        assertThat(runs.findById(recent.getId())).isPresent();
    }
}
