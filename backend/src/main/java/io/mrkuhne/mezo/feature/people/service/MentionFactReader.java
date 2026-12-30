package io.mrkuhne.mezo.feature.people.service;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.lifelog.service.OwnerClock;
import io.mrkuhne.mezo.feature.people.entity.MentionEntity;
import io.mrkuhne.mezo.feature.people.entity.PersonEntity;
import io.mrkuhne.mezo.feature.people.repository.MentionRepository;
import io.mrkuhne.mezo.feature.people.repository.PersonRepository;
import java.time.LocalDate;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Whom the owner wrote or talked about, as facts (mezo-r36n9.585). A forgotten person's mentions stay out, and the tone
 * is the app's own reading, not something the owner logged.
 */
@Service
@RequiredArgsConstructor
public class MentionFactReader implements FactReader {

    private final MentionRepository mentions;
    private final PersonRepository people;
    private final OwnerClock ownerClock;

    @Override
    public FactType type() {
        return FactType.MENTION;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        List<MentionEntity> rows = mentions.findByCreatedByAndTsGreaterThanEqualAndTsLessThanAndDeletedFalse(
            user, ownerClock.startOf(from), ownerClock.startOf(to.plusDays(1)));
        if (rows.isEmpty()) {
            return List.of();
        }
        Map<UUID, String> names = people.findAllByCreatedByAndDeletedFalseOrderByNameAsc(user).stream()
            .collect(Collectors.toMap(PersonEntity::getId, PersonEntity::getName));
        return rows.stream().filter(m -> names.containsKey(m.getPersonId()))
            .sorted(Comparator.comparing(MentionEntity::getTs).thenComparing(MentionEntity::getId))
            .map(m -> fact(m, names.get(m.getPersonId()))).toList();
    }

    private LifeFact fact(MentionEntity m, String name) {
        LocalDate day = ownerClock.dayOf(m.getTs());
        return LifeFact.of(FactType.MENTION, m.getId(), day)
            .at(ownerClock.timeOn(day, m.getTs()))
            .headline("Említés: " + name).note(m.getExcerpt()).recordedAt(m.getCreatedAt()).build();
    }
}
