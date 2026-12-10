package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.biometrics.checkin.entity.CheckInEntity;
import io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInRepository;
import io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepLogEntity;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * One value per day for the metrics a council experiment can measure (Szakértők, mezo-r36n9.362). Unlike
 * {@link MetricWindowEvaluator} (a window average against a baseline) this answers „what was the value on that day?”,
 * which the result rule needs to split the days into „Igen” and „Nem”. Deterministic, LLM-free; an empty answer is
 * honest („no data that day”), never a zero.
 *
 * <p>{@code sleep_log.date} is the WAKE day (Apple Health nights land on the day he woke up), so the value of day
 * {@code d} is the night that ended on {@code d}.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.PROACTIVE_SWITCH},
        havingValue = "true")
public class DailyMetricReader {

    public static final String SLEEP_AVG = "sleep_avg";
    public static final String SLEEP_QUALITY = "sleep_quality";
    public static final String ENERGY = "energy";
    /** The closed set an expert can pick from (builder's call 6: weight and training volume are not per-day values). */
    public static final List<String> METRICS = List.of(SLEEP_AVG, SLEEP_QUALITY, ENERGY);

    private static final String STATE_DONE = "done";

    private final SleepLogRepository sleepLogs;
    private final CheckInRepository checkIns;

    public static boolean supported(String metric) {
        return METRICS.contains(metric);
    }

    /** „alvás (óra)”, „alvásminőség”, „energia” — what the card says it measures. */
    public static String label(String metric) {
        return switch (metric) {
            case SLEEP_AVG -> "alvás (óra)";
            case SLEEP_QUALITY -> "alvásminőség";
            case ENERGY -> "energia";
            default -> metric;
        };
    }

    /** The value of {@code day}, empty when nothing was recorded for it. */
    public Optional<BigDecimal> value(UUID owner, String metric, LocalDate day) {
        return Optional.ofNullable(values(owner, metric, day, day).get(day));
    }

    /** Every day of {@code [from, to]} that has a value, with it — one read per metric, not one per day. */
    public java.util.Map<LocalDate, BigDecimal> values(UUID owner, String metric, LocalDate from, LocalDate to) {
        return switch (metric) {
            case SLEEP_AVG -> sleepMeans(owner, from, to, SleepLogEntity::getDurationH);
            case SLEEP_QUALITY -> sleepMeans(owner, from, to,
                    s -> s.getQuality() == null ? null : BigDecimal.valueOf(s.getQuality()));
            case ENERGY -> energyMeans(owner, from, to);
            default -> java.util.Map.of();
        };
    }

    /** How many days of {@code [from, to]} have a value. */
    public int coveredDays(UUID owner, String metric, LocalDate from, LocalDate to) {
        return values(owner, metric, from, to).size();
    }

    private java.util.Map<LocalDate, BigDecimal> sleepMeans(UUID owner, LocalDate from, LocalDate to,
                                                             Function<SleepLogEntity, BigDecimal> field) {
        return sleepLogs.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(owner, from, to).stream()
                .filter(s -> field.apply(s) != null)
                .collect(Collectors.groupingBy(SleepLogEntity::getDate,
                        Collectors.collectingAndThen(Collectors.mapping(field, Collectors.toList()), DailyMetricReader::mean)));
    }

    private java.util.Map<LocalDate, BigDecimal> energyMeans(UUID owner, LocalDate from, LocalDate to) {
        return checkIns.findByCreatedByAndDeletedFalseAndDateBetween(owner, from, to).stream()
                .filter(c -> STATE_DONE.equals(c.getState()) && c.getEnergy() != null)
                .collect(Collectors.groupingBy(CheckInEntity::getDate,
                        Collectors.collectingAndThen(
                                Collectors.mapping(c -> BigDecimal.valueOf(c.getEnergy()), Collectors.toList()),
                                DailyMetricReader::mean)));
    }

    private static BigDecimal mean(List<BigDecimal> values) {
        return values.stream().reduce(BigDecimal.ZERO, BigDecimal::add)
                .divide(BigDecimal.valueOf(values.size()), 2, RoundingMode.HALF_UP);
    }
}
