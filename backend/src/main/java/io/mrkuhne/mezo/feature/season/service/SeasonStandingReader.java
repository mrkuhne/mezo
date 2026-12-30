package io.mrkuhne.mezo.feature.season.service;

import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

/** The season's rules, line by line, for {@link StandingType#SEASON} (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class SeasonStandingReader implements StandingReader {

    private final SeasonContextRenderer renderer;

    @Override
    public StandingType type() {
        return StandingType.SEASON;
    }

    @Override
    public List<StandingFact> read(UUID user, LocalDate asOf) {
        return renderer.lines(user, asOf).stream()
            .map(line -> StandingFact.of(StandingType.SEASON, null, line)).toList();
    }
}
