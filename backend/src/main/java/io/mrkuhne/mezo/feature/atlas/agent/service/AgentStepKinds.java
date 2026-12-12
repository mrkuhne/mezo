package io.mrkuhne.mezo.feature.atlas.agent.service;

import java.util.Map;
import java.util.Set;

/**
 * What a plan knows about each card type it may contain: the coded impact class and whether the type really takes
 * itself back. A type that is not listed is never promised an undo. The registry is checked against every handler
 * by a test (a handler whose {@code execute} returns empty undo data must not be listed as reversible).
 */
public final class AgentStepKinds {

    public static final String ADDS_ENTRY = "adds_entry";
    public static final String CHANGES_SCHEDULE = "changes_schedule";
    public static final String CHANGES_PLAN = "changes_plan";
    public static final String CHANGES_STATE = "changes_state";

    /** Types that write nothing ({@code open_screen}, {@code rutin}) or are the plan itself: never a step. */
    static final Set<String> NOT_A_STEP = Set.of("agent_plan", "open_screen", "rutin");

    private static final Map<String, String> IMPACT = Map.ofEntries(
        Map.entry("water", ADDS_ENTRY), Map.entry("weight", ADDS_ENTRY), Map.entry("journal", ADDS_ENTRY),
        Map.entry("checkin", ADDS_ENTRY), Map.entry("day_close", ADDS_ENTRY), Map.entry("meal", ADDS_ENTRY),
        Map.entry("sport", ADDS_ENTRY), Map.entry("tick", ADDS_ENTRY), Map.entry("pantry", ADDS_ENTRY),
        Map.entry("move_workout", CHANGES_SCHEDULE), Map.entry("workout_time", CHANGES_SCHEDULE),
        Map.entry("skip_workout", CHANGES_SCHEDULE), Map.entry("skip_meal", CHANGES_SCHEDULE),
        Map.entry("sport_event", CHANGES_SCHEDULE),
        Map.entry("habit", CHANGES_PLAN), Map.entry("experiment", CHANGES_PLAN), Map.entry("recipe", CHANGES_PLAN),
        Map.entry("menu", CHANGES_PLAN), Map.entry("supplement", CHANGES_PLAN),
        Map.entry("recovery", CHANGES_STATE), Map.entry("food_settings", CHANGES_STATE), Map.entry("fix", CHANGES_STATE),
        Map.entry("remove", CHANGES_STATE));

    /** Every type above takes itself back through its own handler's undo. */
    private static final Set<String> REVERSIBLE = IMPACT.keySet();

    private AgentStepKinds() {
    }

    public static boolean mayBeStep(String type) {
        return type != null && !NOT_A_STEP.contains(type);
    }

    public static String impact(String type) {
        return IMPACT.getOrDefault(type, CHANGES_STATE);
    }

    public static boolean reversible(String type) {
        return REVERSIBLE.contains(type);
    }

    public static Set<String> known() {
        return IMPACT.keySet();
    }
}
