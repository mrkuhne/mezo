package io.mrkuhne.mezo.feature.nutrition.service;

import io.mrkuhne.mezo.feature.goal.entity.GoalPrescriptionJson;
import io.mrkuhne.mezo.feature.nutrition.config.NutritionTargetsProperties;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService;
import java.math.RoundingMode;
import java.util.function.Supplier;

/**
 * The ONE rule turning a goal-recept segment into the macro targets a single date serves — pure,
 * nutrition-owned, no I/O. Extracted from {@code FuelDayService} (mezo-u2pd) so the Fuel-day hero,
 * the meal scorer, the diet-settings draft preview and the character reads all project
 * identically; a surface that re-derived the movement credit or the config fallback on its own could
 * show numbers the day never serves.
 *
 * <p>The served target (mezo-tb3s2, spec §2 — replacing the mezo-32m82 day-type pick):
 * <pre>
 *   movement = Σ net kcal of the date's LOGGED sessions (planned + unplanned)
 *   target   = max(BMR, base + movement + balance)        base = EnergyBase.neatBaselineKcal
 *   carbs    = segCarbs + round((target − seg.kcal) / 4)
 *   pending  = today's planned-but-unlogged sessions at the moderate band (display only)
 * </pre>
 * {@code balance} is the segment's {@code dailyEnergyBalanceKcal} (goal pace + accepted
 * adjustments), independent of movement. The segment's {@code kcal} stays the weekly PLANNING
 * number (the carb-delta anchor); a legacy {@code trainingDayKcal}/{@code restDayKcal} split is
 * ignored. Every live caller (Fuel day, meal scorer, settings preview, character reads) passes the
 * goal's {@link EnergyBase}; only a bootstrap-less snapshot (no BMR / base recorded) falls back to
 * the pre-mezo-tb3s2 shape: {@code seg.kcal + extraKcal}, no floor, no breakdown. Every kcal delta lands in carbs (ISSN),
 * derived at serve time and never stored. The {@link DailyTargets.Energy} breakdown always closes:
 * base + planned + extra + balance = target, with the BMR floor folded into the balance.
 *
 * <p>The movement probe is a {@link Supplier} because it is a DB round-trip the config path (no
 * covering segment) must not pay.
 */
public final class DayTargetProjector {

    private DayTargetProjector() {
    }

    /**
     * @param seg      the covering recept segment, or {@code null} when no goal covers the date
     * @param base     the goal snapshot's BMR / BMR × NEAT, or {@code null} (no floor, no breakdown)
     * @param movement lazily probed logged planned/extra kcal (+ display-only pending) for the date
     * @param fallback the static per-field config targets used wherever the segment is silent
     * @return the date's targets; {@code source} is {@code "goal"} iff a segment covered the date
     */
    public static DailyTargets project(GoalPrescriptionJson.Segment seg, EnergyBase base,
        Supplier<WorkoutWindowQueryService.DayMovement> movement, NutritionTargetsProperties fallback) {
        return project(seg, base, movement, fallback, false);
    }

    /**
     * As above; {@code dropDeficit} (a kímélő-mód MAINTENANCE day, Kihagyás S3) clamps the goal
     * balance at 0 — a deficit is not served while recovering, a surplus is kept.
     */
    public static DailyTargets project(GoalPrescriptionJson.Segment seg, EnergyBase base,
        Supplier<WorkoutWindowQueryService.DayMovement> movement, NutritionTargetsProperties fallback,
        boolean dropDeficit) {
        return project(seg, base, movement, fallback, dropDeficit, NutritionMode.BY_DAY);
    }

    /**
     * As above, in the Rutin's nutrition mode (mezo-r36n9.317): {@link NutritionMode#BY_DAY} is the rule in the class
     * comment; {@link NutritionMode#EVEN} serves the segment's weekly planning number every day (movement is not
     * credited, the BMR floor holds); {@link NutritionMode#STRONG_CYCLE} is by-day plus, on a day with no logged and no
     * pending movement, a share of the carb grams moved to fat at the same kcal. Protein never moves.
     */
    public static DailyTargets project(GoalPrescriptionJson.Segment seg, EnergyBase base,
        Supplier<WorkoutWindowQueryService.DayMovement> movement, NutritionTargetsProperties fallback,
        boolean dropDeficit, NutritionMode mode) {
        DailyTargets served = byDay(seg, base, movement, fallback, dropDeficit, mode == NutritionMode.EVEN);
        if (seg != null && seg.carbsCapG() != null) {
            return capCarbs(served, seg.carbsCapG());   // keto: no cycle shift, every kcal delta lands in fat
        }
        if (mode != NutritionMode.STRONG_CYCLE || seg == null || seg.kcal() == null) {
            return served;
        }
        WorkoutWindowQueryService.DayMovement m = movement.get();
        if (m.movementKcal() > 0 || m.pendingKcal() > 0) {
            return served;
        }
        int shiftG = (int) Math.round(served.c() * NutritionMode.REST_DAY_CARB_SHIFT);
        return new DailyTargets(served.kcal(), served.p(), served.c() - shiftG,
            served.f() + Math.round(shiftG * 4 / 9f), served.source(), served.energy());
    }

    /** Keto (mezo-r36n9.339): carbohydrate over the cap moves into fat at the same kcal. */
    static DailyTargets capCarbs(DailyTargets t, int capG) {
        if (t.c() <= capG) {
            return t;
        }
        int excessG = t.c() - capG;
        return new DailyTargets(t.kcal(), t.p(), capG, t.f() + Math.round(excessG * 4 / 9f), t.source(), t.energy());
    }

    private static DailyTargets byDay(GoalPrescriptionJson.Segment seg, EnergyBase base,
        Supplier<WorkoutWindowQueryService.DayMovement> movement, NutritionTargetsProperties fallback,
        boolean dropDeficit, boolean even) {
        if (seg == null || seg.kcal() == null) {
            return seg == null ? DailyTargets.fromConfig(fallback) : legacy(seg, fallback);
        }
        if (even) {
            return even(seg, base, fallback, dropDeficit);
        }
        WorkoutWindowQueryService.DayMovement m = movement.get();
        int segBalance = seg.dailyEnergyBalanceKcal() != null ? seg.dailyEnergyBalanceKcal() : 0;
        if (dropDeficit) {
            segBalance = Math.max(segBalance, 0);
        }
        int kcal;
        if (base != null) {
            int baseKcal = base.neatBaselineKcal().setScale(0, RoundingMode.HALF_UP).intValueExact();
            kcal = Math.max(baseKcal + m.movementKcal() + segBalance,
                base.bmr().setScale(0, RoundingMode.HALF_UP).intValueExact());
        } else {
            kcal = seg.kcal() + m.extraKcal();   // bootstrap-less snapshot: the pre-mezo-tb3s2 shape
        }
        int carbDeltaG = Math.round((kcal - seg.kcal()) / 4f);
        return new DailyTargets(kcal,
            seg.proteinG() != null ? seg.proteinG() : fallback.p(),
            (seg.carbsG() != null ? seg.carbsG() : fallback.c()) + carbDeltaG,
            seg.fatG() != null ? seg.fatG() : fallback.f(),
            "goal", energy(base, m, kcal));
    }

    /** Every day the weekly planning number: the week's planned movement is already averaged into it. */
    private static DailyTargets even(GoalPrescriptionJson.Segment seg, EnergyBase base, NutritionTargetsProperties fallback,
        boolean dropDeficit) {
        int balance = seg.dailyEnergyBalanceKcal() != null ? seg.dailyEnergyBalanceKcal() : 0;
        // a kímélő MAINTENANCE day (Kihagyás S3) serves maintenance: the deficit is added back, a surplus stays
        int weekly = dropDeficit && balance < 0 ? seg.kcal() - balance : seg.kcal();
        int kcal = base == null ? weekly
            : Math.max(weekly, base.bmr().setScale(0, RoundingMode.HALF_UP).intValueExact());
        int carbDeltaG = Math.round((kcal - seg.kcal()) / 4f);
        return new DailyTargets(kcal,
            seg.proteinG() != null ? seg.proteinG() : fallback.p(),
            (seg.carbsG() != null ? seg.carbsG() : fallback.c()) + carbDeltaG,
            seg.fatG() != null ? seg.fatG() : fallback.f(),
            "goal", energy(base, WorkoutWindowQueryService.DayMovement.NONE, kcal));
    }

    /** Alap + Mozgás (logged planned + extra) + Célod = target; the BMR floor lands in Célod. */
    private static DailyTargets.Energy energy(EnergyBase base, WorkoutWindowQueryService.DayMovement m, int target) {
        if (base == null) {
            return null;
        }
        int baseKcal = base.neatBaselineKcal().setScale(0, RoundingMode.HALF_UP).intValueExact();
        int balance = target - baseKcal - m.plannedKcal() - m.extraKcal();
        return new DailyTargets.Energy(baseKcal, m.plannedKcal(), m.extraKcal(), balance, target,
            m.pendingKcal() > 0 ? m.pendingKcal() : null,
            base.baseSource(), base.formulaBaseKcal(), base.sdKcal(), base.confidence());
    }

    /** A segment without kcal (malformed/legacy): per-field config fallback, no breakdown. */
    private static DailyTargets legacy(GoalPrescriptionJson.Segment seg, NutritionTargetsProperties fallback) {
        return new DailyTargets(fallback.kcal(),
            seg.proteinG() != null ? seg.proteinG() : fallback.p(),
            seg.carbsG() != null ? seg.carbsG() : fallback.c(),
            seg.fatG() != null ? seg.fatG() : fallback.f(), "goal", null);
    }
}
