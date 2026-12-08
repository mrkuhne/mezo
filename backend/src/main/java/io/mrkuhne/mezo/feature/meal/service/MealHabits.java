package io.mrkuhne.mezo.feature.meal.service;

import io.mrkuhne.mezo.feature.meal.repository.MealItemRepository;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** How often, how recently and in which slot the owner logs each pantry item / recipe (mezo-r36n9.303). */
@Service
@RequiredArgsConstructor
public class MealHabits {

    static final int WINDOW_DAYS = 90;

    /** {@code logs} over the window, the newest of them, and how many were in the asked slot. */
    public record HabitStat(int logs, Instant lastLoggedAt, int logsInSlot) {
        public static final HabitStat NONE = new HabitStat(0, null, 0);
    }

    private final MealItemRepository mealItemRepository;

    /** Keyed by pantry item id (shelf row) or recipe id, last {@value #WINDOW_DAYS} days. */
    @Transactional(readOnly = true)
    public Map<UUID, HabitStat> forOwner(UUID owner, String slot) {
        LocalDate since = LocalDate.now(ZoneOffset.UTC).minusDays(WINDOW_DAYS);
        Map<UUID, HabitStat> out = new HashMap<>();
        List<Object[]> rows = mealItemRepository.habitRows(owner, since);
        for (Object[] row : rows) {
            UUID id = row[1] != null ? (UUID) row[1] : (UUID) row[0];
            boolean inSlot = slot != null && slot.equals(row[2]);
            Instant at = (Instant) row[3];
            out.merge(id, new HabitStat(1, at, inSlot ? 1 : 0), (a, b) -> new HabitStat(a.logs() + b.logs(),
                a.lastLoggedAt() == null || (b.lastLoggedAt() != null && b.lastLoggedAt().isAfter(a.lastLoggedAt()))
                    ? b.lastLoggedAt() : a.lastLoggedAt(), a.logsInSlot() + b.logsInSlot()));
        }
        return out;
    }
}
