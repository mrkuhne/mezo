package io.mrkuhne.mezo.feature.credit.entity;

/** mezo-r36n9.458: the three tiers (spec §4.1). Declaration order is rank order. */
public enum Tier {
    FREE, PLUS, PRO;

    public boolean above(Tier other) {
        return ordinal() > other.ordinal();
    }
}
