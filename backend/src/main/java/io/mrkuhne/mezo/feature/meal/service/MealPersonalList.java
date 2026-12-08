package io.mrkuhne.mezo.feature.meal.service;

import io.mrkuhne.mezo.feature.meal.service.MealHabits.HabitStat;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * The owner's personal list (mezo-r36n9.303): his most-logged shelf items and recipes, numbered with small integer
 * codes and handed to the recognition call in its (cacheable) system prefix. When the model is sure a food IS one of
 * them it answers the code; the server maps the code back to the item. No ids ever reach the model. Pure.
 */
public final class MealPersonalList {

    /** How many of his foods the list carries. */
    public static final int LIMIT = 80;

    /** A candidate for the list: exactly one of the ids is set. {@code serving} reads like "100 g". */
    public record Food(UUID pantryItemId, UUID recipeId, String name, String serving) {
        UUID key() {
            return pantryItemId != null ? pantryItemId : recipeId;
        }
    }

    public record Entry(int code, Food food) {
    }

    private MealPersonalList() {
    }

    /**
     * Most logged first (then most recent, then name, then id — deterministic), at most {@code limit}; codes start at 1.
     * {@code foods} is keyed by the habit key (shelf row id or recipe id); habits of foods not in it are ignored.
     */
    public static List<Entry> top(Map<UUID, HabitStat> habits, Map<UUID, Food> foods, int limit) {
        List<Food> ranked = new ArrayList<>();
        for (var e : habits.entrySet()) {
            Food f = foods.get(e.getKey());
            if (f != null && e.getValue().logs() > 0) {
                ranked.add(f);
            }
        }
        ranked.sort(Comparator
            .comparingInt((Food f) -> habits.get(f.key()).logs()).reversed()
            .thenComparing((Food f) -> habits.get(f.key()).lastLoggedAt(),
                Comparator.nullsLast(Comparator.reverseOrder()))
            .thenComparing(Food::name)
            .thenComparing(f -> f.key().toString()));
        List<Entry> out = new ArrayList<>();
        for (Food f : ranked.subList(0, Math.min(limit, ranked.size()))) {
            out.add(new Entry(out.size() + 1, f));
        }
        return List.copyOf(out);
    }

    /** The prompt block; empty string for an empty list. */
    public static String promptSection(List<Entry> list) {
        if (list.isEmpty()) {
            return "";
        }
        StringBuilder sb = new StringBuilder("PERSONAL LIST (code | name | serving):\n");
        for (Entry e : list) {
            sb.append(e.code()).append(" | ").append(e.food().name());
            if (e.food().serving() != null && !e.food().serving().isBlank()) {
                sb.append(" | ").append(e.food().serving());
            }
            sb.append('\n');
        }
        return sb.toString();
    }

    public static Map<Integer, Entry> byCode(List<Entry> list) {
        Map<Integer, Entry> out = new HashMap<>();
        list.forEach(e -> out.put(e.code(), e));
        return out;
    }
}
