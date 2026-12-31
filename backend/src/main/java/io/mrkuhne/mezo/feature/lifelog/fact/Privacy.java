package io.mrkuhne.mezo.feature.lifelog.fact;

/** Who may read a kind of fact (mezo-r36n9.585, spec §5.2). */
public enum Privacy {
    /** Everyday data: every feature reads it. */
    NORMAL,
    /** The owner's own words about himself: chat and reflective texts read it, planning helpers do not. */
    INTIMATE,
    /** Money and mail: out of every profile, their own features read them. */
    PRIVATE
}
