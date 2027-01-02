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
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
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

    /** About what he did not log, or logged late: no text may hold that against him (mezo-r36n9.574). */
    private static final Set<String> ABOUT_MISSING_ENTRIES = Set.of("journal-silence", "logging-gap", "under-logging",
        "retro-logging-ratio", "checkin-gap", "checkin-latency", "checkin-slot-drift");

    /** Read from his own words or from who he mentioned, so the sentence may name somebody. */
    private static final Set<String> FROM_HIS_WORDS = Set.of("journal-note", "gratitude-focus", "mention-context-shift",
        "people-mood-link", "chat-topic-shift");

    private final CharacterObservationRepository observations;

    /** The detectors this class knows by name; a test holds them to the real ones. */
    public static Set<String> named() {
        return Stream.concat(ABOUT_MISSING_ENTRIES.stream(), FROM_HIS_WORDS.stream())
            .collect(Collectors.toUnmodifiableSet());
    }

    @Override
    public FindingType type() {
        return FindingType.OBSERVATION;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFinding> read(UUID user, LocalDate from, LocalDate to) {
        return observations.findWeightiest(user, from, to).stream()
            .filter(observation -> EXPERTS.containsKey(observation.getExpertKey()))
            .filter(observation -> !seenBy(observation, ABOUT_MISSING_ENTRIES))
            .map(ObservationFindingReader::finding)
            .toList();
    }

    private static LifeFinding finding(CharacterObservationEntity o) {
        LifeFinding finding = LifeFinding.of(FindingType.OBSERVATION, o.getId(), o.getText(),
            EXPERTS.get(o.getExpertKey()), o.getDay(), o.getDay(), Certainty.LIKELY);
        return seenBy(o, FROM_HIS_WORDS) ? finding.aboutSomebody() : finding;
    }

    private static boolean seenBy(CharacterObservationEntity o, Set<String> detectors) {
        return o.getSignals() != null && o.getSignals().signals().stream()
            .anyMatch(signal -> detectors.contains(signal.detectorKey()));
    }
}
