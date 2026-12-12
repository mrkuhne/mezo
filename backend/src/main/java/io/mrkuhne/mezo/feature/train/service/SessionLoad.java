package io.mrkuhne.mezo.feature.train.service;

/**
 * The load units (TE, session-RPE scale) of ONE training session (mezo-r36n9.288.20, spec
 * {@code 2026-12-12-boop-terheles-szemelyes-design.md}) — pure, shared by Boop's Terhelés score and any train page
 * that wants to show the same number.
 *
 * <ul>
 *   <li>Gym log: working sets × {@value #MINUTES_PER_SET} min × effort, so long rests add nothing; a log without
 *       a working set falls back to its clock minutes.</li>
 *   <li>Sport log: minutes × its own effort.</li>
 *   <li>A Health workout nobody logged: effort estimated from active kcal per minute. A strength workout's minutes
 *       hold rest too, so only {@value #STRENGTH_WORK_SHARE} of them count.</li>
 * </ul>
 */
public final class SessionLoad {

    public enum Kind { GYM, SPORT, HEALTH_STRENGTH, HEALTH }

    static final double MINUTES_PER_SET = 4;
    static final double STRENGTH_WORK_SHARE = 0.8;
    static final double GYM_DEFAULT_RPE = 7;
    static final double SPORT_DEFAULT_RPE = 6;
    static final double STRENGTH_MIN_RPE = 6;
    static final double HEALTH_DEFAULT_RPE = 5;
    static final double HEALTH_MIN_RPE = 3;
    static final double HEALTH_MAX_RPE = 9;

    private SessionLoad() {}

    /** @param rpe the log's effort 1–10, @param sets the gym log's working sets, @param kcal active kcal; all nullable */
    public static double units(Kind kind, int minutes, Double rpe, Integer sets, Integer kcal) {
        int min = Math.max(0, minutes);
        return switch (kind) {
            case GYM -> (sets != null && sets > 0 ? sets * MINUTES_PER_SET : min) * (rpe != null ? rpe : GYM_DEFAULT_RPE);
            case SPORT -> min * (rpe != null ? rpe : SPORT_DEFAULT_RPE);
            case HEALTH_STRENGTH -> min * STRENGTH_WORK_SHARE * effort(min, kcal, STRENGTH_MIN_RPE, STRENGTH_MIN_RPE);
            case HEALTH -> min * effort(min, kcal, HEALTH_MIN_RPE, HEALTH_DEFAULT_RPE);
        };
    }

    private static double effort(int minutes, Integer kcal, double floor, double unknown) {
        if (minutes == 0 || kcal == null || kcal <= 0) {
            return unknown;
        }
        return Math.max(floor, Math.min(HEALTH_MAX_RPE, (double) kcal / minutes));
    }
}
