package io.mrkuhne.mezo.feature.companion.service.history;

import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.repository.FactRevisionQuery;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Atlas 3.3 (mezo-r36n9.485.11, switch {@code change-history}): what a fact said before — assembled, never stored as
 * one thing. Three sources: the fact's own revisions (an in-place correction, refinement or edit), the facts it
 * replaced or absorbed ({@code superseded_by}, walked back along the chain), and its validity end (a closed or
 * expired fact is itself history). Nothing here is ever "current": every version carries how it stopped being the
 * current one, and a reader must label it as earlier.
 *
 * <p>Forget holds on the read side too, whatever the cleanup already did: a soft-deleted fact is not in the chain,
 * and a version whose wording is a forgotten text is left out.
 */
@Service
@RequiredArgsConstructor
public class FactHistoryService {

    public static final String HOW_REPLACED = "replaced";
    public static final String HOW_MERGED = "merged";
    public static final String HOW_CLOSED = "closed";
    public static final String HOW_EXPIRED = "expired";

    /** Earlier versions returned per fact (newest first); older ones are dropped. */
    static final int MAX_VERSIONS = 12;
    /** How far back a replacement chain is walked. */
    static final int MAX_DEPTH = 6;

    private final AtlasMemoryProperties atlas;
    private final KnowledgeFactRepository factRepository;
    private final FactRevisionQuery revisionQuery;
    private final FactRevisions revisions;
    private final OwnerToday ownerToday;

    /**
     * One earlier version: the wording, since when and until when it stood (either may be unknown), how it stopped
     * being the current one ({@code replaced · corrected · refined · edited · merged}, and for an ended fact itself
     * {@code closed · expired}), and the fact row the wording belongs to.
     */
    public record Version(UUID factId, String text, LocalDate from, LocalDate until, String how) {}

    /**
     * A fact with its past: {@code ended} — its validity is over (it is history itself, never current);
     * {@code endedHow} — {@code closed} (the owner said it ended) or {@code expired} (it ran out), null while it
     * stands; {@code earlier} — the versions before the present wording, newest first.
     */
    public record History(boolean ended, String endedHow, List<Version> earlier) {
        public static final History NONE = new History(false, null, List.of());

        public History withEarlier(List<Version> kept) {
            return new History(ended, endedHow, kept);
        }
    }

    public boolean on() {
        return atlas.changeHistory();
    }

    /** The histories of {@code facts} (the owner's), keyed by fact id; empty while the switch is off. */
    @Transactional(readOnly = true)
    public Map<UUID, History> historiesOf(UUID userId, Collection<KnowledgeFactEntity> facts) {
        if (!on() || facts.isEmpty()) {
            return Map.of();
        }
        Index index = index(userId);
        Map<UUID, History> out = new HashMap<>();
        for (KnowledgeFactEntity fact : facts) {
            if (userId.equals(fact.getCreatedBy()) && !fact.isDeleted()) {
                out.put(fact.getId(), index.historyOf(fact));
            }
        }
        return out;
    }

    /** One fact's history; {@link History#NONE} while the switch is off or the fact is not the owner's. */
    @Transactional(readOnly = true)
    public History historyOf(UUID userId, KnowledgeFactEntity fact) {
        return historiesOf(userId, List.of(fact)).getOrDefault(fact.getId(), History.NONE);
    }

    /**
     * Everything the owner's facts have of a past, for the history tool: each fact (current or ended, never a
     * replaced one — those are versions of their successor) that is itself ended or has an earlier version. Empty
     * while the switch is off.
     */
    @Transactional(readOnly = true)
    public List<FactPast> pasts(UUID userId) {
        if (!on()) {
            return List.of();
        }
        Index index = index(userId);
        List<FactPast> out = new ArrayList<>();
        for (KnowledgeFactEntity fact : index.facts) {
            if (fact.getSupersededBy() != null) {
                continue;
            }
            History history = index.historyOf(fact);
            if (history.ended() || !history.earlier().isEmpty()) {
                out.add(new FactPast(fact, history));
            }
        }
        return out;
    }

    /** A fact that has a past (see {@link #pasts}). */
    public record FactPast(KnowledgeFactEntity fact, History history) {}

    private Index index(UUID userId) {
        List<KnowledgeFactEntity> facts =
                factRepository.findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(userId);
        Map<UUID, List<FactRevisionQuery.Revision>> revisionsByFact = revisionQuery.of(userId).stream()
                .collect(Collectors.groupingBy(FactRevisionQuery.Revision::factId));
        Map<UUID, List<KnowledgeFactEntity>> predecessors = facts.stream()
                .filter(f -> f.getSupersededBy() != null)
                .collect(Collectors.groupingBy(KnowledgeFactEntity::getSupersededBy));
        LocalDate today = ownerToday.today();
        // closed-versus-expired matters only for an ended fact: no ended fact, no read of the proposals
        Set<UUID> closed = revisionQuery.closedAmong(userId, facts.stream()
                .filter(f -> ended(f, today)).map(KnowledgeFactEntity::getId).toList());
        return new Index(facts, revisionsByFact, predecessors, closed, revisions.vetoKeys(userId), today,
                ownerToday.zone());
    }

    private static boolean ended(KnowledgeFactEntity fact, LocalDate today) {
        return fact.getSupersededBy() == null && fact.getValidTo() != null && fact.getValidTo().isBefore(today);
    }

    /** One owner's facts, revisions and forget keys, read once. */
    private record Index(List<KnowledgeFactEntity> facts, Map<UUID, List<FactRevisionQuery.Revision>> revisionsByFact,
                         Map<UUID, List<KnowledgeFactEntity>> predecessors, Set<UUID> closed, Set<String> vetoKeys,
                         LocalDate today, ZoneId zone) {

        History historyOf(KnowledgeFactEntity fact) {
            boolean ended = ended(fact, today);
            String endedHow = !ended ? null : closed.contains(fact.getId()) ? HOW_CLOSED : HOW_EXPIRED;
            List<Version> earlier = new ArrayList<>();
            collect(fact, 0, new HashSet<>(), earlier);
            String present = key(fact.getFactText());
            Set<String> seen = new HashSet<>();
            List<Version> kept = earlier.stream()
                    .filter(v -> v.text() != null && !v.text().isBlank())
                    .filter(v -> !vetoKeys.contains(key(v.text())))   // a forgotten text is nobody's earlier wording
                    .filter(v -> !key(v.text()).equals(present))      // a duplicate of what it says now is no change
                    .sorted(Comparator.comparing(Version::until, Comparator.nullsLast(Comparator.reverseOrder())))
                    .filter(v -> seen.add(key(v.text())))
                    .limit(MAX_VERSIONS)
                    .toList();
            return new History(ended, endedHow, kept);
        }

        private void collect(KnowledgeFactEntity fact, int depth, Set<UUID> visited, List<Version> out) {
            if (depth > MAX_DEPTH || !visited.add(fact.getId())) {
                return;
            }
            List<FactRevisionQuery.Revision> own = revisionsByFact.getOrDefault(fact.getId(), List.of());
            // newest first: the sort by day is stable, so two rewrites of one day keep this order
            for (int i = own.size() - 1; i >= 0; i--) {
                FactRevisionQuery.Revision revision = own.get(i);
                LocalDate until = day(revision.changedAt());
                LocalDate from = later(i > 0 ? day(own.get(i - 1).changedAt()) : null, revision.validFromBefore());
                if (from == null) {
                    from = startOf(fact);
                }
                out.add(new Version(fact.getId(), revision.textBefore(), ordered(from, until), until, revision.kind()));
            }
            for (KnowledgeFactEntity old : predecessors.getOrDefault(fact.getId(), List.of())) {
                if (!KnowledgeFactEntity.MUTED_SUPERSEDED.equals(old.getMutedReason())
                        && !KnowledgeFactEntity.MUTED_MERGED.equals(old.getMutedReason())) {
                    continue; // re-muted by the owner or refuted since: not something that "was true earlier"
                }
                LocalDate until = old.getValidTo() != null ? old.getValidTo() : day(old.getMutedAt());
                String how = KnowledgeFactEntity.MUTED_MERGED.equals(old.getMutedReason()) ? HOW_MERGED : HOW_REPLACED;
                out.add(new Version(old.getId(), old.getFactText(), ordered(startOf(old), until), until, how));
                collect(old, depth + 1, visited, out);
            }
        }

        /** The later start: a revision taken over from a forgotten predecessor must not stretch the next one back. */
        private static LocalDate later(LocalDate a, LocalDate b) {
            return a == null ? b : b == null || a.isAfter(b) ? a : b;
        }

        private LocalDate startOf(KnowledgeFactEntity fact) {
            return fact.getValidFrom() != null ? fact.getValidFrom() : day(fact.getCreatedAt());
        }

        private LocalDate day(Instant instant) {
            return instant == null ? null : LocalDate.ofInstant(instant, zone);
        }

        /** A start after the end says nothing true: unknown instead. */
        private static LocalDate ordered(LocalDate from, LocalDate until) {
            return from != null && until != null && from.isAfter(until) ? null : from;
        }

        private static String key(String text) {
            return text == null ? "" : MemoryForgetVetoEntity.factTextVetoKey(text);
        }
    }
}
