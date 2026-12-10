package io.mrkuhne.mezo.feature.goal.engine.service;

/** Resolved diet preferences — a saved row's values or the config ghost; never null fields except the custom pcts. */
public record DietPreferences(
    String splitPreset,
    Integer proteinPctX10,
    Integer carbsPctX10,
    Integer fatPctX10,
    String proteinTier,
    int waterMl,
    int fiberG,
    // accepted and ignored since mezo-tb3s2 (M4): the day-type split it drove is retired; column
    // drop is a follow-up.
    int dayTypeShiftKcal,
    boolean learningEnabled,
    // Rutin macro style (mezo-r36n9.339): protein g/kg body weight ×10, wins over the tier; null = the tier.
    Integer proteinGkgX10
) {
    public DietPreferences(String splitPreset, Integer proteinPctX10, Integer carbsPctX10, Integer fatPctX10,
                           String proteinTier, int waterMl, int fiberG, int dayTypeShiftKcal, boolean learningEnabled) {
        this(splitPreset, proteinPctX10, carbsPctX10, fatPctX10, proteinTier, waterMl, fiberG, dayTypeShiftKcal,
            learningEnabled, null);
    }

    /** The same preferences with another split, protein override and custom fat share (the Rutin draft's). */
    public DietPreferences withStyle(String preset, Integer gkgX10, Integer fatX10) {
        boolean custom = "custom".equals(preset);
        return new DietPreferences(preset, custom ? proteinPctX10 : null, custom ? carbsPctX10 : null,
            custom ? fatX10 : null, proteinTier, waterMl, fiberG, dayTypeShiftKcal, learningEnabled, gkgX10);
    }
}
