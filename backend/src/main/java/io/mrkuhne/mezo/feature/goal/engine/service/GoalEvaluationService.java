package io.mrkuhne.mezo.feature.goal.engine.service;

import io.mrkuhne.mezo.feature.goal.engine.GoalEngineProperties;
import io.mrkuhne.mezo.feature.goal.engine.service.GoalProjectionService.ProjectionSegment;
import io.mrkuhne.mezo.feature.goal.entity.GoalEntity;
import io.mrkuhne.mezo.feature.goal.entity.GoalPrescriptionJson;
import io.mrkuhne.mezo.feature.goal.entity.GoalPrescriptionJson.Feasibility;
import io.mrkuhne.mezo.feature.goal.entity.GoalPrescriptionJson.GuardStatus;
import io.mrkuhne.mezo.feature.goal.entity.GoalPrescriptionJson.Segment;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

/**
 * The G5 <b>heuristic feasibility gate</b> (spec §5.1, D9–D10) + the <b>segmented prescription
 * assembly</b> (spec §3.3 / §5.4). Pure-deterministic, config-driven, <em>never blocks or throws</em>:
 * it grades a trajectory and emits human (Hungarian) notes, then folds the projection segments (Task
 * 6) + guard status (Task 7) into the {@link GoalPrescriptionJson} artifact. The orchestrator
 * {@link GoalEngineService} owns the I/O (loading inputs + persisting the result); this service is the
 * decision + assembly core, kept side-effect-free so it is trivially unit-/integration-testable.
 *
 * <h2>Feasibility checks (deterministic, per trajectory)</h2>
 * <ol>
 *   <li><b>Rate realism (§6.5).</b> The goal's {@code rateTargetPctPerWeek} is graded against the
 *       shared band ({@code mezo.goal.rate}) via {@link GoalFeasibilityService#verdictForRate}, so the
 *       eval gate and the stateless feasibility preview agree: {@code maintain} expects ≈0;
 *       {@code cut}/{@code bulk} use the same symmetric band — {@code ≤ targetPctPerWeek} (0.7 %/wk) is
 *       <b>feasible</b>, over the target but {@code ≤ capPctPerWeek} (1.0 %/wk) is
 *       <b>feasible-with-warnings</b>, strictly over {@code capPctPerWeek} is <b>aggressive</b>. The
 *       "bias lower as leaner" advice (cut, low bf%) adds a softer note when a lean athlete sits in the
 *       upper half of the band.</li>
 *   <li><b>Guard satisfiability (§6.5).</b> From {@link GuardStatus} (Task 7): if the muscle guard is
 *       active and any muscle sits below maintenance volume → a warning note; the prescribed protein
 *       target is always emitted but {@code proteinMonitored=false} (Fuel not built) → a note records
 *       it. A breached strength e1RM trend → a warning note.</li>
 *   <li><b>Conflict detection (§5.1).</b> An over-band rate (over the recommended target — the
 *       warnings band <em>or</em> over-cap aggressive) + an active running block + an active strength
 *       guard → escalates the verdict to <b>aggressive</b> with a note flagging the likely strength
 *       breach and suggesting easing the deficit or shifting the run block.</li>
 * </ol>
 *
 * <p><b>Verdict.</b> {@code aggressive} when the rate is strictly over the cap or a conflict is
 * detected; {@code feasible-with-warnings} when any softer warning fired (over-band-but-capped rate,
 * below-maintenance volume, strength breach); otherwise {@code feasible}. Guards are soft (D9) — the
 * gate NEVER blocks; the verdict only colours the surface.
 */
@Service
@RequiredArgsConstructor
public class GoalEvaluationService {

    private static final String TRAJ_CUT = "cut";
    private static final String TRAJ_BULK = "bulk";
    private static final String TRAJ_MAINTAIN = "maintain";
    private static final String SYSTEM_RUN = "run";

    private static final String VERDICT_FEASIBLE = "feasible";
    private static final String VERDICT_WARNINGS = "feasible-with-warnings";
    private static final String VERDICT_AGGRESSIVE = "aggressive";

    private static final String BASIS_FORMULA = "formula";
    private static final String BASIS_ADAPTIVE = "adaptive";
    private static final String BASIS_LEARNED = "learned";

    private static final BigDecimal ONE_HUNDRED = new BigDecimal("100");

    private final GoalEngineProperties props;
    private final GoalFeasibilityService feasibilityService;

    /**
     * Grade feasibility + assemble the full prescription artifact. Pure: no I/O, no throw.
     *
     * @param goal         the goal (trajectory, rateTargetPctPerWeek, guards)
     * @param weightKg     the current body weight (kg) — the protein-target basis
     * @param bodyFatPct   body-fat % when known (enables the LBM protein path), else {@code null}
     * @param segments     the projection segments (Task 6) — the per-segment kcal/rate spine
     * @param guards       the soft-guard status (Task 7)
     * @param prefs        the resolved diet preferences (Task 4) — split preset + protein tier
     * @param sleepTargetH the nightly sleep target (h), port-resolved from the user's sleep goal
     *                     (mezo-3g5w) — never null by contract, but a {@code null} caller falls back to 8.0
     * @param learnedBase  the served base is the learned one (mezo-3n2so) — wins over an adjustment
     * @return the assembled {@link GoalPrescriptionJson}; {@code basis="learned"} when the learned base
     *     is served, else {@code "adaptive"} iff the goal carries a non-zero {@code balanceAdjustmentKcal}
     *     (an accepted weekly correction, slice 5), else {@code "formula"}; {@code generatedAt=now}
     */
    public GoalPrescriptionJson assemble(
        GoalEntity goal,
        BigDecimal weightKg,
        BigDecimal bodyFatPct,
        List<ProjectionSegment> segments,
        GuardStatus guards,
        DietPreferences prefs,
        BigDecimal sleepTargetH,
        boolean learnedBase) {

        Feasibility feasibility = grade(goal, segments, guards);
        BigDecimal sleep = sleepTargetH == null ? new BigDecimal("8.0") : sleepTargetH;

        List<Segment> rxSegments = new ArrayList<>(segments.size());
        for (ProjectionSegment seg : segments) {
            int kcal = seg.targetKcal().setScale(0, RoundingMode.HALF_UP).intValueExact();
            int[] m = macros(kcal, weightKg, bodyFatPct, prefs);
            int proteinG = m[0];
            int carbsG = m[1];
            int fatG = m[2];
            rxSegments.add(new Segment(
                seg.fromWeek(),
                seg.toWeek(),
                seg.label(),
                kcal,
                proteinG,
                carbsG,
                fatG,
                sleep,
                List.of(), // rest-day placement is a future Train bridge (no deload weeks derivable here).
                seg.projectedRateKgPerWk(),
                seg.dailyEnergyBalanceKcal(),
                seg.trainingDayKcal(),
                seg.restDayKcal(),
                seg.rationale(),
                "keto".equals(prefs.splitPreset()) ? props.diet().ketoCarbsCapG() : null));
        }

        String basis = learnedBase ? BASIS_LEARNED
            : goal.getBalanceAdjustmentKcal() != null && goal.getBalanceAdjustmentKcal() != 0
                ? BASIS_ADAPTIVE : BASIS_FORMULA;
        return new GoalPrescriptionJson(
            OffsetDateTime.now(), basis, rxSegments, guards, feasibility);
    }

    /**
     * Protein · carbohydrate · fat grams for one segment's kcal (mezo-r36n9.339). Protein first (the
     * override g/kg, else the tier, plus the high_protein bonus), fat at the style's share floored at
     * the fat minimum, carbohydrate the remainder ≥ 0 — keto caps it and fat takes the rest. When kcal
     * cannot carry protein and fat, fat yields to its floor first, then protein to its floor.
     */
    public int[] macros(int kcal, BigDecimal weightKg, BigDecimal bodyFatPct, DietPreferences prefs) {
        GoalEngineProperties.Diet diet = props.diet();
        double w = weightKg.doubleValue();
        double cap = props.protein().gPerKgBwCap() * w;
        double protein;
        if (prefs.proteinGkgX10() != null) {
            protein = Math.min(prefs.proteinGkgX10() / 10.0 * w, cap);
        } else {
            protein = proteinTargetGrams(weightKg, bodyFatPct, prefs.proteinTier());
            if ("high_protein".equals(prefs.splitPreset())) {
                protein = Math.min(protein + diet.highProteinBonusGPerKg() * w, cap);
            }
        }
        double fatFloor = diet.fatFloorGPerKg() * w;
        double proteinFloor = Math.min(diet.proteinFloorGPerKg() * w, protein);
        double fat;
        double carbs;
        if ("keto".equals(prefs.splitPreset())) {
            carbs = Math.min(diet.ketoCarbsCapG(), Math.max(0, (kcal - 4 * protein - 9 * fatFloor) / 4));
            fat = Math.max((kcal - 4 * protein - 4 * carbs) / 9, fatFloor);
        } else {
            fat = Math.max(kcal * diet.fatShareFor(prefs.splitPreset(), prefs.fatPctX10()) / 9, fatFloor);
            carbs = (kcal - 4 * protein - 9 * fat) / 4;
        }
        if (carbs < 0 || 4 * protein + 4 * carbs + 9 * fat > kcal + 0.5) {
            // short kcal (keto included): fat yields to its floor, then protein to its floor
            carbs = 0;
            fat = Math.max(fatFloor, (kcal - 4 * protein) / 9);
            protein = Math.max(proteinFloor, (kcal - 9 * fat) / 4);
        }
        return new int[] {(int) Math.round(protein), (int) Math.round(carbs), (int) Math.round(fat)};
    }

    /**
     * The "no biometric profile" graceful artifact (spec — Task 9 relies on this not throwing). A
     * single empty-segment-free recept carrying only the feasibility note; bootstrap stays null on the
     * goal because there is no profile to compute one from.
     */
    public GoalPrescriptionJson missingProfile(GuardStatus guards) {
        Feasibility feasibility = new Feasibility(
            VERDICT_WARNINGS,
            List.of("Biometriai profil szükséges az értékeléshez (nem, magasság, születési dátum)."));
        return new GoalPrescriptionJson(
            OffsetDateTime.now(), BASIS_FORMULA, List.of(), guards, feasibility);
    }

    // ── feasibility grading ───────────────────────────────────────────────────────────────────────

    private Feasibility grade(GoalEntity goal, List<ProjectionSegment> segments, GuardStatus guards) {
        List<String> notes = new ArrayList<>();
        boolean aggressive = false;
        boolean warnings = false;

        // 1. Rate realism.
        RateGrade rate = gradeRate(goal);
        aggressive |= rate.aggressive();
        warnings |= rate.warning();
        notes.addAll(rate.notes());

        // 2. Guard satisfiability. Real breaches (below-maintenance volume, strength regression) warn;
        // the protein-not-monitored line is informational only and must NOT downgrade the verdict.
        GuardNotes guardNotes = gradeGuards(goal, guards);
        warnings |= guardNotes.hasWarning();
        notes.addAll(guardNotes.notes());

        // 3. Conflict: over-band rate + active running + active strength guard.
        if (rate.overBand() && hasRunning(segments) && strengthActive(guards)) {
            aggressive = true;
            notes.add("Konfliktus: agresszív ütem + aktív futóblokk + erő-védő → valószínű erő-visszaesés. "
                + "Javaslat: enyhítsd a deficitet vagy told arrébb a futóblokkot.");
        }

        String verdict = aggressive ? VERDICT_AGGRESSIVE : (warnings ? VERDICT_WARNINGS : VERDICT_FEASIBLE);
        return new Feasibility(verdict, notes);
    }

    /**
     * Grade {@code rateTargetPctPerWeek} against the band. The cut/bulk machinery is symmetric (only
     * the trajectory wording differs); maintain expects ≈0. The cap/band → verdict classification is
     * delegated to {@link GoalFeasibilityService#verdictForRate(BigDecimal)} so the eval gate and the
     * stateless feasibility preview share ONE band definition: {@code aggressive} (over cap),
     * {@code feasible-with-warnings} (over the recommended target but within the cap), else clean.
     */
    private RateGrade gradeRate(GoalEntity goal) {
        String trajectory = trajectory(goal);
        BigDecimal rate = goal.getRateTargetPctPerWeek() == null
            ? BigDecimal.ZERO : goal.getRateTargetPctPerWeek().abs();
        List<String> notes = new ArrayList<>();

        if (TRAJ_MAINTAIN.equals(trajectory)) {
            // Maintain should sit at ≈0; a non-trivial target rate is a (soft) mismatch warning.
            if (rate.compareTo(new BigDecimal(String.valueOf(props.rate().bandLow()))) >= 0) {
                notes.add("Karbantartó cél nem nulla ütemmel (" + rate.toPlainString()
                    + " %BW/hét); a karbantartás ~0 ütemet vár.");
                return new RateGrade(false, true, false, notes);
            }
            return new RateGrade(false, false, false, notes);
        }

        String word = TRAJ_BULK.equals(trajectory) ? "tömegelő (zsírnyereség)" : "fogyási";
        String verdict = feasibilityService.verdictForRate(rate);

        if (VERDICT_AGGRESSIVE.equals(verdict)) {
            notes.add("Agresszív " + word + " ütem: " + rate.toPlainString() + " %BW/hét > "
                + props.rate().capPctPerWeek() + " %BW/hét sapka.");
            return new RateGrade(true, false, true, notes);
        }
        if (VERDICT_WARNINGS.equals(verdict)) {
            notes.add("Magas " + word + " ütem: " + rate.toPlainString() + " %BW/hét a javasolt "
                + "ütem (" + props.rate().targetPctPerWeek() + " %BW/hét) felett.");
            return new RateGrade(false, true, true, notes);
        }
        return new RateGrade(false, false, false, notes);
    }

    /**
     * Guard-satisfiability + protein-monitoring notes from the Task 7 status. Separates real
     * <em>warning</em> breaches (below-maintenance volume, strength regression — these downgrade the
     * verdict) from the informational protein-not-monitored line (Fuel deferred — surfaced, but it
     * does NOT colour an otherwise-feasible plan).
     */
    private GuardNotes gradeGuards(GoalEntity goal, GuardStatus guards) {
        List<String> notes = new ArrayList<>();
        boolean warning = false;
        if (guards == null) {
            return new GuardNotes(false, notes);
        }
        GuardStatus.Muscle muscle = guards.muscle();
        if (muscle != null && Boolean.TRUE.equals(muscle.active())) {
            if (muscle.belowMaintenanceMuscles() != null && !muscle.belowMaintenanceMuscles().isEmpty()) {
                notes.add("Izom-védő: a heti volumen karbantartás alatt — "
                    + String.join(", ", muscle.belowMaintenanceMuscles())
                    + " (a célhoz volumen-emelés ajánlott).");
                warning = true;
            }
            // Protein target is prescribed but not monitored (Fuel intake not built) — informational.
            notes.add("A fehérje-célt előírjuk, de még nem monitorozzuk (a Fuel modul hiányzik).");
        }
        GuardStatus.Strength strength = guards.strength();
        if (strength != null && Boolean.TRUE.equals(strength.active())
            && Boolean.TRUE.equals(strength.breached())) {
            notes.add("Erő-védő: a fő gyakorlat becsült 1RM-je esik — a cél veszélyeztetheti az erőt.");
            warning = true;
        }
        return new GuardNotes(warning, notes);
    }

    private static boolean hasRunning(List<ProjectionSegment> segments) {
        return segments.stream().anyMatch(s -> s.activeSystems() != null
            && s.activeSystems().contains(SYSTEM_RUN));
    }

    private static boolean strengthActive(GuardStatus guards) {
        return guards != null && guards.strength() != null
            && Boolean.TRUE.equals(guards.strength().active());
    }

    // ── protein target ──────────────────────────────────────────────────────────────────────────

    /**
     * Protein target (g/day) — the higher of a body-weight and a lean-body-mass path, capped at
     * {@code gPerKgBwCap} (2.6) × weight. Rounded to whole grams.
     *
     * <p>The tier moves BOTH coefficients (mezo-jb84). Until then it moved only the BW one
     * (2.0 ↔ 2.2) while the LBM path stayed pinned at its high end (3.1) — so for anyone whose
     * LBM path wins, which is anyone reasonably lean, the switch changed nothing at all and the
     * target sat at the cap no matter what was chosen. The lower band endpoints were already
     * configured ({@code gPerKgBwFloor} 1.6, {@code gPerKgLbmLow} 2.3) and simply never read.
     *
     * <table>
     *   <tr><th>tier</th><th>BW</th><th>LBM</th></tr>
     *   <tr><td>low</td><td>gPerKgBwFloor (1.6)</td><td>gPerKgLbmLow (2.3)</td></tr>
     *   <tr><td>moderate</td><td>gPerKgBwDefault (2.0)</td><td>gPerKgLbmMid (2.7)</td></tr>
     *   <tr><td>high</td><td>gPerKgBwCeil (2.2)</td><td>gPerKgLbmHigh (3.1)</td></tr>
     * </table>
     *
     * <p>An unknown tier falls back to {@code moderate}: a stored value we do not recognise must
     * not silently become the highest target.
     */
    int proteinTargetGrams(BigDecimal weightKg, BigDecimal bodyFatPct, String proteinTier) {
        GoalEngineProperties.Protein cfg = props.protein();
        double gPerKgBw;
        double gPerKgLbm;
        if ("low".equals(proteinTier)) {
            gPerKgBw = cfg.gPerKgBwFloor();
            gPerKgLbm = cfg.gPerKgLbmLow();
        } else if ("high".equals(proteinTier)) {
            gPerKgBw = cfg.gPerKgBwCeil();
            gPerKgLbm = cfg.gPerKgLbmHigh();
        } else {
            gPerKgBw = cfg.gPerKgBwDefault();
            gPerKgLbm = cfg.gPerKgLbmMid();
        }
        BigDecimal target = BigDecimal.valueOf(gPerKgBw).multiply(weightKg);
        if (bodyFatPct != null) {
            BigDecimal lbm = weightKg.multiply(
                BigDecimal.ONE.subtract(bodyFatPct.divide(ONE_HUNDRED, 6, RoundingMode.HALF_UP)));
            target = target.max(BigDecimal.valueOf(gPerKgLbm).multiply(lbm));
        }
        BigDecimal cap = BigDecimal.valueOf(cfg.gPerKgBwCap()).multiply(weightKg);
        return target.min(cap).setScale(0, RoundingMode.HALF_UP).intValueExact();
    }

    private static String trajectory(GoalEntity goal) {
        return goal.getTrajectory() == null ? TRAJ_CUT : goal.getTrajectory().trim().toLowerCase();
    }

    /**
     * Outcome of the rate-realism check. {@code aggressive} → verdict aggressive; {@code warning} →
     * verdict at least with-warnings; {@code overBand} → eligible for the conflict rule (strictly over
     * the sustainable band, whether capped-warning or over-cap-aggressive); plus the human notes.
     */
    private record RateGrade(boolean aggressive, boolean warning, boolean overBand, List<String> notes) {
    }

    /** Guard notes split into the warning flag (verdict-affecting) and the full note list (surfaced). */
    private record GuardNotes(boolean hasWarning, List<String> notes) {
    }
}
