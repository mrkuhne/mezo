package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.lifelog.fact.FactStatus;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.train.entity.SportEventEntity;
import io.mrkuhne.mezo.feature.train.repository.SportEventRepository;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The one-off sport events (a match, a tournament) as planned facts (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class SportEventFactReader implements FactReader {

    private final SportEventRepository events;

    @Override
    public FactType type() {
        return FactType.SPORT_EVENT;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        return events.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateAscTimeAsc(user, from, to).stream()
            .map(SportEventFactReader::fact).toList();
    }

    private static LifeFact fact(SportEventEntity e) {
        List<String> parts = new ArrayList<>();
        if (e.getLocation() != null && !e.getLocation().isBlank()) {
            parts.add("hely: " + e.getLocation().strip());
        }
        if (e.getIntensityLabel() != null && !e.getIntensityLabel().isBlank()) {
            parts.add("intenzitás: " + e.getIntensityLabel().strip());
        }
        return LifeFact.of(FactType.SPORT_EVENT, e.getId(), e.getDate())
            .at(HuText.clock(e.getTime()))
            .status(FactStatus.PLANNED)
            .headline("Terv: egyszeri sportesemény, " + SportKindNames.of(e.getSport())
                + ("match".equals(e.getKind()) ? ", meccs" : "")
                + (e.getDurationMin() == null ? "" : ", " + e.getDurationMin() + " perc"))
            .detail(String.join(", ", parts))
            .measure(Measure.DURATION_MIN, e.getDurationMin())
            .recordedAt(e.getCreatedAt())
            .build();
    }
}
