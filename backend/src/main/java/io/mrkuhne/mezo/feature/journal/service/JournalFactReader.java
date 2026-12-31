package io.mrkuhne.mezo.feature.journal.service;

import io.mrkuhne.mezo.feature.journal.entity.JournalEntryEntity;
import io.mrkuhne.mezo.feature.journal.repository.JournalEntryRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The journal entries as facts (mezo-r36n9.585): the headline only says there is one, the words are its note. */
@Service
@RequiredArgsConstructor
public class JournalFactReader implements FactReader {

    private final JournalEntryRepository entries;

    @Override
    public FactType type() {
        return FactType.JOURNAL;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        return entries.findByCreatedByAndOccurredOnBetweenAndDeletedFalseOrderByOccurredOnDescCreatedAtDesc(
                user, from, to).reversed().stream()
            .map(JournalFactReader::fact).toList();
    }

    private static LifeFact fact(JournalEntryEntity e) {
        return LifeFact.of(FactType.JOURNAL, e.getId(), e.getOccurredOn())
            .headline("Naplóbejegyzés").note(e.getText()).recordedAt(e.getCreatedAt()).build();
    }
}
