package io.mrkuhne.mezo.feature.auth;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.feature.auth.entity.LearningPauseEntity;
import io.mrkuhne.mezo.feature.auth.repository.LearningPauseRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.dao.DataIntegrityViolationException;

class LearningPauseRepositoryIT extends AbstractIntegrationTest {

    @Autowired private LearningPauseRepository pauses;
    @Autowired private UserPopulator userPopulator;

    private LearningPauseEntity pause(UUID user, Instant start, Instant plannedEnd, Instant ended) {
        LearningPauseEntity p = new LearningPauseEntity();
        p.setCreatedBy(user);
        p.setStartedAt(start);
        p.setPlannedEndAt(plannedEnd);
        p.setEndedAt(ended);
        p.setDurationChoice(plannedEnd == null ? LearningPauseEntity.UNTIL_RESUMED : LearningPauseEntity.TODAY);
        p.setEndReason(ended == null ? null : LearningPauseEntity.END_USER);
        return pauses.saveAndFlush(p);
    }

    @Test
    void oneOpenIntervalPerUser() {
        UUID user = userPopulator.createUser().getId();
        Instant t = Instant.parse("2026-10-08T10:00:00Z");
        pause(user, t, null, null);
        assertThat(pauses.findOpen(user)).isPresent();
        assertThatThrownBy(() -> pause(user, t.plus(1, ChronoUnit.HOURS), null, null))
                .isInstanceOf(DataIntegrityViolationException.class);
    }

    @Test
    void overlapping_usesTheEffectiveEnd_plannedOrEndedOrOpen() {
        UUID user = userPopulator.createUser().getId();
        Instant t = Instant.parse("2026-10-01T10:00:00Z");
        pause(user, t, t.plus(2, ChronoUnit.HOURS), t.plus(1, ChronoUnit.HOURS));          // ended early by the user
        pause(user, t.plus(1, ChronoUnit.DAYS), t.plus(1, ChronoUnit.DAYS).plus(3, ChronoUnit.HOURS), null); // timed, unswept
        assertThat(pauses.overlapping(user, t.plus(90, ChronoUnit.MINUTES), t.plus(100, ChronoUnit.MINUTES))).isEmpty();
        assertThat(pauses.overlapping(user, t.plus(30, ChronoUnit.MINUTES), t.plus(40, ChronoUnit.MINUTES))).hasSize(1);
        assertThat(pauses.overlapping(user, t.plus(1, ChronoUnit.DAYS).plus(4, ChronoUnit.HOURS),
                t.plus(2, ChronoUnit.DAYS))).isEmpty();                                    // past its planned end
        assertThat(pauses.expiredOpen(t.plus(2, ChronoUnit.DAYS))).hasSize(1);
    }
}
