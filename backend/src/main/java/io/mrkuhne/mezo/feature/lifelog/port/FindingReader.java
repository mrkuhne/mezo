package io.mrkuhne.mezo.feature.lifelog.port;

import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFinding;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

/**
 * Reads one kind of what Atlas concluded; exactly one implementation per {@link FindingType}. What the owner forgot,
 * muted or turned down, and what fell or went to sleep, is never read. Only the finding shelf may call it.
 */
public interface FindingReader {

    FindingType type();

    /** What held or was written between the two days, the most telling first. */
    List<LifeFinding> read(UUID user, LocalDate from, LocalDate to);
}
