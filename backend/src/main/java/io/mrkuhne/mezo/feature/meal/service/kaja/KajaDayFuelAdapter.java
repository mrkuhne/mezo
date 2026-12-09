package io.mrkuhne.mezo.feature.meal.service.kaja;

import io.mrkuhne.mezo.api.dto.KajaDay;
import io.mrkuhne.mezo.feature.train.service.DayFuelPort;
import java.time.LocalDate;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

/** Meal-side adapter of train's {@link DayFuelPort} (mezo-r36n9.326): the Kaja day's own eaten/burned/protein numbers. */
@Slf4j
@Component
@RequiredArgsConstructor
public class KajaDayFuelAdapter implements DayFuelPort {

    private final KajaDayService kajaDayService;

    @Override
    public Optional<DayFuel> fuel(UUID userId, LocalDate date) {
        try {
            KajaDay day = kajaDayService.day(userId, date, false);
            return Optional.of(new DayFuel(day.getEnergy().getEatenKcal(), day.getEnergy().getActiveKcal(),
                day.getMacros().getP(), day.getMacros().getTargetP()));
        } catch (RuntimeException e) {
            log.warn("Kaja day {} unreadable for the movement page: {}", date, e.toString());
            return Optional.empty();
        }
    }
}
