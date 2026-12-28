package io.mrkuhne.mezo.feature.companion.memory.service;

import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.memory.config.MemoryPlatformProperties;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryProvenanceEnvelope;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemorySourceRepairQuery;
import io.mrkuhne.mezo.feature.companion.repository.ContextManifestRepository;
import io.mrkuhne.mezo.feature.companion.repository.ForgetPropagationQuery;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

/** Each source repairs in its own transaction; failures retry on the next bounded nightly sweep. */
@Slf4j
@Service
@RequiredArgsConstructor
public class MemorySourceRepairService {
    private final MemorySourceRepairQuery query;
    private final MemoryProjectionWriter writer;
    private final MemoryPlatformProperties properties;
    private final ContextManifestRepository contextManifests;
    private final ForgetPropagationQuery forgetQuery;
    private final AtlasMemoryProperties atlas;

    public int repair(UUID owner, LocalDate through, int budget) {
        suppressOrphans(owner, budget);
        try {
            // Atlas 4.1: an answer that was being written during a forget can store the forgotten id after it
            contextManifests.removeGone(owner);
        } catch (RuntimeException failure) {
            log.warn("Context manifest repair failed for user {}", owner, failure);
        }
        if (atlas.singleStore()) {
            try {
                // Atlas 5.3: a legacy row a forget did not reach (its own step failed) must not wait for the table's end
                forgetQuery.dropLegacyRowsOfSuppressedSources(owner);
            } catch (RuntimeException failure) {
                log.warn("Legacy row cleanup failed for user {}", owner, failure);
            }
        }
        int repaired = 0;
        for (var source : query.changed(owner, through, properties.servingEmbeddingVersion(), budget)) {
            try {
                writer.upsert(new MemoryProjectionWriter.ProjectionCommand(owner, source.kind(), source.id(),
                        null, source.content(), source.date(), List.of(), List.of(), 0.5,
                        MemoryProvenanceEnvelope.empty()), null);
                repaired++;
            } catch (RuntimeException failure) {
                log.warn("Canonical source repair failed for {} {}", source.kind(), source.id(), failure);
            }
        }
        return repaired;
    }

    /** The orphan half of the nightly repair: every active item whose source is gone or forgotten is suppressed (its
     *  vectors removed). Atlas 1.3 (forget-v2) runs it right after a forget, so "suppressed" is not a night away. */
    public int suppressOrphans(UUID owner, int budget) {
        int suppressed = 0;
        for (var source : query.orphaned(owner, budget)) {
            try {
                writer.suppress(owner, source.kind(), source.id());
                suppressed++;
            } catch (RuntimeException failure) {
                log.warn("Canonical source suppression failed for {} {}", source.kind(), source.id(), failure);
            }
        }
        return suppressed;
    }
}
