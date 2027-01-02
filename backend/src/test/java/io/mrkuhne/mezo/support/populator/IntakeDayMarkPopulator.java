package io.mrkuhne.mezo.support.populator;

import io.mrkuhne.mezo.feature.goal.entity.IntakeDayMarkEntity;
import io.mrkuhne.mezo.feature.goal.repository.IntakeDayMarkRepository;
import java.time.LocalDate;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.test.context.TestComponent;

/** Test data factory for the owner's mark on how completely a day's food was logged (mezo-r36n9.585). */
@TestComponent
@RequiredArgsConstructor
public class IntakeDayMarkPopulator {

    private final IntakeDayMarkRepository repository;

    public IntakeDayMarkEntity mark(UUID owner, LocalDate day, String status) {
        IntakeDayMarkEntity e = new IntakeDayMarkEntity();
        e.setCreatedBy(owner);
        e.setDay(day);
        e.setStatus(status);
        return repository.saveAndFlush(e);
    }
}
