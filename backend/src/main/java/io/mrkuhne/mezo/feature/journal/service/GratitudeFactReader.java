package io.mrkuhne.mezo.feature.journal.service;

import io.mrkuhne.mezo.feature.journal.entity.GratitudeEntryEntity;
import io.mrkuhne.mezo.feature.journal.repository.GratitudeEntryRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The gratitude entries as facts (mezo-r36n9.585): the words are the note. */
@Service
@RequiredArgsConstructor
public class GratitudeFactReader implements FactReader {

    private final GratitudeEntryRepository entries;

    @Override
    public FactType type() {
        return FactType.GRATITUDE;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        return entries.findByCreatedByAndOccurredOnBetweenAndDeletedFalseOrderByOccurredOnDescCreatedAtDesc(
                user, from, to).reversed().stream()
            .map(GratitudeFactReader::fact).toList();
    }

    private static LifeFact fact(GratitudeEntryEntity e) {
        String area = LifeAreaWords.of(e.getLifeArea());
        return LifeFact.of(FactType.GRATITUDE, e.getId(), e.getOccurredOn())
            .headline("Hála").detail(area == null ? "" : "terület: " + area)
            .note(e.getText()).recordedAt(e.getCreatedAt()).build();
    }
}
