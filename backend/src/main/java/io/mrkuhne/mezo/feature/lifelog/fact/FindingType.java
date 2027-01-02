package io.mrkuhne.mezo.feature.lifelog.fact;

import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/**
 * What Atlas itself concluded or wrote, for its other features to know (mezo-r36n9.585, spec §5.3). None of it is
 * evidence: what counts and learns reads {@link LifeFact}s only, so two features can never confirm each other.
 */
public enum FindingType {
    PATTERN("összefüggés", 365, Privacy.NORMAL, false, "pattern", "pattern_event"),
    /** The same rows before they are decided. */
    HYPOTHESIS("sejtés, amit figyelsz", 60, Privacy.INTIMATE, false),
    EFFECT("együttjárás", 365, Privacy.NORMAL, false, "effect_link"),
    CLAIM("jellemző", 365, Privacy.INTIMATE, false, "character_claim", "character_claim_revision"),
    OBSERVATION("szakértői megfigyelés", 7, Privacy.INTIMATE, false, "character_observation"),
    SIGNAL("jelzés", 2, Privacy.NORMAL, false, "companion_flag_log"),
    EXPERIMENT("kísérlet", 30, Privacy.NORMAL, false, "experiment"),
    PREDICTION("jóslat", 14, Privacy.NORMAL, false, "prediction"),

    // ---- texts he has read
    DAY_BRIEF("eligazítás", 0, Privacy.NORMAL, true, "boop_brief"),
    DAY_REVIEW("nap értékelése", 1, Privacy.NORMAL, true, "day_review"),
    WEEKLY_REVIEW("heti értékelés", 7, Privacy.NORMAL, true, "weekly_review"),
    MESSAGE("üzenet", 0, Privacy.NORMAL, true, "companion_message");

    private final String label;
    private final int daysBack;
    private final Privacy privacy;
    private final boolean said;
    private final Set<String> tables;

    FindingType(String label, int daysBack, Privacy privacy, boolean said, String... tables) {
        this.label = label;
        this.daysBack = daysBack;
        this.privacy = privacy;
        this.said = said;
        this.tables = java.util.Collections.unmodifiableSet(new LinkedHashSet<>(List.of(tables)));
    }

    /** What a prompt calls it. */
    public String label() {
        return label;
    }

    /** How long one stays worth telling: a pattern holds until it falls, a message only today. */
    public int daysBack() {
        return daysBack;
    }

    public Privacy privacy() {
        return privacy;
    }

    /** A text he has read, not to be told again; the rest are conclusions. */
    public boolean said() {
        return said;
    }

    public Set<String> tables() {
        return tables;
    }
}
