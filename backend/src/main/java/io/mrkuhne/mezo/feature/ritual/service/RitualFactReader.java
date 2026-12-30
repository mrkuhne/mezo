package io.mrkuhne.mezo.feature.ritual.service;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.lifelog.service.OwnerClock;
import io.mrkuhne.mezo.feature.ritual.entity.RitualDayEntity;
import io.mrkuhne.mezo.feature.ritual.repository.RitualDayRepository;
import java.time.LocalDate;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The evening rituals the owner finished as facts (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class RitualFactReader implements FactReader {

    private final RitualDayRepository days;
    private final OwnerClock ownerClock;

    @Override
    public FactType type() {
        return FactType.RITUAL;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        return days.findByCreatedByAndRitualDateBetweenAndClosedAtIsNotNull(user, from, to).stream()
            .filter(d -> !d.isDeleted())
            .sorted(Comparator.comparing(RitualDayEntity::getRitualDate))
            .map(d -> LifeFact.of(FactType.RITUAL, d.getId(), d.getRitualDate())
                .at(ownerClock.timeOn(d.getRitualDate(), d.getClosedAt()))
                .headline("Esti rituálé megvolt").note(d.getReflectionText()).recordedAt(d.getClosedAt()).build())
            .toList();
    }
}
