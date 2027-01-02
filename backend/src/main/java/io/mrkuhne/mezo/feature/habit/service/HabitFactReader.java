package io.mrkuhne.mezo.feature.habit.service;

import io.mrkuhne.mezo.feature.habit.entity.HabitDayEntity;
import io.mrkuhne.mezo.feature.habit.entity.HabitDefEntity;
import io.mrkuhne.mezo.feature.habit.repository.HabitDayRepository;
import io.mrkuhne.mezo.feature.habit.repository.HabitDefRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.FactStatus;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.lifelog.service.OwnerClock;
import java.time.LocalDate;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The habits done or missed as facts (mezo-r36n9.585); one that is still open says nothing yet. */
@Service
@RequiredArgsConstructor
public class HabitFactReader implements FactReader {

    private final HabitDayRepository days;
    private final HabitDefRepository defs;
    private final OwnerClock ownerClock;

    @Override
    public FactType type() {
        return FactType.HABIT;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        List<HabitDayEntity> settled = days.findByCreatedByAndHabitDateBetween(user, from, to).stream()
            .filter(d -> !HabitDayEntity.STATUS_PENDING.equals(d.getStatus()))
            .sorted(Comparator.comparing(HabitDayEntity::getHabitDate).thenComparing(HabitDayEntity::getHabitKey))
            .toList();
        if (settled.isEmpty()) {
            return List.of();
        }
        Map<String, String> titles = defs.findByCreatedByAndDeletedFalseOrderByPositionAsc(user).stream()
            .collect(Collectors.toMap(HabitDefEntity::getHabitKey, HabitDefEntity::getTitle, (a, b) -> a));
        return settled.stream().map(d -> fact(d, titles)).toList();
    }

    private LifeFact fact(HabitDayEntity d, Map<String, String> titles) {
        boolean done = HabitDayEntity.STATUS_DONE.equals(d.getStatus());
        return LifeFact.of(FactType.HABIT, d.getId(), d.getHabitDate())
            .at(done ? ownerClock.timeOn(d.getHabitDate(), d.getDoneAt()) : null)
            .status(done ? FactStatus.DONE : FactStatus.SKIPPED)
            .headline("Szokás " + (done ? "megvolt" : "kimaradt") + ": "
                + titles.getOrDefault(d.getHabitKey(), "egy azóta törölt szokás"))
            .measure(Measure.DONE, done ? 1 : 0)
            .settled(!done || HabitDayEntity.SOURCE_DERIVED.equals(d.getSource()))
            .recordedAt(d.getCreatedAt())
            .build();
    }
}
