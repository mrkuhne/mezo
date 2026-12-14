package io.mrkuhne.mezo.feature.meal.service;

import io.mrkuhne.mezo.feature.meal.entity.MealEntity;
import io.mrkuhne.mezo.feature.meal.entity.MealItemEntity;
import io.mrkuhne.mezo.feature.nutrition.entity.MealBreakdownJson;
import java.math.BigDecimal;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Objects;
import java.util.stream.Collectors;

/**
 * Keeps the coach's prose across an edit that does not change WHAT was eaten (mezo-r36n9.486, owner
 * 2026-12-14). Re-scoring rewrites the envelope with empty prose sockets ({@link MealCoachService}
 * javadoc), so before this a moved time or a renamed title cost a fresh ~30 s coach call. Now the
 * verdict survives when the meal's material key — its day, its slot and its lines (food, amount, unit,
 * frozen nutrients) — is unchanged; only the time of day and the title may move. The numbers are
 * always the fresh ones: only the prose sockets are carried over.
 *
 * <p>Usage: take a {@link #before} snapshot BEFORE mutating the meal, re-score, then
 * {@link Snapshot#restoreIfImmaterial}.
 */
final class MealCoachProseCarry {

    private MealCoachProseCarry() {
    }

    /** The meal's prose and material key as they are now. */
    static Snapshot before(MealEntity meal) {
        return new Snapshot(materialKey(meal), meal.getBreakdown());
    }

    /** Day, slot and the lines, order-insensitive; time of day and title are deliberately left out. */
    static String materialKey(MealEntity meal) {
        String lines = meal.getItems().stream()
            .map(MealCoachProseCarry::lineKey)
            .sorted()
            .collect(Collectors.joining(";"));
        return meal.getMealDate() + "|" + meal.getSlot() + "|" + lines;
    }

    private static String lineKey(MealItemEntity i) {
        return String.join(",", i.getSource(), str(i.getRecipeId()), str(i.getPantryItemId()),
            str(i.getSnapshotName()), num(i.getAmount()), str(i.getUnit()), num(i.getSnapshotKcal()),
            num(i.getSnapshotProteinG()), num(i.getSnapshotCarbsG()), num(i.getSnapshotFatG()),
            str(i.getRecipeOverrides()));
    }

    private static String str(Object o) {
        return Objects.toString(o, "");
    }

    /** 2.0 and 2 are the same amount. */
    private static String num(BigDecimal n) {
        return n == null ? "" : n.stripTrailingZeros().toPlainString();
    }

    /** The prose sockets of {@code from} on the numbers of {@code to}; {@code to} as-is when there is no prose. */
    static MealBreakdownJson carry(MealBreakdownJson from, MealBreakdownJson to) {
        if (from == null || to == null || from.summary() == null || from.summary().isBlank()) {
            return to;
        }
        Map<String, String> notes = new LinkedHashMap<>();
        if (from.dimensions() != null) {
            from.dimensions().stream()
                .filter(d -> d.note() != null && !d.note().isBlank())
                .forEach(d -> notes.put(d.id(), d.note()));
        }
        return new MealBreakdownJson(to.value(), to.confidence(), from.summary(), from.tagline(),
            MealCoachStore.mergeDimensionNotes(to.dimensions(), notes), from.improve(), to.tools(),
            to.formulaVersion(), from.glucose());
    }

    /** What the meal looked like before an edit. */
    record Snapshot(String materialKey, MealBreakdownJson breakdown) {

        /** After re-scoring: puts the old prose back when nothing material changed. */
        void restoreIfImmaterial(MealEntity meal) {
            if (materialKey.equals(MealCoachProseCarry.materialKey(meal))) {
                meal.setBreakdown(carry(breakdown, meal.getBreakdown()));
            }
        }
    }
}
