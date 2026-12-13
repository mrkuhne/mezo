package io.mrkuhne.mezo.feature.atlas.review.model;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * Everything a review says, as plain computed facts of one period (no language, no wording). The scene builder turns
 * these into texts and blocks; the input hash of a stored storyboard is taken over them. Every collection is ordered
 * deterministically so the same data always renders the same text.
 */
public record ReviewFacts(
    ReviewPeriod period,
    ReviewPeriod previous,
    int daysWithData,
    List<MetricFact> metrics,
    List<String> switchedOffDomains,
    List<ReviewMetric> thinMetrics,
    SessionFact sessions,
    List<DayScorePoint> dayScores,
    List<EventFact> events,
    List<MedalFact> medals,
    List<StreakFact> streaks,
    List<DiscoveryFact> discoveries,
    List<ExperimentFact> experiments,
    List<RoutineFact> routines,
    List<QuoteFact> quotes,
    UpcomingFact upcoming,
    int pausedDays
) {

    /** One metric over the period against the previous equal period and his own baseline. */
    public record MetricFact(ReviewMetric metric, int n, double coverage, double mean, int prevN, Double prevMean,
                             Double changePct, String direction, String standing, Double baselineMean,
                             Double baselineSd, int baselineN, Double standardizedChange, Double zOfMean,
                             Map<LocalDate, Double> series, Map<LocalDate, Double> prevSeries, double prevCoverage) {
    }

    /** Training sessions logged in the period (gym and sport together) and in the previous one. */
    public record SessionFact(int count, int minutes, int activeDays, int prevCount, int prevMinutes,
                              Map<LocalDate, Integer> countByDay) {
    }

    public record DayScorePoint(LocalDate date, int score) {
    }

    /**
     * A moment of the period. {@code type}: best_day, hardest_day, record, recovery (category in {@code subject}),
     * gap, routine_started, routine_lapsed. {@code value} is a score, a number of days or a count.
     */
    public record EventFact(String type, LocalDate date, LocalDate endDate, String subject, Double value) {
    }

    public record MedalFact(LocalDate date, String type, String exercise, double value, String unit) {
    }

    /** A routine whose streak crossed a threshold during the period. */
    public record StreakFact(String routine, int days) {
    }

    /** {@code state}: listable (became visible in the period), confirmed, rejected, monitoring (the owner answered it). */
    public record DiscoveryFact(UUID id, String origin, String title, String state, Double r, Integer n, LocalDate date) {
    }

    /** One finished experiment. {@code store} is proactive, season or atlas (the owner's personal experiments). */
    public record ExperimentFact(UUID id, String store, String title, String hypothesis, LocalDate from, LocalDate to,
                                 String verdict, Double adherence, String decision, String metric,
                                 List<SignalFact> signals) {
    }

    public record SignalFact(String key, Double before, Double after, int nBefore, int nAfter, Double cliffsDelta) {
    }

    public record RoutineFact(String name, int doneDays, int plannedDays, int streak, Map<LocalDate, String> states) {
    }

    /** The owner's own words. {@code source}: journal or day_close. */
    public record QuoteFact(LocalDate date, String source, String text) {
    }

    /** What lies ahead: planned sessions, running experiments and the weakest covered area. */
    public record UpcomingFact(LocalDate from, LocalDate to, int plannedSessions, List<String> runningExperiments,
                               ReviewMetric weakest, String weakestStanding) {
    }

    public boolean hasData() {
        return daysWithData > 0;
    }
}
