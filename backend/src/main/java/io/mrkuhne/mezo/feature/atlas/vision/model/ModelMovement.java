package io.mrkuhne.mezo.feature.atlas.vision.model;

import java.util.List;

/** The strict answer of the movement call: phases of the sampled frames and what is visible. No other field exists. */
public record ModelMovement(List<Phase> phases, List<Observation> observations) {

    /** A named stretch of the movement; indexes are zero-based into the sent frames. */
    public record Phase(String name, List<Integer> frameIndexes) {
    }

    /** One visible observation. */
    public record Observation(String phase, String text, String confidence) {
    }
}
