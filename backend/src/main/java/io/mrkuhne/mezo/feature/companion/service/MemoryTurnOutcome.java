package io.mrkuhne.mezo.feature.companion.service;

import java.util.Optional;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/**
 * Atlas 2.3 follow-up (mezo-r36n9.485.29): what one turn's fact extraction did, as counts — never any fact text. Kept
 * on the turn's {@code FACT_EXTRACTION} job ({@code payload.outcome}) and in one log line, so „jegyezd meg” that kept
 * nothing is no longer silent: the next reply can say so ({@link ChatMemoryBlocks#rememberFailedBlock}).
 *
 * <p>{@code extracted}: facts the model returned; {@code stored}: persisted without a proposal (auto / remember);
 * {@code proposed}: waiting for his yes; {@code known}: already known (exact twin, reinforcement, merge, ignore);
 * {@code dropped}: refused by the gate, a veto, a forgotten text, the person memory, the evidence rules or the cap.
 */
record MemoryTurnOutcome(int extracted, int stored, int proposed, int known, int dropped) {

    static final String KEY = "outcome";

    /** Whether the turn kept (or already had, or queued for his yes) anything at all. */
    boolean keptNothing() {
        return stored + proposed + known == 0;
    }

    String toJson() {
        return "{\"" + KEY + "\":{\"extracted\":" + extracted + ",\"stored\":" + stored + ",\"proposed\":" + proposed
                + ",\"known\":" + known + ",\"dropped\":" + dropped + "}}";
    }

    String describe() {
        return "extracted=" + extracted + " stored=" + stored + " proposed=" + proposed + " known=" + known
                + " dropped=" + dropped;
    }

    /** The outcome on a job's payload; empty when there is none (an older turn, a skipped job) or it is unreadable. */
    static Optional<MemoryTurnOutcome> read(ObjectMapper mapper, String payload) {
        if (payload == null || payload.isBlank()) {
            return Optional.empty();
        }
        try {
            JsonNode node = mapper.readTree(payload).path(KEY);
            if (!node.isObject()) {
                return Optional.empty();
            }
            return Optional.of(new MemoryTurnOutcome(node.path("extracted").asInt(0), node.path("stored").asInt(0),
                    node.path("proposed").asInt(0), node.path("known").asInt(0), node.path("dropped").asInt(0)));
        } catch (RuntimeException e) {
            return Optional.empty();
        }
    }

    /** The mutable count while one run decides; {@link #done()} when this run owns the outcome (it wrote, or refused). */
    static final class Tally {
        int extracted;
        int stored;
        int proposed;
        int known;
        int dropped;
        private boolean final_;

        /** A persisted candidate: stored (auto / remember) or proposed (waits for his yes). */
        void count(AutoLearnPolicy.Verdict verdict) {
            if (verdict == AutoLearnPolicy.Verdict.PROPOSE) {
                proposed++;
            } else {
                stored++;
            }
        }

        /** The turn was forgotten while the model ran: whatever the run had counted, nothing was kept. */
        void allDropped() {
            stored = 0;
            proposed = 0;
            known = 0;
            dropped = extracted;
        }

        MemoryTurnOutcome done() {
            final_ = true;
            return new MemoryTurnOutcome(extracted, stored, proposed, known, dropped);
        }

        boolean isFinal() {
            return final_;
        }

        MemoryTurnOutcome snapshot() {
            return new MemoryTurnOutcome(extracted, stored, proposed, known, dropped);
        }
    }
}
