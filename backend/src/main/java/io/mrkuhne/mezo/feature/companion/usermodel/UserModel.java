package io.mrkuhne.mezo.feature.companion.usermodel;

import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

/**
 * Atlas 3.1 (mezo-r36n9.485.9): the one picture of the user — typed lines, each naming the rows it came from. Derived
 * on every request from the canonical stores and never stored, so there is no copy to forget from and a rebuild is the
 * same call again.
 */
public record UserModel(List<Line> lines, int droppedDuplicates) {

    /** Where a line belongs in the picture. */
    public enum Section {
        /** A state with an end date that has not passed. */
        NOW,
        /** What the user said, wrote or answered. */
        SAID,
        /** What the companion observed in the data (patterns, weekly review) or inferred. */
        OBSERVED,
        /** Baseline data, the about-me text and the learned communication profile („Személyes háttér”). */
        PROFILE,
        /** The experts' dossier. */
        CHARACTER
    }

    /** Whose words a line is. */
    public enum Origin { SAID, WRITTEN, ANSWERED, OBSERVED, INFERRED, PROFILE }

    /** Where the line reaches the model. */
    public enum Placement {
        /** In the compact picture (the stable prompt prefix). */
        COMPACT,
        /** A fact outside the compact picture: reachable through the question's domain detail or recall. */
        RESERVE,
        /** Rendered by its own block (the personal background, the character dossier); here for dedupe and inspection. */
        OWN_BLOCK
    }

    /** One canonical row behind a line: {@code kind} = table or block name, {@code id} = its id as text. */
    public record SourceRef(String kind, String id) {
        public static final String FACT = "knowledge_fact";
    }

    /**
     * @param domain the fact's category (train, fuel, health, life) — null for non-fact lines
     * @param label the category as the prompt prints it — "" for non-fact lines
     * @param suffix the „(since · source)” part of a fact line — "" when there is none
     * @param factId the fact behind a fact line — null otherwise
     */
    public record Line(Section section, Origin origin, String domain, String label, String text, String suffix,
            List<SourceRef> sources, UUID factId, Placement placement) {

        /** The line exactly as a prompt block prints it. */
        public String rendered() {
            return "- " + (label.isEmpty() ? "" : "(" + label + ") ") + text + suffix + "\n";
        }
    }

    /** The fact lines of the compact picture, in prompt order. */
    public List<Line> compactFacts() {
        return lines.stream().filter(l -> l.factId() != null && l.placement() == Placement.COMPACT).toList();
    }

    /** Facts that did not fit the compact picture, strongest first. */
    public List<Line> reserve() {
        return lines.stream().filter(l -> l.placement() == Placement.RESERVE).toList();
    }

    public Set<UUID> compactFactIds() {
        return compactFacts().stream().map(Line::factId).collect(Collectors.toSet());
    }
}
