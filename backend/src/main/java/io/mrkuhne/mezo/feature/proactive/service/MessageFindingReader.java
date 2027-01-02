package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.lifelog.fact.Certainty;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFinding;
import io.mrkuhne.mezo.feature.lifelog.port.FindingReader;
import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEntity;
import io.mrkuhne.mezo.feature.proactive.repository.CompanionMessageRepository;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The morning, midday and evening messages he got (mezo-r36n9.585, spec §5.3). */
@Service
@RequiredArgsConstructor
public class MessageFindingReader implements FindingReader {

    /** The daily ones; the cards about one thing are not texts he would hear twice. */
    private static final Map<String, String> SOURCES = Map.of(CompanionMessageEntity.KIND_MORNING, "reggeli üzeneted",
        CompanionMessageEntity.KIND_MIDDAY, "déli üzeneted", CompanionMessageEntity.KIND_EVENING, "esti üzeneted");

    private final CompanionMessageRepository messages;

    @Override
    public FindingType type() {
        return FindingType.MESSAGE;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFinding> read(UUID user, LocalDate from, LocalDate to) {
        return from.datesUntil(to.plusDays(1))
            .flatMap(day -> messages.findByCreatedByAndMessageDateOrderByGeneratedAtAsc(user, day).stream())
            .filter(message -> SOURCES.containsKey(message.getKind()))
            .map(message -> LifeFinding.of(FindingType.MESSAGE, message.getId(),
                String.join(" ", message.getContent().body()), SOURCES.get(message.getKind()), message.getMessageDate(),
                message.getMessageDate(), Certainty.TOLD))
            .toList();
    }
}
