package io.mrkuhne.mezo.feature.wearable.service;

import io.mrkuhne.mezo.feature.lifelog.fact.FactStatus;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.lifelog.service.OwnerClock;
import io.mrkuhne.mezo.feature.wearable.entity.CalendarEventEntity;
import io.mrkuhne.mezo.feature.wearable.repository.CalendarEventRepository;
import java.time.Duration;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The calendar's busy times as facts (mezo-r36n9.585): when and how long, never the title. */
@Service
@RequiredArgsConstructor
public class CalendarEventFactReader implements FactReader {

    private final CalendarEventRepository events;
    private final OwnerClock ownerClock;

    @Override
    public FactType type() {
        return FactType.CALENDAR_EVENT;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        return events.findByCreatedByAndDeletedFalseAndDateBetweenOrderByStartAt(user, from, to).stream()
            .map(this::fact).toList();
    }

    private LifeFact fact(CalendarEventEntity e) {
        Long minutes = e.isAllDay() || e.getStartAt() == null || e.getEndAt() == null ? null
            : Duration.between(e.getStartAt(), e.getEndAt()).toMinutes();
        return LifeFact.of(FactType.CALENDAR_EVENT, e.getId(), e.getDate())
            .at(e.isAllDay() ? null : ownerClock.timeOn(e.getDate(), e.getStartAt()))
            .status(FactStatus.PLANNED)
            .headline("Naptári elfoglaltság, " + (minutes == null ? "egész nap" : minutes + " perc"))
            .measure(Measure.DURATION_MIN, minutes)
            .recordedAt(e.getCreatedAt())
            .build();
    }
}
