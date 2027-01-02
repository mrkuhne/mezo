package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentDayEntity;
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentEntity;
import io.mrkuhne.mezo.feature.proactive.repository.ExperimentDayRepository;
import io.mrkuhne.mezo.feature.proactive.repository.ExperimentRepository;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Whether the owner did the running experiment's step that day, as facts (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class ExperimentDayFactReader implements FactReader {

    private final ExperimentDayRepository days;
    private final ExperimentRepository experiments;

    @Override
    public FactType type() {
        return FactType.EXPERIMENT_DAY;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        List<ExperimentDayEntity> rows =
            days.findByCreatedByAndDayBetweenAndDeletedFalseOrderByDayAsc(user, from, to);
        if (rows.isEmpty()) {
            return List.of();
        }
        Map<UUID, String> titles = experiments.findAllById(rows.stream().map(ExperimentDayEntity::getExperimentId)
                .distinct().toList()).stream()
            .collect(Collectors.toMap(ExperimentEntity::getId, ExperimentEntity::getTitle));
        return rows.stream().filter(d -> titles.containsKey(d.getExperimentId()))
            .map(d -> LifeFact.of(FactType.EXPERIMENT_DAY, d.getId(), d.getDay())
                .headline("Kísérlet napja (" + titles.get(d.getExperimentId()) + "): "
                    + (d.isDid() ? "megcsinálta" : "nem csinálta meg"))
                .measure(Measure.DONE, d.isDid() ? 1 : 0)
                .recordedAt(d.getCreatedAt())
                .build()).toList();
    }
}
