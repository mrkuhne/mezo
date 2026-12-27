package io.mrkuhne.mezo.feature.companion.eval;

import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * How one area of the app is driven by the full measurement (mezo-r36n9.534): chat, the day's messages, the long
 * texts, pattern findings, character, memory, internal decisions. One implementation per area in the {@code area}
 * package, picked up by {@link FullMeasureAreas}; its cases live in {@code eval/full-measure/cases/<area>.json}.
 *
 * <p>An implementation calls the same public entry point production calls, with the user already seeded and the clock
 * already on the case's day. It never calls a model on its own and never reads production data.
 */
public interface AreaCases {

    /** The area's name: the case file's name and the value of {@code -Dmezo.eval.area}. */
    String area();

    /** Every function key ({@code feature} or {@code feature/operation}) this area can run. */
    Set<String> features();

    /**
     * Function keys that are steps of another function's run (the planner and the follow-ups of a chat turn, the
     * critique and revision of a pattern finding). Every captured call under one of these keys becomes its own item
     * in that key's file, so a step is judged on its own without paying for a second run.
     */
    default Set<String> stages() {
        return Set.of();
    }

    /**
     * How long the user must make no model call before a case counts as finished. Longer for a function whose
     * after-the-answer work runs on its own pool with a time box (a chat turn's follow-ups and attribution: 15 s).
     */
    default Duration quiet(EvalCase c) {
        return Duration.ofSeconds(3);
    }

    /** Case-specific data on top of the persona, before the clock starts. Calls no generator. */
    default void prepare(EvalCase c, UUID user) {
    }

    /**
     * Runs the function once. Returns the text the user would get, a {@link Result} when there is more to hand the
     * judge, any other object (written as JSON), or {@code null} when the function decided to say nothing.
     */
    Object run(EvalCase c, UUID user);

    /** Whether the output matches {@code c.expected()}; {@code null} when the case has no single right answer. */
    default Boolean right(EvalCase c, Object output) {
        return null;
    }

    /**
     * An output with what the judge needs besides the model calls: deterministic checks, what tools returned, and the
     * app's own snapshot of the user's data.
     */
    record Result(Object output, Map<String, Object> check, List<ModelCompareItem.Lookup> lookups, String context) {

        public static Result of(Object output) {
            return new Result(output, Map.of(), null, null);
        }
    }
}
