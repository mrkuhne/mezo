package io.mrkuhne.mezo.feature.meal.service;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.meal.entity.WaterLogEntity;
import io.mrkuhne.mezo.feature.meal.repository.WaterLogRepository;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.time.LocalDate;
import java.util.List;
import java.util.TreeMap;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The water of a day as one fact (mezo-r36n9.585): the sips are logged one by one, the day is what counts. */
@Service
@RequiredArgsConstructor
public class WaterFactReader implements FactReader {

    private static final double ML_PER_LITRE = 1000.0;

    private final WaterLogRepository water;

    @Override
    public FactType type() {
        return FactType.WATER;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        return water.findByCreatedByAndLogDateBetweenAndDeletedFalseOrderByLogDateAscCreatedAtAsc(user, from, to).stream()
            .collect(Collectors.groupingBy(WaterLogEntity::getLogDate, TreeMap::new, Collectors.toList()))
            .entrySet().stream().map(e -> fact(e.getKey(), e.getValue())).toList();
    }

    private static LifeFact fact(LocalDate day, List<WaterLogEntity> rows) {
        int ml = rows.stream().mapToInt(WaterLogEntity::getAmountMl).sum();
        WaterLogEntity last = rows.getLast();
        return LifeFact.of(FactType.WATER, last.getId(), day)
            .headline("Víz: " + HuText.num(ml / ML_PER_LITRE, 1) + " l")
            .measure(Measure.WATER_ML, ml)
            .recordedAt(last.getCreatedAt())
            .build();
    }
}
