package io.mrkuhne.mezo.feature.companion.service;

import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;

/**
 * Atlas 2.2 (mezo-r36n9.485.6): the pure decision table — one {@link MemoryAction} per extracted candidate from what
 * code found around it (exact keys, tombstones, lexical and vector neighbours) and what the relation call labelled.
 * No I/O, no model: the model's labels are inputs, the action is code's (Review Focus: code decides status).
 *
 * <p>Precedence: tombstone → exact live twin → exact pending twin → the extractor's validated replacement (its label
 * may sharpen it) → a strong vector neighbour without a conflict cue → the best-scored labelled ambiguous neighbour →
 * a failed relation call over an ambiguous neighbour → CREATE.
 */
public final class MemoryDecisionEngine {

    /** Lexical stem overlap from which a neighbour is ambiguous even without a vector. */
    public static final double LEXICAL_AMBIGUOUS = 0.5;

    private MemoryDecisionEngine() {
    }

    /**
     * One neighbour of a candidate. {@code cosine} is NaN when no vector was available (embedding outage);
     * {@code conflictCue} marks a pair whose numbers or negation differ — a strong vector then proves nothing.
     */
    public record Neighbour(Kind kind, UUID id, String category, double cosine, double lexical, boolean conflictCue) {
        public enum Kind { LIVE, PENDING, BLOCKED }

        double score() {
            return Double.isNaN(cosine) ? lexical : Math.max(cosine, lexical);
        }
    }

    /**
     * What code knows about one candidate. {@code tombstone}: how it matched a forget / rejection veto ("exact",
     * "vector"), or null; {@code exactLiveFactId} / {@code exactPendingId}: a same-text twin; {@code replacesFactId}:
     * the extractor's validated 1.2 replacement; {@code labels}: the relation call's answer per neighbour id;
     * {@code relationFailed}: the call was needed and failed.
     */
    public record Input(String category, String tombstone, UUID exactLiveFactId, UUID exactPendingId,
                        UUID replacesFactId, List<Neighbour> neighbours, Map<UUID, FactRelation> labels,
                        boolean relationFailed) {
    }

    /** The action, its target (a live fact or a pending proposal) and a short code reason — never user text. */
    public record Decision(MemoryAction action, UUID targetFactId, UUID targetCandidateId, String reason) {
    }

    /** Whether the relation call should label this pair: the band between the thresholds, or a cued strong pair. */
    public static boolean ambiguous(Neighbour n, double same, double ambiguous) {
        if (n.kind() == Neighbour.Kind.BLOCKED) {
            return false; // a veto-like entry only guards novelty — it is never a target, never sent to the judge
        }
        boolean vector = !Double.isNaN(n.cosine());
        if (vector && n.cosine() >= same) {
            return n.conflictCue();
        }
        return (vector && n.cosine() >= ambiguous) || n.lexical() >= LEXICAL_AMBIGUOUS;
    }

    public static Decision decide(Input in, double same, double ambiguous) {
        if (in.tombstone() != null) {
            return new Decision(MemoryAction.IGNORE, null, null, "tombstone:" + in.tombstone());
        }
        if (in.exactLiveFactId() != null) {
            return new Decision(MemoryAction.REINFORCE, in.exactLiveFactId(), null, "exact:live");
        }
        if (in.exactPendingId() != null) {
            return new Decision(MemoryAction.MERGE, null, in.exactPendingId(), "exact:pending");
        }
        Map<UUID, FactRelation> labels = in.labels() == null ? Map.of() : in.labels();
        if (in.replacesFactId() != null) {
            return replacement(in.replacesFactId(), labels.get(in.replacesFactId()));
        }
        List<Neighbour> ranked = in.neighbours().stream()
                .filter(n -> n.kind() != Neighbour.Kind.BLOCKED)
                .sorted(Comparator.comparingDouble(Neighbour::score).reversed()).toList();
        for (Neighbour n : ranked) {
            if (!Double.isNaN(n.cosine()) && n.cosine() >= same && !n.conflictCue()) {
                String reason = "vector:" + fmt(n.cosine());
                if (n.kind() == Neighbour.Kind.PENDING) {
                    return new Decision(MemoryAction.MERGE, null, n.id(), reason);
                }
                if (n.category().equals(in.category())) {
                    return new Decision(MemoryAction.REINFORCE, n.id(), null, reason);
                }
            }
        }
        boolean anyAmbiguous = false;
        for (Neighbour n : ranked) {
            if (!ambiguous(n, same, ambiguous)) {
                continue;
            }
            anyAmbiguous = true;
            FactRelation label = labels.get(n.id());
            if (label == null || label == FactRelation.COEXISTS) {
                continue;
            }
            String reason = evidence(n) + "+label:" + label.name();
            if (n.kind() == Neighbour.Kind.PENDING) {
                if (label == FactRelation.SAME) {
                    // B5: a pair whose numbers / negation differ is not "the same" however the judge answers —
                    // merging would silently drop the changed value, so the owner decides
                    return n.conflictCue()
                            ? new Decision(MemoryAction.REQUEST_CONFIRMATION, null, null, reason)
                            : new Decision(MemoryAction.MERGE, null, n.id(), reason);
                }
                continue; // only "the same" joins a pending proposal; anything else stands on its own
            }
            // the 1.2 rule, for every action on a live fact: code acts only on a fact of the candidate's own category —
            // a cross-category label (the model says "the same" / "a correction" of a fact filed elsewhere) is asked
            MemoryAction action = !java.util.Objects.equals(n.category(), in.category())
                    ? MemoryAction.REQUEST_CONFIRMATION : switch (label) {
                        case SAME -> n.conflictCue() ? MemoryAction.REQUEST_CONFIRMATION : MemoryAction.REINFORCE;
                        case REFINEMENT -> MemoryAction.REFINE;
                        case CORRECTION -> MemoryAction.CORRECT;
                        case ENDS -> MemoryAction.ARCHIVE;
                        case TEMPORAL_CHANGE -> MemoryAction.SUPERSEDE;
                        default -> MemoryAction.REQUEST_CONFIRMATION;
                    };
            // a same-category "same but the value differs" keeps its target, so the proposal can show the fact it is
            // about; the other confirmations (cross-category, ambiguous) carry none, as before
            boolean related = label == FactRelation.SAME && action == MemoryAction.REQUEST_CONFIRMATION
                    && java.util.Objects.equals(n.category(), in.category());
            return new Decision(action, action == MemoryAction.REQUEST_CONFIRMATION && !related ? null : n.id(), null,
                    reason);
        }
        if (anyAmbiguous && in.relationFailed()) {
            return new Decision(MemoryAction.REQUEST_CONFIRMATION, null, null, "relation:failed");
        }
        return new Decision(MemoryAction.CREATE, null, null, anyAmbiguous ? "coexists" : "new");
    }

    /** The extractor proposed (and code validated) a replacement: a change, unless the label says otherwise. */
    private static Decision replacement(UUID target, FactRelation label) {
        MemoryAction action = label == null ? MemoryAction.SUPERSEDE : switch (label) {
            case CORRECTION -> MemoryAction.CORRECT;
            case REFINEMENT -> MemoryAction.REFINE;
            case ENDS -> MemoryAction.ARCHIVE;
            case SAME -> MemoryAction.REQUEST_CONFIRMATION; // B5: the extractor saw a change; the owner decides
            default -> MemoryAction.SUPERSEDE;
        };
        return new Decision(action, target, null, "extractor:replaces" + (label == null ? "" : "+label:" + label.name()));
    }

    private static String evidence(Neighbour n) {
        return !Double.isNaN(n.cosine()) && n.cosine() >= n.lexical()
                ? "vector:" + fmt(n.cosine()) : "lexical:" + fmt(n.lexical());
    }

    private static String fmt(double value) {
        return String.format(Locale.ROOT, "%.2f", value);
    }
}
