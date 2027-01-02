package io.mrkuhne.mezo.feature.lifelog.fact;

/** How sure Atlas is of something it concluded; always told with it (mezo-r36n9.585, spec §5.3). */
public enum Certainty {
    /** The owner said yes to it, or it came true. */
    CONFIRMED("megerősített"),
    LIKELY("valószínű"),
    /** Not decided yet. */
    OPEN("még nyitott"),
    /** It did not come true. */
    REFUTED("nem jött be"),
    /** A plain calculation on the facts. */
    COMPUTED("számolt"),
    /** A text, not a claim: there is nothing to be sure of. */
    TOLD("");

    private final String label;

    Certainty(String label) {
        this.label = label;
    }

    public String label() {
        return label;
    }
}
