package io.mrkuhne.mezo.support.populator;

import io.mrkuhne.mezo.feature.biometrics.sleep.entity.DaytimeSleepEntity;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.DaytimeSleepRepository;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.test.context.TestComponent;

/** Test data factory for the DaytimeSleep aggregate (mezo-r36n9.618). */
@TestComponent
@RequiredArgsConstructor
public class DaytimeSleepPopulator {

    private final DaytimeSleepRepository repository;

    public DaytimeSleepEntity createDaytimeSleep(UUID owner, LocalDate date, String start, String end, int asleepMin) {
        DaytimeSleepEntity e = new DaytimeSleepEntity();
        e.setCreatedBy(owner);
        e.setDate(date);
        e.setStartTime(LocalTime.parse(start));
        e.setEndTime(LocalTime.parse(end));
        e.setAsleepMin(asleepMin);
        e.setSourceApp("Oura");
        return repository.saveAndFlush(e);
    }
}
