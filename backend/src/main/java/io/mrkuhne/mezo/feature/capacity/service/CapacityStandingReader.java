package io.mrkuhne.mezo.feature.capacity.service;

import io.mrkuhne.mezo.feature.capacity.config.CapacityProperties;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * How much the day takes, for {@link StandingType#CAPACITY} (mezo-r36n9.585). Read through {@code history}, which never
 * scores an event with a model, and outside the caller's transaction, like {@link CapacityContextAdapter}.
 */
@Service
@RequiredArgsConstructor
public class CapacityStandingReader implements StandingReader {

    private final CapacityDayService days;
    private final CapacityContextRenderer renderer;
    private final CapacityProperties props;

    @Override
    public StandingType type() {
        return StandingType.CAPACITY;
    }

    @Override
    @Transactional(propagation = Propagation.NOT_SUPPORTED, readOnly = true)
    public List<StandingFact> read(UUID user, LocalDate asOf) {
        if (!props.enabled()) {
            return List.of();
        }
        return days.history(user, asOf, asOf).stream().map(CapacityDayService.DayRead::day)
            .map(renderer::words).filter(words -> !words.isBlank())
            .map(words -> StandingFact.of(StandingType.CAPACITY, null, words)).toList();
    }
}
