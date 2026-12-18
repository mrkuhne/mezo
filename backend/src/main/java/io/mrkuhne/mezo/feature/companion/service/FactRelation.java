package io.mrkuhne.mezo.feature.companion.service;

import java.util.Locale;

/**
 * Atlas 2.2 (mezo-r36n9.485.6): the relation-call label of a (new candidate, existing fact) pair — the model's
 * proposal only; {@link MemoryDecisionEngine} maps it to an action. {@code ENDS} is the plan's ARCHIVE case (an end
 * without a successor) made explicit as its own label.
 */
public enum FactRelation {
    SAME, REFINEMENT, TEMPORAL_CHANGE, CORRECTION, ENDS, COEXISTS, AMBIGUOUS;

    /** An unknown or missing label is AMBIGUOUS — the safe answer (a proposal the owner decides). */
    public static FactRelation parse(String label) {
        if (label == null) {
            return AMBIGUOUS;
        }
        try {
            return valueOf(label.trim().toUpperCase(Locale.ROOT).replace(' ', '_').replace('-', '_'));
        } catch (IllegalArgumentException e) {
            return AMBIGUOUS;
        }
    }
}
