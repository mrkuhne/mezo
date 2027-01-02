package io.mrkuhne.mezo.feature.biometrics.sleep.service;

import io.mrkuhne.mezo.feature.biometrics.sleep.entity.DaytimeSleepEntity;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.DaytimeSleepRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The daytime sleeps as facts (mezo-r36n9.618). No measure: a sleep number here would end up in an average of nights. */
@Service
@RequiredArgsConstructor
public class DaytimeSleepFactReader implements FactReader {

    private final DaytimeSleepRepository sleeps;

    @Override
    public FactType type() {
        return FactType.DAYTIME_SLEEP;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        return sleeps.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateAscStartTimeAsc(user, from, to).stream()
            .map(DaytimeSleepFactReader::fact).toList();
    }

    private static LifeFact fact(DaytimeSleepEntity s) {
        return LifeFact.of(FactType.DAYTIME_SLEEP, s.getId(), s.getDate()).at(s.getStartTime())
            .headline(DaytimeSleepService.of(s).title() + ": " + s.getAsleepMin() + " perc, nem az éjszaka része")
            .detail(s.getStartTime() + "–" + s.getEndTime())
            .recordedAt(s.getCreatedAt())
            .build();
    }
}
