package io.mrkuhne.mezo.feature.companion.service;

import java.util.Locale;
import java.util.Map;
import java.util.regex.Pattern;

/**
 * mezo-r36n9.382 — owner 2026-12-11: „Igen, mindig keressen”. The same „Mit beszéltünk a röpiről?” searched once
 * and not the second time: the ambient recall already held the first answer, so the planner ruled no data needed
 * and Boop retold its own old summary. A question about earlier talks or memories therefore always runs
 * {@code search_personal_memory}, whatever the planner said.
 */
public final class PastRecall {

    static final String TOOL = "search_personal_memory";
    static final String WHY = "A kérdés korábbi beszélgetésre vagy emlékre vonatkozik, ezért mindig utánanézek.";

    private static final Pattern PAST = Pattern.compile(
        "besz[eé]lt[uü]nk|besz[eé]lgett[uü]nk|eml[eé]kszel|eml[eé]keid|eml[eé]keim"
            + "|mondtam|mes[eé]ltem|eml[ií]tettem|[ií]rtam|kor[aá]bban|m[uú]ltkor|legut[oó]bb(?![a-záéíóöőúüű])");

    private PastRecall() {}

    public static boolean asksAboutPast(String message) {
        return message != null && PAST.matcher(message.toLowerCase(Locale.ROOT)).find();
    }

    /** The forced step: the question itself is the search, the planner's own wording is not needed. */
    static TurnPlan.PlanStep step(String message) {
        return new TurnPlan.PlanStep(TOOL, Map.of("query", message.strip()), WHY);
    }
}
