package io.mrkuhne.mezo.support.populator;

import io.mrkuhne.mezo.feature.auth.entity.LearningPauseEntity;
import io.mrkuhne.mezo.feature.auth.repository.LearningPauseRepository;
import java.time.Instant;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.test.context.TestComponent;

/** "Most ne tanulj" (mezo-rrjxe) fixtures: closed or open learning-pause intervals at chosen instants. */
@TestComponent
@RequiredArgsConstructor
public class PausePopulator {

    private final LearningPauseRepository pauses;

    /** A pause that already ended (the owner resumed) - {@code [start, end)}. */
    public LearningPauseEntity closed(UUID owner, Instant start, Instant end) {
        LearningPauseEntity p = base(owner, start);
        p.setPlannedEndAt(null);
        p.setEndedAt(end);
        p.setDurationChoice(LearningPauseEntity.UNTIL_RESUMED);
        p.setEndReason(LearningPauseEntity.END_USER);
        return pauses.saveAndFlush(p);
    }

    /** A timed pause past its planned end that no sweep has stamped yet. */
    public LearningPauseEntity timedUnswept(UUID owner, Instant start, Instant plannedEnd) {
        LearningPauseEntity p = base(owner, start);
        p.setPlannedEndAt(plannedEnd);
        p.setDurationChoice(LearningPauseEntity.TODAY);
        return pauses.saveAndFlush(p);
    }

    /** An open-ended pause that is still on. */
    public LearningPauseEntity open(UUID owner, Instant start) {
        LearningPauseEntity p = base(owner, start);
        p.setDurationChoice(LearningPauseEntity.UNTIL_RESUMED);
        return pauses.saveAndFlush(p);
    }

    /** Ends an open pause right now (the owner resumed). */
    public LearningPauseEntity closeNow(LearningPauseEntity p) {
        p.setEndedAt(Instant.now());
        p.setEndReason(LearningPauseEntity.END_USER);
        return pauses.saveAndFlush(p);
    }

    private static LearningPauseEntity base(UUID owner, Instant start) {
        LearningPauseEntity p = new LearningPauseEntity();
        p.setCreatedBy(owner);
        p.setStartedAt(start);
        return p;
    }
}
