package io.mrkuhne.mezo.feature.auth.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Instant;
import java.time.LocalTime;
import java.time.ZoneId;
import org.junit.jupiter.api.Test;

class LearningPauseWindowTest {

    private static final ZoneId ZONE = ZoneId.of("Europe/Budapest");
    private static final LocalTime MORNING = LocalTime.of(7, 0);

    @Test
    void today_endsAtTheNextLocalMidnight_evenWhenStartedLate() {
        // 2026-10-08 23:30 Budapest (UTC+2) -> 2026-10-09 00:00 Budapest
        Instant now = Instant.parse("2026-10-08T21:30:00Z");
        assertThat(LearningPauseService.plannedEnd("TODAY", now, ZONE, MORNING))
                .isEqualTo(Instant.parse("2026-10-08T22:00:00Z"));
    }

    @Test
    void untilMorning_endsAtTomorrowsQuietHoursEnd() {
        Instant now = Instant.parse("2026-10-08T10:00:00Z");
        assertThat(LearningPauseService.plannedEnd("UNTIL_MORNING", now, ZONE, MORNING))
                .isEqualTo(Instant.parse("2026-10-09T05:00:00Z"));
    }

    @Test
    void untilMorning_afterMidnightBeforeTheMorning_endsThisMorning() {
        // 01:00 on the 9th -> 07:00 the SAME day: "until the morning" must not mean ~30 hours.
        Instant now = Instant.parse("2026-10-08T23:00:00Z");
        assertThat(LearningPauseService.plannedEnd("UNTIL_MORNING", now, ZONE, MORNING))
                .isEqualTo(Instant.parse("2026-10-09T05:00:00Z"));
    }

    @Test
    void untilMorning_exactlyAtTheMorning_meansTomorrowsMorning() {
        Instant now = Instant.parse("2026-10-08T05:00:00Z"); // 07:00 local
        assertThat(LearningPauseService.plannedEnd("UNTIL_MORNING", now, ZONE, MORNING))
                .isEqualTo(Instant.parse("2026-10-09T05:00:00Z"));
    }

    @Test
    void untilResumed_hasNoPlannedEnd() {
        assertThat(LearningPauseService.plannedEnd("UNTIL_RESUMED", Instant.now(), ZONE, MORNING)).isNull();
    }
}
