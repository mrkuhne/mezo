package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.api.dto.FuelDayResponse;
import io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepLogEntity;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository;
import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import io.mrkuhne.mezo.feature.companion.tools.TrainTools;
import io.mrkuhne.mezo.feature.meal.service.FuelDayService;
import io.mrkuhne.mezo.feature.train.repository.RunSessionLogRepository;
import io.mrkuhne.mezo.feature.train.repository.SportSessionRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Objects;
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
    private final FuelDayService fuel;

    String render(UUID userId, LocalDate from, LocalDate to) {
        var sport = sports.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(userId, from, to);
        long sportRuns = sport.stream().filter(s -> TrainTools.SPORT_RUNNING.equals(s.getSport())).count();
        long runCount = sportRuns
                + runs.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(userId, from, to).size();
        var text = new StringBuilder("A HÉT ÖSSZESÍTVE (csak a beírt adatokból):\n- gym-edzés: ")
                .append(workouts.findDoneInstancesBetween(userId, from, to).size())
                .append("; futás: ").append(runCount)
                .append("; egyéb sport: ").append(sport.size() - sportRuns).append(" alkalom\n");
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

    private static BigDecimal average(List<BigDecimal> values, int decimals) {
        return values.stream().filter(Objects::nonNull).reduce(BigDecimal.ZERO, BigDecimal::add)
                .divide(BigDecimal.valueOf(values.size()), decimals, RoundingMode.HALF_UP);
    }
}
