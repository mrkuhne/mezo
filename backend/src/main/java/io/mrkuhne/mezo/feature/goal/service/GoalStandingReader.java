package io.mrkuhne.mezo.feature.goal.service;

import io.mrkuhne.mezo.feature.goal.entity.GoalEntity;
import io.mrkuhne.mezo.feature.goal.entity.GoalPrescriptionJson;
import io.mrkuhne.mezo.feature.goal.repository.GoalRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The running body-weight goal, for {@link StandingType#GOAL} (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class GoalStandingReader implements StandingReader {

    private static final String ACTIVE = "active";
    private static final int WEEK_DAYS = 7;
    private static final int WEIGHT_DECIMALS = 1;
    private static final int RATE_DECIMALS = 2;

    private final GoalRepository goals;

    @Override
    public StandingType type() {
        return StandingType.GOAL;
    }

    @Override
    @Transactional(readOnly = true)
    public List<StandingFact> read(UUID user, LocalDate asOf) {
        return goals.findByCreatedByAndStatusAndDeletedFalse(user, ACTIVE).stream()
            .map(g -> new StandingFact(StandingType.GOAL, g.getId(), headline(g, asOf), detail(g, asOf))).toList();
    }

    private static String headline(GoalEntity g, LocalDate asOf) {
        StringBuilder b = new StringBuilder(g.getTitle())
            .append(", ").append(GoalWords.trajectory(g.getTrajectory()));
        if (g.getStartWeightKg() != null) {
            b.append(": ").append(weight(g.getStartWeightKg()));
            if (g.getTargetWeightKg() != null) {
                b.append(" → ").append(weight(g.getTargetWeightKg()));
            }
            b.append(" kg");
        }
        b.append(", ").append(g.getStartDate()).append(" és ").append(g.getTargetDate()).append(" között");
        return b.append(asOf.isBefore(g.getStartDate()) ? ", még nem kezdődött el"
            : ", most a " + week(g, asOf) + ". hét").toString();
    }

    private static String detail(GoalEntity g, LocalDate asOf) {
        List<String> parts = new ArrayList<>();
        long days = ChronoUnit.DAYS.between(g.getStartDate(), g.getTargetDate());
        if (days > 0 && g.getStartWeightKg() != null && g.getTargetWeightKg() != null
            && g.getStartWeightKg().compareTo(g.getTargetWeightKg()) != 0) {
            // without the planned pace "a terv szerint halad" was the model's own verdict (mezo-r36n9.573)
            BigDecimal weekly = g.getTargetWeightKg().subtract(g.getStartWeightKg())
                .multiply(BigDecimal.valueOf(WEEK_DAYS))
                .divide(BigDecimal.valueOf(days), RATE_DECIMALS, RoundingMode.HALF_UP);
            parts.add("egyenletes haladással ez heti " + HuText.num(weekly.doubleValue(), RATE_DECIMALS) + " kg");
        }
        GoalPrescriptionJson.Segment recipe = asOf.isBefore(g.getStartDate()) ? null
            : GoalPrescriptionJson.currentSegment(g.getPrescription(), week(g, asOf));
        if (recipe != null && recipe.sleepTargetH() != null) {
            parts.add("a héten " + HuText.num(recipe.sleepTargetH()) + " óra alvás a cél");
        }
        if (recipe != null && recipe.restDays() != null && !recipe.restDays().isEmpty()) {
            parts.add("pihenőnap: " + String.join(", ", recipe.restDays().stream().map(HuText::weekday)
                .toList()));
        }
        if (g.getMealsPerDay() != null) {
            parts.add("napi " + g.getMealsPerDay() + " étkezés");
        }
        return String.join("; ", parts);
    }

    private static long week(GoalEntity g, LocalDate asOf) {
        return ChronoUnit.DAYS.between(g.getStartDate(), asOf) / WEEK_DAYS + 1;
    }

    private static String weight(BigDecimal kg) {
        return HuText.num(kg.doubleValue(), WEIGHT_DECIMALS);
    }
}
