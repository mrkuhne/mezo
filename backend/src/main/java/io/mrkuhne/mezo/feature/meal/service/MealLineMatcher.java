package io.mrkuhne.mezo.feature.meal.service;

import io.mrkuhne.mezo.feature.meal.service.FoodAliasService.AliasHit;
import io.mrkuhne.mezo.feature.meal.service.MealHabits.HabitStat;
import io.mrkuhne.mezo.feature.meal.service.MealRecognition.RecognizedItem;
import io.mrkuhne.mezo.feature.pantry.service.PantryMatcher;
import io.mrkuhne.mezo.feature.pantry.service.PantryMatcher.Candidate;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * Stage 2 of the meal draft (mezo-r36n9.303): the deterministic, repeatable match of ONE recognized item to the
 * owner's pantry / recipes — learned alias first, else lexical score + habit weight, with a confidence and the
 * alternatives to swap to. Pure and Spring-free; same input, same answer.
 */
public final class MealLineMatcher {

    /** An alias with at least this many uses may decide alone. */
    static final int ALIAS_MIN_USES = 2;
    /** ...when it has at least this many times the uses of the next alias. */
    static final int ALIAS_DOMINANCE = 2;
    /** Habit weight: logs/{@value} (capped at 1) × {@link #HABIT_LOG_WEIGHT}. */
    static final int HABIT_LOGS_CAP = 10;
    static final double HABIT_LOG_WEIGHT = 0.5;
    static final double HABIT_SLOT_BONUS = 0.10;
    /** HIGH needs the top score at least this high... */
    static final double HIGH_MIN_SCORE = 0.6;
    /** ...and this far ahead of the second. */
    static final double HIGH_MIN_MARGIN = 0.20;
    /** Below this top score nothing is picked (estimate line). */
    static final double LOW_MIN_SCORE = 0.35;
    static final int MAX_ALTERNATIVES = 2;
    static final int SHORTLIST_LIMIT = 8;

    public enum Confidence { HIGH, LOW, NONE }

    /** A pick or alternative. A catalog food off the shelf has {@code pantryItemId == null}; the estimate option has no ids at all. */
    public record MatchOption(UUID pantryItemId, UUID catalogId, UUID recipeId, String name, double score,
            HabitStat habit) {
        public boolean isEstimate() {
            return pantryItemId == null && catalogId == null && recipeId == null;
        }
    }

    /** {@code pick} is null for NONE (the caller drafts the estimate line). */
    public record MatchResult(MatchOption pick, Confidence confidence, List<MatchOption> alternatives) {
    }

    /** One recipe the owner can log. */
    public record RecipeRef(UUID id, String name) {
    }

    /** One pantry shelf row: the shelf id the aliases and habits know, its catalog id and the name to show. */
    public record ShelfRef(UUID pantryItemId, UUID catalogId, String name) {
    }

    private MealLineMatcher() {
    }

    /** The shortlist for an item: its name and every search term, best score per catalog food. */
    public static List<Candidate> shortlist(PantryMatcher matcher, RecognizedItem item) {
        Map<UUID, Candidate> best = new LinkedHashMap<>();
        List<String> saids = new ArrayList<>();
        saids.add(item.name());
        saids.addAll(item.searchTerms());
        for (String said : saids) {
            for (Candidate c : matcher.shortlist(said, SHORTLIST_LIMIT)) {
                best.merge(c.food().getId(), c, (a, b) -> a.score() >= b.score() ? a : b);
            }
        }
        return List.copyOf(best.values());
    }

    /** What the model said the item IS: a shelf row or a recipe, already checked against his shelf / recipes. */
    public record Claim(UUID pantryItemId, UUID recipeId) {
    }

    /**
     * The model's pick, validated: its personal-list code first, else a copied shelf id / recipe id. Null when it
     * gave none or the code / id is unknown (invented, malformed or not his) — the matcher then decides alone.
     */
    public static Claim validClaim(RecognizedItem item, Map<Integer, MealPersonalList.Entry> codes,
            List<ShelfRef> shelf, List<RecipeRef> recipes) {
        MealPersonalList.Entry coded = item.code() == null ? null : codes.get(item.code());
        if (coded != null) {
            return new Claim(coded.food().pantryItemId(), coded.food().recipeId());
        }
        UUID pantryId = parseId(item.pantryItemId());
        if (pantryId != null && shelf.stream().anyMatch(s -> s.pantryItemId().equals(pantryId))) {
            return new Claim(pantryId, null);
        }
        UUID recipeId = parseId(item.recipeId());
        if (recipeId != null && recipes.stream().anyMatch(r -> r.id().equals(recipeId))) {
            return new Claim(null, recipeId);
        }
        return null;
    }

    private static UUID parseId(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        try {
            return UUID.fromString(raw.strip());
        } catch (IllegalArgumentException e) {
            return null;
        }
    }

    /**
     * {@link #match} with the model's validated claim: a dominant learned alias still wins first (what he taught
     * beats what the model says); else the claim is taken as HIGH; else the lexical + habit matcher decides.
     */
    public static MatchResult matchClaimed(RecognizedItem item, List<AliasHit> aliases, Claim claim,
            List<Candidate> shortlist, Map<UUID, HabitStat> habits, List<RecipeRef> recipes, List<ShelfRef> shelf) {
        Map<UUID, ShelfRef> shelfById = new LinkedHashMap<>();
        shelf.forEach(s -> shelfById.put(s.pantryItemId(), s));
        Map<UUID, RecipeRef> recipeById = new LinkedHashMap<>();
        recipes.forEach(r -> recipeById.put(r.id(), r));
        MatchResult byAlias = decideByAlias(aliases, shelfById, recipeById, habits);
        if (byAlias != null) {
            return byAlias;
        }
        if (claim != null) {
            if (claim.pantryItemId() != null && shelfById.containsKey(claim.pantryItemId())) {
                ShelfRef s = shelfById.get(claim.pantryItemId());
                return new MatchResult(new MatchOption(s.pantryItemId(), s.catalogId(), null, s.name(), 1.0,
                    habits.getOrDefault(s.pantryItemId(), HabitStat.NONE)), Confidence.HIGH, List.of());
            }
            if (claim.recipeId() != null && recipeById.containsKey(claim.recipeId())) {
                RecipeRef r = recipeById.get(claim.recipeId());
                return new MatchResult(new MatchOption(null, null, r.id(), r.name(), 1.0,
                    habits.getOrDefault(r.id(), HabitStat.NONE)), Confidence.HIGH, List.of());
            }
        }
        return match(item, aliases, shortlist, habits, recipes, shelf);
    }

    public static MatchResult match(RecognizedItem item, List<AliasHit> aliases, List<Candidate> shortlist,
            Map<UUID, HabitStat> habits, List<RecipeRef> recipes, List<ShelfRef> shelf) {
        Map<UUID, ShelfRef> shelfByCatalog = new LinkedHashMap<>();
        Map<UUID, ShelfRef> shelfById = new LinkedHashMap<>();
        for (ShelfRef s : shelf) {
            shelfByCatalog.put(s.catalogId(), s);
            shelfById.put(s.pantryItemId(), s);
        }
        Map<UUID, RecipeRef> recipeById = new LinkedHashMap<>();
        for (RecipeRef r : recipes) {
            recipeById.put(r.id(), r);
        }

        MatchResult byAlias = decideByAlias(aliases, shelfById, recipeById, habits);
        if (byAlias != null) {
            return byAlias;
        }

        List<String> saids = new ArrayList<>();
        saids.add(item.name());
        saids.addAll(item.searchTerms());
        List<MatchOption> options = new ArrayList<>();
        for (Candidate c : shortlist) {
            ShelfRef onShelf = shelfByCatalog.get(c.food().getId());
            HabitStat habit = onShelf == null ? HabitStat.NONE : habits.getOrDefault(onShelf.pantryItemId(), HabitStat.NONE);
            options.add(new MatchOption(onShelf == null ? null : onShelf.pantryItemId(), c.food().getId(), null,
                c.food().getName(), c.score() + habitWeight(habit), habit));
        }
        for (RecipeRef r : recipes) {
            double lexical = saids.stream().mapToDouble(s -> PantryMatcher.score(s, r.name())).max().orElse(0);
            if (lexical <= 0) {
                continue;
            }
            HabitStat habit = habits.getOrDefault(r.id(), HabitStat.NONE);
            options.add(new MatchOption(null, null, r.id(), r.name(), lexical + habitWeight(habit), habit));
        }
        options.sort(Comparator.comparingDouble(MatchOption::score).reversed()
            .thenComparing(Comparator.comparingInt((MatchOption o) -> o.habit().logs()).reversed())
            .thenComparing((MatchOption o) -> o.pantryItemId() == null && o.recipeId() == null ? 1 : 0) // on the shelf / a recipe first
            .thenComparingInt(o -> o.name().length())
            .thenComparing(MatchOption::name)
            .thenComparing(o -> String.valueOf(o.pantryItemId() != null ? o.pantryItemId()
                : o.recipeId() != null ? o.recipeId() : o.catalogId())));

        if (options.isEmpty() || options.get(0).score() < LOW_MIN_SCORE) {
            return new MatchResult(null, Confidence.NONE, List.of());
        }
        MatchOption top = options.get(0);
        double second = options.size() > 1 ? options.get(1).score() : 0;
        if (top.score() >= HIGH_MIN_SCORE && top.score() - second >= HIGH_MIN_MARGIN) {
            return new MatchResult(top, Confidence.HIGH, List.of());
        }
        List<MatchOption> alternatives = new ArrayList<>(
            options.subList(1, Math.min(options.size(), 1 + MAX_ALTERNATIVES)));
        alternatives.add(new MatchOption(null, null, null, item.name(), 0, HabitStat.NONE)); // the estimate
        return new MatchResult(top, Confidence.LOW, List.copyOf(alternatives));
    }

    private static MatchResult decideByAlias(List<AliasHit> aliases, Map<UUID, ShelfRef> shelfById,
            Map<UUID, RecipeRef> recipeById, Map<UUID, HabitStat> habits) {
        List<AliasHit> usable = aliases.stream()
            .filter(a -> a.pantryItemId() != null ? shelfById.containsKey(a.pantryItemId()) : recipeById.containsKey(a.recipeId()))
            .sorted(Comparator.comparingInt(AliasHit::uses).reversed())
            .toList();
        if (usable.isEmpty()) {
            return null;
        }
        AliasHit lead = usable.get(0);
        int runnerUp = usable.size() > 1 ? usable.get(1).uses() : 0;
        if (lead.uses() < ALIAS_MIN_USES || lead.uses() < ALIAS_DOMINANCE * runnerUp) {
            return null;
        }
        if (lead.pantryItemId() != null) {
            ShelfRef s = shelfById.get(lead.pantryItemId());
            HabitStat habit = habits.getOrDefault(s.pantryItemId(), HabitStat.NONE);
            return new MatchResult(new MatchOption(s.pantryItemId(), s.catalogId(), null, s.name(), 1.0, habit),
                Confidence.HIGH, List.of());
        }
        RecipeRef r = recipeById.get(lead.recipeId());
        return new MatchResult(new MatchOption(null, null, r.id(), r.name(), 1.0,
            habits.getOrDefault(r.id(), HabitStat.NONE)), Confidence.HIGH, List.of());
    }

    private static double habitWeight(HabitStat habit) {
        return HABIT_LOG_WEIGHT * Math.min(1.0, (double) habit.logs() / HABIT_LOGS_CAP)
            + (habit.logsInSlot() > 0 ? HABIT_SLOT_BONUS : 0);
    }
}
