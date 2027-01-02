package io.mrkuhne.mezo.support.populator;

import io.mrkuhne.mezo.feature.daymarker.entity.DayMarkerEntity;
import io.mrkuhne.mezo.feature.daymarker.repository.DayMarkerRepository;
import java.time.LocalDate;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.test.context.TestComponent;

/** Test data factory for a day marker: coffee or alcohol (mezo-r36n9.585). */
@TestComponent
@RequiredArgsConstructor
public class DayMarkerPopulator {

    private final DayMarkerRepository repository;

    public DayMarkerEntity marker(UUID owner, LocalDate day, String kind, int count) {
        DayMarkerEntity e = new DayMarkerEntity();
        e.setCreatedBy(owner);
        e.setMarkerDate(day);
        e.setKind(kind);
        e.setCount(count);
        return repository.saveAndFlush(e);
    }
}
