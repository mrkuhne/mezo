package io.mrkuhne.mezo.feature.companion.service;

/**
 * Atlas 2.2 (mezo-r36n9.485.6): what the decision engine does with one extracted candidate. Code decides it
 * ({@link MemoryDecisionEngine}); the model only labels the relation to a neighbour. DELETE is not here — it stays the
 * owner's forget.
 */
public enum MemoryAction {
    /** Tombstoned (forgotten or rejected), or not the user's: nothing is written. */
    IGNORE,
    /** The same as a live fact: one more reinforcement, no new row. */
    REINFORCE,
    /** The same as a pending proposal: its support count grows, no duplicate proposal. */
    MERGE,
    /** A new fact: a plain proposal. */
    CREATE,
    /** A change over time of a live fact: a proposal whose acceptance supersedes it (the 1.2 path). */
    SUPERSEDE,
    /** The live fact was never true: a proposal whose acceptance rewrites it in place. */
    CORRECT,
    /** The live fact gets more precise: a proposal whose acceptance rewrites it in place („pontosítás”). */
    REFINE,
    /** The live fact ended without a successor: a proposal whose acceptance closes its validity. */
    ARCHIVE,
    /** The model could not tell (or the relation call failed): a plain proposal, never auto-learned. */
    REQUEST_CONFIRMATION;

    /** Whether the action writes a {@code learned_fact} proposal (stored as its {@code decision}). */
    public boolean proposes() {
        return this != IGNORE && this != REINFORCE && this != MERGE;
    }
}
