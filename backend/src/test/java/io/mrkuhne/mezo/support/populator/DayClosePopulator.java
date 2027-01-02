package io.mrkuhne.mezo.support.populator;

import io.mrkuhne.mezo.feature.dayclose.entity.DayCloseEntity;
import io.mrkuhne.mezo.feature.dayclose.repository.DayCloseRepository;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.test.context.TestComponent;

/** Test data factory for a closed day (mezo-r36n9.585). */
@TestComponent
@RequiredArgsConstructor
public class DayClosePopulator {

    private final DayCloseRepository repository;

    public DayCloseEntity close(UUID owner, LocalDate day, int dayRating, Integer eveningEnergy, String goalText,
        String goalOutcome) {
        DayCloseEntity e = new DayCloseEntity();
        e.setCreatedBy(owner);
        e.setCloseDate(day);
        e.setClosedAt(Instant.parse(day + "T20:30:00Z"));
        e.setDayRating(dayRating);
        e.setEveningEnergy(eveningEnergy);
        e.setGoalText(goalText);
        e.setGoalOutcome(goalOutcome);
        e.setClientRef(UUID.randomUUID());
        return repository.saveAndFlush(e);
    }
}
