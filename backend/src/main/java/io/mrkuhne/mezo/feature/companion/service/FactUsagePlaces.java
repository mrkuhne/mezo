package io.mrkuhne.mezo.feature.companion.service;

/**
 * The owner-facing "where did Boop use this fact" place of one retrieval run (mezo-r36n9.319). One
 * mapping for both the per-place counts and the recent picks.
 */
public final class FactUsagePlaces {

    public static final String MORNING = "morning";
    public static final String CHAT = "chat";
    public static final String WEEKLY = "weekly";
    public static final String LEARNING = "learning";
    public static final String BACKGROUND = "background";
    public static final String DAY_SUMMARY = "daySummary";

    /** Raw-query prefix of the nightly day-summary's own retrieval (an EXTRACTION run). */
    public static final String DAY_SUMMARY_QUERY_PREFIX = "NAPI ÖSSZEFOGLALÓ";

    private FactUsagePlaces() {}

    public static String of(String consumerPolicy) {
        return of(consumerPolicy, null);
    }

    public static String of(String consumerPolicy, String rawQuery) {
        if (consumerPolicy == null) {
            return BACKGROUND;
        }
        return switch (consumerPolicy) {
            case "MORNING_BRIEFING" -> MORNING;
            case "CHAT_AMBIENT" -> CHAT;
            case "WEEKLY_MEMOIR" -> WEEKLY;
            case "EXTRACTION" -> rawQuery != null && rawQuery.startsWith(DAY_SUMMARY_QUERY_PREFIX)
                    ? DAY_SUMMARY : LEARNING;
            default -> BACKGROUND;
        };
    }
}
