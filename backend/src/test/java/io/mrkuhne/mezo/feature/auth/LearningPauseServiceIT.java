package io.mrkuhne.mezo.feature.auth;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.auth.entity.LearningPauseEntity;
import io.mrkuhne.mezo.feature.auth.repository.LearningPauseRepository;
import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

class LearningPauseServiceIT extends AbstractIntegrationTest {

    @Autowired private LearningPauseService service;
    @Autowired private LearningPauseRepository pauses;
    @Autowired private UserPopulator userPopulator;

    @Test
    void start_thenEnd_leavesOneClosedInterval_andIsIdempotent() {
        UUID user = userPopulator.createUser().getId();
        assertThat(service.current(user).paused()).isFalse();

        LearningPauseService.Status on = service.start(user, "UNTIL_RESUMED");
        assertThat(on.paused()).isTrue();
        assertThat(on.plannedEndAt()).isNull();
        assertThat(service.start(user, "TODAY").duration()).isEqualTo("UNTIL_RESUMED"); // already paused: unchanged
        assertThat(service.isPausedAt(user, Instant.now())).isTrue();

        assertThat(service.end(user).paused()).isFalse();
        assertThat(service.end(user).paused()).isFalse();                       // idempotent
        assertThat(pauses.findAll().stream().filter(p -> p.getCreatedBy().equals(user))).singleElement()
                .satisfies(p -> assertThat(p.getEndReason()).isEqualTo(LearningPauseEntity.END_USER));
    }

    @Test
    void aTimedPause_readsAsEnded_pastItsPlannedEnd_withoutAnySweep() {
        UUID user = userPopulator.createUser().getId();
        LearningPauseEntity p = new LearningPauseEntity();
        p.setCreatedBy(user);
        p.setStartedAt(Instant.now().minus(3, ChronoUnit.HOURS));
        p.setPlannedEndAt(Instant.now().minus(1, ChronoUnit.HOURS));
        p.setDurationChoice("TODAY");
        pauses.saveAndFlush(p);

        assertThat(service.current(user).paused()).isFalse();
        assertThat(service.isPausedAt(user, Instant.now())).isFalse();
        assertThat(service.isPausedAt(user, Instant.now().minus(2, ChronoUnit.HOURS))).isTrue();
        // starting again closes the stale row first (one open row per user)
        assertThat(service.start(user, "UNTIL_RESUMED").paused()).isTrue();
        assertThat(pauses.findAll().stream().filter(x -> x.getCreatedBy().equals(user))).hasSize(2);
    }

    @Test
    void pausedDays_coversEveryLocalDayTheIntervalTouches() {
        UUID user = userPopulator.createUser().getId();
        LearningPauseEntity p = new LearningPauseEntity();
        p.setCreatedBy(user);
        p.setStartedAt(Instant.parse("2026-10-01T18:00:00Z"));   // 20:00 Budapest on the 1st
        p.setEndedAt(Instant.parse("2026-10-02T22:30:00Z"));     // 00:30 Budapest on the 3rd
        p.setEndReason("user");
        p.setDurationChoice("UNTIL_RESUMED");
        pauses.saveAndFlush(p);

        assertThat(service.pausedDays(user, LocalDate.of(2026, 9, 28), LocalDate.of(2026, 10, 5)))
                .containsExactlyInAnyOrder(LocalDate.of(2026, 10, 1), LocalDate.of(2026, 10, 2), LocalDate.of(2026, 10, 3));
        assertThat(service.isPausedDay(user, LocalDate.of(2026, 10, 4))).isFalse();
    }
}
