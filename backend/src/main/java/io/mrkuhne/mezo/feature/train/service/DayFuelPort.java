package io.mrkuhne.mezo.feature.train.service;

import java.time.LocalDate;
import java.util.Optional;
import java.util.UUID;

/** Consumer-owned port (mezo-r36n9.326): Kaja's own numbers for a day, so the movement page equals the Kaja page. */
public interface DayFuelPort {

    /** Empty when the day cannot be read. */
    Optional<DayFuel> fuel(UUID userId, LocalDate date);

    record DayFuel(int eatenKcal, Integer burnedKcal, int proteinG, int proteinTargetG) {}
}
