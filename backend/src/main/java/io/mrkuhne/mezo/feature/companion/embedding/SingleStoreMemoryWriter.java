package io.mrkuhne.mezo.feature.companion.embedding;

import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryProvenanceEnvelope;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryItemRepository;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryItemRepository.SourceContent;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryProjectionEvent;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryProjectionWriter;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryProjectionWriter.ProjectionCommand;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Component;

/**
 * Atlas 5.2b (mezo-r36n9.485.39): the write path of {@code mezo.companion.atlas.single-store}. A source goes
 * straight to {@code memory_item} + {@code memory_vector}; no {@code memory_embedding} row is read or written here.
 *
 * <p>It only hands the source to the projection ({@link MemoryProjectionEvent}), the same after-commit step the
 * two-store path has always ended with, so what is stored and how it is found does not change with the switch. The
 * projection keys on {@code (source_kind, source_id, chunk_index)} and the content hash: an unchanged source is not
 * embedded again, an edited one is re-embedded in place, a deleted one is revived by its next write, and a source the
 * owner asked to forget stays suppressed. One embedding call per chunk that changed, none otherwise.
 *
 * <p>Every method must be called inside the caller's transaction ({@link MemoryEmbeddingWriter}'s methods are
 * transactional): the hand-off happens when that transaction commits, never before the source row is durable.
 *
 * <p>A write that fails after the commit (provider outage, a lost race between two saves of one new source) is
 * logged by the projection listener and repaired by the nightly passes that already look at {@code memory_item}:
 * {@code MemorySourceRepairService} for the kinds it lists (every one but the character reply),
 * {@link MemoryEmbeddingWriter#findUnembeddedTurnIds} for turns, {@link NoteEmbeddingCatchUp} for the note kinds (the
 * character reply among them), and the hourly health check reports a turn or summary that stayed without a memory.
 * Two saves of one new source are put in order by {@code MemoryItemRepository.lockSource} in the projection.
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
class SingleStoreMemoryWriter {

    private static final String DAILY_SUMMARY = "daily_summary";

    private final MemoryItemRepository items;
    private final MemoryProjectionWriter projection;
    private final ApplicationEventPublisher events;

    /** First write, edit or revive of one source. */
    void write(UUID owner, String kind, UUID sourceId, String content, LocalDate occurredOn) {
        events.publishEvent(new MemoryProjectionEvent.Upsert(command(owner, kind, sourceId, content, occurredOn), null));
    }

    /**
     * {@link #write}, but only when it would change something.
     *
     * @return true iff the source was handed on, which is when an embedding call is spent
     */
    boolean sync(UUID owner, String kind, UUID sourceId, String content, LocalDate occurredOn) {
        ProjectionCommand command = command(owner, kind, sourceId, content, occurredOn);
        if (!projection.needsWrite(command)) {
            return false;
        }
        events.publishEvent(new MemoryProjectionEvent.Upsert(command, null));
        return true;
    }

    /** The source is gone: it must stop being recallable. Nothing to do when it was never written. */
    void delete(String kind, UUID sourceId) {
        for (UUID owner : items.findOwnersOfSource(kind, sourceId)) {
            events.publishEvent(new MemoryProjectionEvent.Suppress(owner, kind, sourceId));
        }
    }

    /** Replace-by-day: a regenerated summary is a new row for the same date, and a day carries one summary. */
    void replaceDailySummary(UUID owner, UUID summaryId, String narrative, LocalDate day) {
        retireDailySummaries(owner, day, summaryId);
        write(owner, DAILY_SUMMARY, summaryId, narrative, day);
    }

    /** Suppresses every active summary of the day, except {@code keep} (null: all of them). */
    void retireDailySummaries(UUID owner, LocalDate day, UUID keep) {
        for (UUID summaryId : items.findActiveSourceIdsOn(owner, DAILY_SUMMARY, day)) {
            if (!summaryId.equals(keep)) {
                events.publishEvent(new MemoryProjectionEvent.Suppress(
                        owner, DAILY_SUMMARY, summaryId));
            }
        }
    }

    /** Any state counts: a forgotten or deleted source was written, it is not missing. */
    boolean everWritten(UUID owner, String kind, UUID sourceId) {
        return items.sourceEverWritten(owner, kind, sourceId);
    }

    /** Source id to the first chunk of what is stored and active: the note sweep's cheap "did it change" map. */
    Map<UUID, String> firstChunks(UUID owner, String kind) {
        return items.findActiveFirstChunks(owner, kind).stream()
                .collect(Collectors.toMap(SourceContent::getSourceId, SourceContent::getContent));
    }

    private static ProjectionCommand command(UUID owner, String kind, UUID sourceId, String content,
            LocalDate occurredOn) {
        return new ProjectionCommand(owner, kind, sourceId, null, content, occurredOn, List.of(), List.of(), 0.5,
                MemoryProvenanceEnvelope.empty());
    }
}
