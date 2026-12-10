package io.mrkuhne.mezo.feature.goal.entity;

import java.math.BigDecimal;
import java.time.OffsetDateTime;
import java.util.List;

/**
 * The segmented recept produced by the G5 engine, persisted as the {@code goal.prescription} jsonb
 * column. Mirrors the contract {@code GoalPrescription} schema (spec §3.3 / §5): per-segment
 * kcal/protein/sleep/rest targets plus the guard + feasibility status. Enum-typed contract fields
 * ({@code basis}, {@code feasibility.verdict}) stay plain {@code String} here; {@code GoalMapper}
 * projects them to the generated DTO enums.
 *
 * <p>Plain record with nested records, no Jackson/Hibernate annotations — Hibernate's
 * {@code @JdbcTypeCode(SqlTypes.JSON)} on the entity field serializes it via the app
 * {@code ObjectMapper} (copies the {@code ProvenanceEnvelope} idiom).
 */
public record GoalPrescriptionJson(
    OffsetDateTime generatedAt,
    String basis, // formula | adaptive
    List<Segment> segments,
    GuardStatus guardStatus,
    Feasibility feasibility
) {

    public record Segment(
        Integer fromWeek,
        Integer toWeek,
        String label,
        Integer kcal,
        Integer proteinG,
        Integer carbsG,   // prescribed carbs (g) — split remainder; null on pre-slice-1 prescriptions
        Integer fatG,     // prescribed fat (g) — split share floored at fat-floor g/kg; null on pre-slice-1 prescriptions
        BigDecimal sleepTargetH,
        List<Integer> restDays,
        BigDecimal projectedRateKgPerWk,
        Integer dailyEnergyBalanceKcal,
        Integer trainingDayKcal, // day-type split: kcal target on a training day; null → uniform (mezo-sxlj)
        Integer restDayKcal,     // day-type split: kcal target on a rest day; null → uniform (mezo-sxlj)
        String rationale,
        Integer carbsCapG        // keto (mezo-r36n9.339): no served day goes over it; null = no cap
    ) {
        public Segment(Integer fromWeek, Integer toWeek, String label, Integer kcal, Integer proteinG, Integer carbsG,
                       Integer fatG, BigDecimal sleepTargetH, List<Integer> restDays, BigDecimal projectedRateKgPerWk,
                       Integer dailyEnergyBalanceKcal, Integer trainingDayKcal, Integer restDayKcal, String rationale) {
            this(fromWeek, toWeek, label, kcal, proteinG, carbsG, fatG, sleepTargetH, restDays, projectedRateKgPerWk,
                dailyEnergyBalanceKcal, trainingDayKcal, restDayKcal, rationale, null);
        }
    }

    /** The segment whose fromWeek..toWeek (inclusive) contains {@code week}; null when none. */
    public static Segment currentSegment(GoalPrescriptionJson prescription, long week) {
        if (prescription == null || prescription.segments() == null) {
            return null;
        }
        return prescription.segments().stream()
                .filter(s -> s.fromWeek() != null && s.toWeek() != null
                        && week >= s.fromWeek() && week <= s.toWeek())
                .findFirst().orElse(null);
    }

    public record GuardStatus(Strength strength, Muscle muscle) {

        public record Strength(
            Boolean active,
            BigDecimal e1rmTrendPct,
            Boolean breached,
            List<String> notes
        ) {
        }

        public record Muscle(
            Boolean active,
            Integer minWeeklySetsPerMuscle,
            List<String> belowMaintenanceMuscles,
            Boolean rateWithinCap,
            Boolean proteinMonitored,
            List<String> notes
        ) {
        }
    }

    public record Feasibility(
        String verdict, // feasible | feasible-with-warnings | aggressive
        List<String> notes
    ) {
    }
}
