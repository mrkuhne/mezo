package io.mrkuhne.mezo.feature.intention.service;

import io.mrkuhne.mezo.feature.intention.repository.IntentionCreedRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The sentence he goes by, in his own words, for {@link StandingType#CREED}. */
@Service
@RequiredArgsConstructor
public class CreedStandingReader implements StandingReader {

    private final IntentionCreedRepository creeds;

    @Override
    public StandingType type() {
        return StandingType.CREED;
    }

    @Override
    @Transactional(readOnly = true)
    public List<StandingFact> read(UUID user, LocalDate asOf) {
        return creeds.findByCreatedByAndDeletedFalse(user).filter(c -> !c.getText().isBlank())
            .map(c -> List.of(StandingFact.of(StandingType.CREED, c.getId(),
                "„" + c.getText().strip().replace('”', '’') + "”")))
            .orElse(List.of());
    }
}
