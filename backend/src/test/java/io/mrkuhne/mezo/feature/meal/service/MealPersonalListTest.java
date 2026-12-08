package io.mrkuhne.mezo.feature.meal.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.meal.service.MealHabits.HabitStat;
import io.mrkuhne.mezo.feature.meal.service.MealPersonalList.Food;
import java.time.Instant;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class MealPersonalListTest {

    @Test
    void top_ranksByLogsThenRecency_numbersFromOne_andRespectsLimit() {
        Map<UUID, Food> foods = new HashMap<>();
        Map<UUID, HabitStat> habits = new HashMap<>();
        UUID rare = add(foods, habits, "Ritka", 1, Instant.parse("2026-12-01T00:00:00Z"));
        UUID usual = add(foods, habits, "Szokásos", 9, Instant.parse("2026-11-01T00:00:00Z"));
        UUID recent = add(foods, habits, "Friss", 1, Instant.parse("2026-12-05T00:00:00Z"));
        habits.put(UUID.randomUUID(), new HabitStat(50, Instant.now(), 0)); // not a known food: ignored

        List<MealPersonalList.Entry> list = MealPersonalList.top(habits, foods, 2);

        assertThat(list).extracting(e -> e.food().name()).containsExactly("Szokásos", "Friss");
        assertThat(list).extracting(MealPersonalList.Entry::code).containsExactly(1, 2);
        assertThat(MealPersonalList.promptSection(list)).startsWith("PERSONAL LIST").contains("1 | Szokásos | 100 g")
            .doesNotContain(usual.toString()).doesNotContain(rare.toString());
        assertThat(MealPersonalList.promptSection(List.of())).isEmpty();
    }

    private static UUID add(Map<UUID, Food> foods, Map<UUID, HabitStat> habits, String name, int logs, Instant last) {
        UUID id = UUID.randomUUID();
        foods.put(id, new Food(id, null, name, "100 g"));
        habits.put(id, new HabitStat(logs, last, 0));
        return id;
    }
}
