package io.mrkuhne.mezo.feature.lifelog.port;

import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import java.time.LocalDate;
import java.util.Collection;
import java.util.Set;
import java.util.UUID;

/** What a feature that learns may not read: the days and the written words of a learning pause. */
public interface LearningPausePort {

    /** The days of {@code [from, to]} the owner paused learning on. */
    Set<LocalDate> pausedDays(UUID user, LocalDate from, LocalDate to);

    /** The source ids whose {@code note} was written or edited during a pause, whatever day the fact is dated to. */
    Set<UUID> pausedNotes(UUID user, Collection<LifeFact> facts);
}
