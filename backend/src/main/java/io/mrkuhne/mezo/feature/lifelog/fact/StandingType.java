package io.mrkuhne.mezo.feature.lifelog.fact;

import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/**
 * What holds for longer than a day (mezo-r36n9.585, spec §5.1): who the owner is, what they are after, and the plans
 * they live by. A change of one is a „standing” change: open days read it at once, closed days keep their text.
 */
public enum StandingType {
    PROFILE("profil", "biometric_profile", "sensitivity_profile"),
    GOAL("testsúlycél", "goal", "goal_plan_link"),
    TARGETS("napi étkezési cél", "fuel_settings", "diet_settings", "kaja_goal_override"),
    SEASON("évad", "season", "season_revision", "season_allowed_recipe", "season_staple", "season_experiment",
        "season_menu_week", "season_menu_meal"),
    MESOCYCLE("edzésblokk", "mesocycle", "exercise"),
    RUNNING_BLOCK("futóblokk", "running_block"),
    /** The usual hours of the week; what is planned for a day is {@link FactType#PLANNED_SESSION}, which owns the tables. */
    TRAINING_TIMES("szokásos edzésidők"),
    PROTOCOL("étrend-kiegészítő rend", "protocol", "protocol_item"),
    MEDICATION("gyógyszer", "medication"),
    SLEEP_GOAL("alváscél", "sleep_goal"),
    LIFE_GOALS("életcélok", "life_goal", "life_goal_pillar"),
    CREED("hitvallás", "intention_creed"),
    /** Worked out from the weigh-ins, so it has no table of its own. */
    WEIGHT_TREND("súlytrend"),
    /** A running recovery period, or the way back after one: worked out from its days and the workouts since. */
    RECOVERY("kímélő mód"),
    /** How much the day can take: worked out from the facts, so it has no table of its own. */
    CAPACITY("napi teherbírás");

    private final String label;
    private final Set<String> tables;

    StandingType(String label, String... tables) {
        this.label = label;
        this.tables = java.util.Collections.unmodifiableSet(new LinkedHashSet<>(List.of(tables)));
    }

    public String label() {
        return label;
    }

    public Set<String> tables() {
        return tables;
    }
}
