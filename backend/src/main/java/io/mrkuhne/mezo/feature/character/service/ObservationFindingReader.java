package io.mrkuhne.mezo.feature.character.service;

import io.mrkuhne.mezo.feature.character.entity.CharacterObservationEntity;
import io.mrkuhne.mezo.feature.character.repository.CharacterObservationRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.Certainty;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFinding;
import io.mrkuhne.mezo.feature.lifelog.port.FindingReader;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What the experts noticed in the last days (mezo-r36n9.585, spec §5.3), the weightiest first. */
@Service
@RequiredArgsConstructor
public class ObservationFindingReader implements FindingReader {

    /** What he wrote to them himself has no name here, so it stays his own word. */
    private static final Map<String, String> EXPERTS = CharacterExpertCatalog.EXPERTS.stream()
        .collect(Collectors.toMap(CharacterExpertCatalog.Expert::key, CharacterExpertCatalog.Expert::displayName));

    private final CharacterObservationRepository observations;

    @Override
    public FindingType type() {
        return FindingType.OBSERVATION;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFinding> read(UUID user, LocalDate from, LocalDate to) {
        return observations.findWeightiest(user, from, to).stream()
            .filter(observation -> EXPERTS.containsKey(observation.getExpertKey())).map(ObservationFindingReader::finding)
            .toList();
    }

    private static LifeFinding finding(CharacterObservationEntity o) {
        return LifeFinding.of(FindingType.OBSERVATION, o.getId(), o.getText(), EXPERTS.get(o.getExpertKey()), o.getDay(),
            o.getDay(), Certainty.LIKELY);
    }
}
