package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.repository.MemoryForgetVetoRepository;
import java.time.Instant;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * Atlas 1.4 (mezo-r36n9.485.4, switch {@code tool-parity}; the 1.3 review's finding 6): the history replay carries
 * each earlier turn's stored tool results, and a result read before a forget may quote what was forgotten. This is
 * the cut: rows older than the owner's newest forget replay without their tool evidence (the model can read again,
 * and a fresh read applies today's visibility). Off: null — every row keeps its evidence.
 */
@Component
@RequiredArgsConstructor
public class ToolEvidenceCutoff {

    private final AtlasMemoryProperties atlas;
    private final MemoryForgetVetoRepository vetoRepository;

    public Instant forOwner(UUID userId) {
        if (!atlas.toolParity()) {
            return null;
        }
        // a static aggregate over two indexed owner columns; not swallowed — inside the turn's transaction a failed
        // statement aborts the transaction anyway (bd memory optional-db-reads-inside-a-turn-tx-use-jdbc-savepoint)
        return vetoRepository.newestForgetAt(userId);
    }
}
