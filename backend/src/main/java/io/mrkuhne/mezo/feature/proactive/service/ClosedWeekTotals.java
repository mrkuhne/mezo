package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.api.dto.FuelDayResponse;
import io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepLogEntity;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository;
import io.mrkuhne.mezo.feature.biometrics.weight.repository.WeightLogRepository;
import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import io.mrkuhne.mezo.feature.companion.tools.TrainTools;
import io.mrkuhne.mezo.feature.meal.service.FuelDayService;
import io.mrkuhne.mezo.feature.train.entity.SportSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.RunSessionLogRepository;
import io.mrkuhne.mezo.feature.train.repository.SportSessionRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.feature.train.service.SportKindNames;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.TreeMap;
import java.util.stream.Collectors;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/** The closed week counted in code, so the weekly suggestion never counts or averages itself (mezo-r36n9.573). */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.PROACTIVE_SWITCH},
        havingValue = "true")
class ClosedWeekTotals {

    private final WorkoutSessionRepository workouts;
    private final SportSessionRepository sports;
    private final RunSessionLogRepository runs;
    private final SleepLogRepository sleeps;
    private final WeightLogRepository weights;
    private final FuelDayService fuel;

    String render(UUID userId, LocalDate from, LocalDate to) {
        var sport = sports.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(userId, from, to);
        long sportRuns = sport.stream().filter(s -> TrainTools.SPORT_RUNNING.equals(s.getSport())).count();
        long runCount = sportRuns
                + runs.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(userId, from, to).size();
        int gym = workouts.findDoneInstancesBetween(userId, from, to).size();
        long otherSport = sport.size() - sportRuns;
        var text = new StringBuilder("A HÉT ÖSSZESÍTVE (csak a beírt adatokból):\n");
        text.append(gym + runCount + otherSport == 0 ? "- edzés: egy sincs beírva\n"
                : "- gym-edzés: " + gym + "; futás: " + runCount + "; egyéb sport: " + otherSport + " alkalom" + kinds(sport) + "\n");
        text.append(weight(userId, from, to));
        List<BigDecimal> hours = sleeps.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(userId, from, to)
                .stream().map(SleepLogEntity::getDurationH).filter(Objects::nonNull).toList();
        text.append("- alvás: ").append(hours.isEmpty() ? "nincs adat"
                : "átlag " + ToolText.huHours(average(hours, 1)) + " óra (" + hours.size() + " beírt éjszaka)").append('\n');
        List<FuelDayResponse> days = new ArrayList<>();
        for (LocalDate date = from; !date.isAfter(to); date = date.plusDays(1)) {
            FuelDayResponse day = fuel.getDay(userId, date);
            // an empty day is an unlogged one, and a sick day has no target to measure against
            if (day.getFuelMode() != FuelDayResponse.FuelModeEnum.GUIDANCE
                    && day.getConsumed().getKcal() != null && day.getConsumed().getKcal().signum() > 0) {
                days.add(day);
            }
        }
        if (days.isEmpty()) {
            return text.append("- étkezés: nincs beírt nap\n").toString();
        }
        return text.append("- étkezés (").append(days.size()).append(" beírt nap átlaga): ")
                .append(ToolText.num(average(days.stream().map(d -> d.getConsumed().getKcal()).toList(), 0)))
                .append(" kcal (cél ")
                .append(ToolText.num(average(days.stream().map(d -> d.getTargets().getKcal()).toList(), 0)))
                .append("), fehérje ")
                .append(ToolText.num(average(days.stream().map(d -> d.getConsumed().getP()).toList(), 0)))
                .append(" g (cél ")
                .append(ToolText.num(average(days.stream().map(d -> d.getTargets().getP()).toList(), 0)))
                .append(" g)\n").toString();
    }

    /** " (séta, 95 perc; síelés, 140 perc)" — which sports the count is made of, with their minutes. */
    private static String kinds(List<SportSessionEntity> sport) {
        Map<String, Integer> minutes = new TreeMap<>();
        sport.stream().filter(s -> !TrainTools.SPORT_RUNNING.equals(s.getSport())).forEach(s -> minutes.merge(
                SportKindNames.of(s.getSport()), s.getDurationMin() == null ? 0 : s.getDurationMin(), Integer::sum));
        return minutes.isEmpty() ? "" : minutes.entrySet().stream()
                .map(e -> e.getKey() + (e.getValue() == 0 ? "" : ", " + e.getValue() + " perc"))
                .collect(Collectors.joining("; ", " (", ")"));
    }

    /** The week's own weigh-ins: without them the all-time weekly pace is read as what this week did. */
    private String weight(UUID userId, LocalDate from, LocalDate to) {
        var measured = weights.findByCreatedByAndDeletedFalseAndDateGreaterThanEqualOrderByDateDesc(userId, from)
                .stream().filter(w -> !w.getDate().isAfter(to)).toList();
        if (measured.isEmpty()) {
            return "- súly: a héten nincs mérés\n";
        }
        String last = ToolText.huWeight(measured.getFirst().getWeightKg()) + " kg";
        if (measured.size() == 1) {
            return "- súly: a héten egy mérés, " + last + " (a hét változása ebből nem derül ki)\n";
        }
        // every value: with the first and the last alone the model filled in the ones between
        String all = measured.reversed().stream()
                .map(w -> FeedDays.weekday(w.getDate()) + " " + ToolText.huWeight(w.getWeightKg()))
                .collect(Collectors.joining(", "));
        int change = measured.getFirst().getWeightKg().compareTo(measured.getLast().getWeightKg());
        return "- súly (kg): " + all + "; az első méréstől az utolsóig "
                + (change == 0 ? "nem változott" : change > 0 ? "nőtt" : "csökkent") + "\n";
    }

    private static BigDecimal average(List<BigDecimal> values, int decimals) {
        return values.stream().filter(Objects::nonNull).reduce(BigDecimal.ZERO, BigDecimal::add)
                .divide(BigDecimal.valueOf(values.size()), decimals, RoundingMode.HALF_UP);
    }
}
