package io.mrkuhne.mezo.support.populator;

import io.mrkuhne.mezo.feature.train.entity.ExerciseDiscomfortEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseDiscomfortRepository;
import java.time.LocalDate;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.test.context.TestComponent;

/** Test data factory for an exercise that hurt (mezo-r36n9.585). */
@TestComponent
@RequiredArgsConstructor
public class ExerciseDiscomfortPopulator {

    private final ExerciseDiscomfortRepository repository;

    public ExerciseDiscomfortEntity discomfort(UUID owner, LocalDate day, String identityKey) {
        ExerciseDiscomfortEntity e = new ExerciseDiscomfortEntity();
        e.setCreatedBy(owner);
        e.setNotedOn(day);
        e.setIdentityKey(identityKey);
        return repository.saveAndFlush(e);
    }
}
