package io.mrkuhne.mezo.feature.goal.service;

import io.mrkuhne.mezo.feature.goal.entity.IntakeDayMarkEntity;
import io.mrkuhne.mezo.feature.goal.repository.IntakeDayMarkRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import java.time.LocalDate;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The owner's own mark on how complete a day's food log is, as a fact (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class IntakeMarkFactReader implements FactReader {

    private final IntakeDayMarkRepository marks;

    @Override
    public FactType type() {
        return FactType.INTAKE_MARK;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        return marks.findByCreatedByAndDayBetweenAndDeletedFalse(user, from, to).stream()
            .sorted(Comparator.comparing(IntakeDayMarkEntity::getDay))
            .map(m -> LifeFact.of(FactType.INTAKE_MARK, m.getId(), m.getDay())
                .headline("Étkezési napló: " + ("COMPLETE".equals(m.getStatus()) ? "teljes" : "hiányos"))
                .recordedAt(m.getCreatedAt())
                .build())
            .toList();
    }
}
