package io.mrkuhne.mezo.feature.lifelog.port;

import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

/** Reads one kind of longer-lived state as of a day; exactly one implementation per {@link StandingType}. */
public interface StandingReader {

    StandingType type();

    List<StandingFact> read(UUID user, LocalDate asOf);
}
