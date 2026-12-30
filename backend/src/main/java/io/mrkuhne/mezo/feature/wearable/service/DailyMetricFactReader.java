package io.mrkuhne.mezo.feature.wearable.service;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.wearable.entity.DailyMetricEntity;
import io.mrkuhne.mezo.feature.wearable.repository.DailyMetricRepository;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The watch's figures of a day as one fact (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class DailyMetricFactReader implements FactReader {

    private static final int METRES_PER_KM = 1000;

    private final DailyMetricRepository metrics;

    @Override
    public FactType type() {
        return FactType.DAILY_METRIC;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        return metrics.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDate(user, from, to).stream()
            .map(DailyMetricFactReader::fact).filter(f -> !f.measures().isEmpty()).toList();
    }

    private static LifeFact fact(DailyMetricEntity m) {
        List<String> main = new ArrayList<>();
        if (m.getSteps() != null) {
            main.add(HuText.grouped(m.getSteps()) + " lépés");
        }
        add(main, "nyugalmi pulzus ", m.getRestingHr(), "");
        add(main, "", m.getActiveKcal(), " aktív kcal");
        List<String> more = new ArrayList<>();
        add(more, "", m.getExerciseMin(), " perc mozgás");
        if (m.getDistanceM() != null) {
            more.add(HuText.num(m.getDistanceM().doubleValue() / METRES_PER_KM, 1) + " km");
        }
        add(more, "átlagpulzus ", m.getAvgHr(), "");
        add(more, "legmagasabb pulzus ", m.getMaxHr(), "");
        add(more, "sétáló pulzus ", m.getWalkingHr(), "");
        add(more, "pulzusváltozékonyság ", m.getHrvMs(), " ms");
        add(more, "légzésszám ", m.getRespRate(), "");
        add(more, "véroxigén ", m.getSpo2Pct(), "%");
        add(more, "állóképességi érték ", m.getVo2max(), "");
        add(more, "csuklóhőmérséklet ", m.getWristTempC(), " °C");
        add(more, "", m.getDaylightMin(), " perc napfény");
        add(more, "", m.getMindfulMin(), " perc meditáció");
        return LifeFact.of(FactType.DAILY_METRIC, m.getId(), m.getDate())
            .headline("Napi óraadat: " + String.join(", ", main.isEmpty() ? more : main))
            .detail(main.isEmpty() ? "" : String.join(", ", more))
            .measure(Measure.STEPS, m.getSteps())
            .measure(Measure.RESTING_HR, m.getRestingHr())
            .measure(Measure.ACTIVE_KCAL, m.getActiveKcal())
            .measure(Measure.EXERCISE_MIN, m.getExerciseMin())
            .measure(Measure.DISTANCE_M, m.getDistanceM())
            .measure(Measure.AVG_HR, m.getAvgHr())
            .measure(Measure.HRV_MS, m.getHrvMs())
            .recordedAt(m.getCreatedAt())
            .build();
    }

    private static void add(List<String> parts, String before, Number value, String after) {
        if (value != null) {
            parts.add(before + (value instanceof BigDecimal d ? HuText.num(d) : value instanceof Double d
                ? HuText.num(d, 1) : value.toString()) + after);
        }
    }
}
