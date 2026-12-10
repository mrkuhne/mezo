package io.mrkuhne.mezo.feature.season.service;

import java.util.List;

/**
 * The Rutin's diet-style step (mezo-r36n9.339): which style fits his week, and the protein g/kg every style writes.
 * Pure. Keto and low_carb exist for his own preference and are never recommended.
 */
public final class MacroStyleRule {

    public static final List<String> STYLES = List.of("balanced", "high_protein", "high_carb", "low_carb", "keto", "custom");

    private static final int INTENSE_DAYS = 3;
    private static final int SPORT_DAYS = 5;
    private static final int BUILD_GYM_DAYS = 4;

    private MacroStyleRule() {
    }

    /** A style and the reason codes behind it (SPORT_LOAD | CUT_WITH_GYM | BUILD_FREQUENT | DEFAULT). */
    public record Recommendation(String style, List<String> reasons) {
    }

    /**
     * @param goalKind         cut | maintain | lean_bulk | bulk
     * @param gymDays          gym days a week
     * @param intenseSportDays sport days a week marked hard or a match
     * @param sportDays        sport days a week
     */
    public static Recommendation recommend(String goalKind, int gymDays, int intenseSportDays, int sportDays) {
        if (intenseSportDays >= INTENSE_DAYS || sportDays >= SPORT_DAYS) {
            return new Recommendation("high_carb", List.of("SPORT_LOAD"));
        }
        if ("cut".equals(goalKind) && gymDays >= 1) {
            return new Recommendation("high_protein", List.of("CUT_WITH_GYM"));
        }
        if (("lean_bulk".equals(goalKind) || "bulk".equals(goalKind)) && gymDays >= BUILD_GYM_DAYS) {
            return new Recommendation("high_protein", List.of("BUILD_FREQUENT"));
        }
        return new Recommendation("balanced", List.of("DEFAULT"));
    }

    /**
     * Protein g/kg ×10 for a style: cut 2.2, maintain 1.8, building 2.0; +0.2 with three gym days or more, −0.2 with
     * sport and no gym; high_protein +0.3; always within 1.6–2.6.
     */
    public static int proteinGkgX10(String goalKind, int gymDays, int sportDays, String style) {
        int base = "cut".equals(goalKind) ? 22 : "maintain".equals(goalKind) ? 18 : 20;
        if (gymDays >= 3) {
            base += 2;
        } else if (gymDays == 0 && sportDays > 0) {
            base -= 2;
        }
        if ("high_protein".equals(style)) {
            base += 3;
        }
        return Math.max(16, Math.min(26, base));
    }
}
