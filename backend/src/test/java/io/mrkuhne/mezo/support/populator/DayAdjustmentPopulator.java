package io.mrkuhne.mezo.support.populator;

import io.mrkuhne.mezo.feature.capacity.entity.DayAdjustmentEntity;
import io.mrkuhne.mezo.feature.capacity.repository.DayAdjustmentRepository;
import java.time.LocalDate;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.test.context.TestComponent;

/** Test data factory for one accepted change of a day (mezo-r36n9.585). */
@TestComponent
@RequiredArgsConstructor
public class DayAdjustmentPopulator {

    private final DayAdjustmentRepository repository;

    public DayAdjustmentEntity adjustment(UUID owner, LocalDate day, String kind, String state,
        Map<String, Object> payload) {
        DayAdjustmentEntity e = new DayAdjustmentEntity();
        e.setCreatedBy(owner);
        e.setDate(day);
        e.setKind(kind);
        e.setState(state);
        e.setPayload(payload);
        e.setBundleId(UUID.randomUUID());
        e.setClientRef(UUID.randomUUID());
        return repository.saveAndFlush(e);
    }
}
