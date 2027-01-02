package io.mrkuhne.mezo.feature.meal.service;

import io.mrkuhne.mezo.api.dto.Macros;
import io.mrkuhne.mezo.api.dto.Nutrients;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.lifelog.service.OwnerClock;
import io.mrkuhne.mezo.feature.meal.entity.MealEntity;
import io.mrkuhne.mezo.feature.meal.entity.MealItemEntity;
import io.mrkuhne.mezo.feature.meal.mapper.MealMapper;
import io.mrkuhne.mezo.feature.meal.repository.MealRepository;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The day's meals as facts (mezo-r36n9.585): what was eaten, never the app's verdict on it. */
@Service
@RequiredArgsConstructor
public class MealFactReader implements FactReader {

    private static final int NOVA_ULTRA_PROCESSED = 4;
    private static final int NAMED_ITEMS = 3;

    private final MealRepository meals;
    private final MealMapper mapper;
    private final OwnerClock ownerClock;

    @Override
    public FactType type() {
        return FactType.MEAL;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        return meals.findWithItemsBetween(user, from, to).stream().map(this::fact).toList();
    }

    private LifeFact fact(MealEntity meal) {
        BigDecimal kcal = BigDecimal.ZERO;
        BigDecimal protein = BigDecimal.ZERO;
        BigDecimal carbs = BigDecimal.ZERO;
        BigDecimal fat = BigDecimal.ZERO;
        BigDecimal fiber = null;
        BigDecimal sugar = null;
        BigDecimal salt = null;
        BigDecimal saturated = null;
        BigDecimal novaKnown = null;
        BigDecimal nova4 = BigDecimal.ZERO;
        for (MealItemEntity item : meal.getItems()) {
            Macros m = mapper.contribution(item);
            Nutrients n = mapper.nutrients(item);
            kcal = kcal.add(m.getKcal());
            protein = protein.add(m.getP());
            carbs = carbs.add(m.getC());
            fat = fat.add(m.getF());
            fiber = plus(fiber, n.getFiberG());
            sugar = plus(sugar, n.getSugarG());
            salt = plus(salt, n.getSaltG());
            saturated = plus(saturated, n.getSaturatedFatG());
            if (item.getSnapshotNova() != null) {
                novaKnown = plus(novaKnown, m.getKcal());
                nova4 = item.getSnapshotNova() == NOVA_ULTRA_PROCESSED ? nova4.add(m.getKcal()) : nova4;
            }
        }
        return LifeFact.of(FactType.MEAL, meal.getId(), meal.getMealDate())
            .at(ownerClock.timeOf(meal.getLoggedAt()))
            .headline(MealSlotNames.of(meal.getSlot()) + ": " + name(meal) + ", " + HuText.num(kcal) + " kcal, fehérje "
                + HuText.num(protein) + " g")
            .detail(detail(meal, carbs, fat, saturated, fiber, sugar, salt))
            .measure(Measure.KCAL, kcal).measure(Measure.PROTEIN_G, protein).measure(Measure.CARBS_G, carbs)
            .measure(Measure.FAT_G, fat).measure(Measure.FIBER_G, fiber).measure(Measure.SUGAR_G, sugar)
            .measure(Measure.SALT_G, salt).measure(Measure.NOVA_KNOWN_KCAL, novaKnown)
            .measure(Measure.NOVA4_KCAL, novaKnown == null ? null : nova4)
            .measure(Measure.MEAL_SCORE, meal.getScore()).measure(Measure.COUNT, 1)
            .recordedAt(meal.getCreatedAt())
            .build();
    }

    private static String name(MealEntity meal) {
        if (meal.getTitle() != null && !meal.getTitle().isBlank()) {
            return meal.getTitle().strip();
        }
        String items = meal.getItems().stream().map(MealItemEntity::getSnapshotName).limit(NAMED_ITEMS)
            .collect(Collectors.joining(", "));
        return items.isBlank() ? "étkezés" : items;
    }

    private static String detail(MealEntity meal, BigDecimal carbs, BigDecimal fat, BigDecimal saturated,
        BigDecimal fiber, BigDecimal sugar, BigDecimal salt) {
        List<String> parts = new ArrayList<>();
        parts.add("szénhidrát " + HuText.num(carbs) + " g");
        parts.add("zsír " + HuText.num(fat) + " g");
        gram(parts, "ebből telített", saturated);
        gram(parts, "rost", fiber);
        gram(parts, "cukor", sugar);
        gram(parts, "só", salt);
        String items = meal.getItems().stream()
            .map(i -> i.getSnapshotName() + " " + HuText.num(i.getAmount()) + " " + i.getUnit())
            .collect(Collectors.joining(", "));
        return String.join(", ", parts) + (items.isBlank() ? "" : "; tételek: " + items);
    }

    private static void gram(List<String> parts, String label, BigDecimal value) {
        if (value != null) {
            parts.add(label + " " + HuText.num(value) + " g");
        }
    }

    /** An unknown value stays unknown: only a known one makes the sum known. */
    private static BigDecimal plus(BigDecimal sum, BigDecimal value) {
        return value == null ? sum : sum == null ? value : sum.add(value);
    }
}
