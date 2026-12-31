package io.mrkuhne.mezo.feature.daymarker.service;

import io.mrkuhne.mezo.feature.daymarker.entity.DayMarkerEntity;
import io.mrkuhne.mezo.feature.daymarker.repository.DayMarkerRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The day's alcohol and caffeine as facts (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class DayMarkerFactReader implements FactReader {

    private static final String ALCOHOL = "ALCOHOL";
    private static final String CAFFEINE = "CAFFEINE";

    private final DayMarkerRepository markers;

    @Override
    public FactType type() {
        return FactType.DAY_MARKER;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        return markers.findByCreatedByAndMarkerDateBetweenAndDeletedFalseOrderByMarkerDateAscKindAsc(user, from, to)
            .stream().map(DayMarkerFactReader::fact).toList();
    }

    private static LifeFact fact(DayMarkerEntity m) {
        LifeFact.Builder fact = LifeFact.of(FactType.DAY_MARKER, m.getId(), m.getMarkerDate())
            .recordedAt(m.getCreatedAt());
        return switch (m.getKind()) {
            case ALCOHOL -> fact.headline("Alkohol: " + m.getCount() + " ital")
                .measure(Measure.ALCOHOL, m.getCount()).build();
            case CAFFEINE -> fact.headline("Koffein: " + m.getCount() + " adag")
                .measure(Measure.CAFFEINE, m.getCount()).build();
            default -> fact.headline(m.getKind() + ": " + m.getCount()).build();
        };
    }
}
