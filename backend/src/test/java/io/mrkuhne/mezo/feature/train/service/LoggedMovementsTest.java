package io.mrkuhne.mezo.feature.train.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import io.mrkuhne.mezo.feature.train.entity.SportSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.SportSessionRepository;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class LoggedMovementsTest {

    private static final LocalDate DAY = LocalDate.of(2026, 9, 9);

    private final SportSessionRepository repository = mock(SportSessionRepository.class);
    private final LoggedMovements movements = new LoggedMovements(repository);

    private static SportSessionEntity row(String sport, String time, Integer minutes) {
        SportSessionEntity s = new SportSessionEntity();
        s.setSport(sport);
        s.setDate(DAY);
        s.setTime(time);
        s.setDurationMin(minutes);
        return s;
    }

    @Test
    void aLineHoldsOnlyWhatIsKnown() {
        SportSessionEntity full = row("Skiing", "12:25", 70);
        full.setRpe(new BigDecimal("6.50"));
        full.setIntensity(3);
        full.setKcal(480);

        assertThat(LoggedMovements.line(full)).isEqualTo("síelés 12:25, 70 perc, intenzitás 6,5/10, 480 kcal");
        full.setKcalIsEstimate(true);
        assertThat(LoggedMovements.line(full)).endsWith("kb. 480 kcal (becslés)");
        assertThat(LoggedMovements.line(row("curling", null, null))).isEqualTo("sport");
    }

    @Test
    void theDayIsInClockOrder_andUntilATimeOnlyWhatIsOver() {
        when(repository.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(any(), any(), any()))
            .thenReturn(List.of(row("yoga", null, 20), row("skiing", "13:30", 70), row("walking", "09:10", 33)));

        assertThat(movements.day(UUID.randomUUID(), DAY))
            .containsExactly("séta 09:10, 33 perc", "síelés 13:30, 70 perc", "jóga, 20 perc");
        assertThat(movements.dayUntil(UUID.randomUUID(), DAY, "14:00")).containsExactly("séta 09:10, 33 perc");
    }
}
