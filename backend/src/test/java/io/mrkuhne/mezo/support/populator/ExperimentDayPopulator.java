package io.mrkuhne.mezo.support.populator;

import io.mrkuhne.mezo.feature.proactive.entity.ExperimentDayEntity;
import io.mrkuhne.mezo.feature.proactive.repository.ExperimentDayRepository;
import java.time.LocalDate;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.test.context.TestComponent;

/** Test data factory for one answered day of an experiment (mezo-r36n9.585). */
@TestComponent
@RequiredArgsConstructor
public class ExperimentDayPopulator {

    private final ExperimentDayRepository repository;

    public ExperimentDayEntity day(UUID owner, UUID experimentId, LocalDate day, boolean did) {
        ExperimentDayEntity e = new ExperimentDayEntity();
        e.setCreatedBy(owner);
        e.setExperimentId(experimentId);
        e.setDay(day);
        e.setDid(did);
        return repository.saveAndFlush(e);
    }
}
