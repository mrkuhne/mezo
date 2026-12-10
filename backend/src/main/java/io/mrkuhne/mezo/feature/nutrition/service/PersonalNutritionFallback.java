package io.mrkuhne.mezo.feature.nutrition.service;

import io.mrkuhne.mezo.feature.biometrics.profile.entity.BiometricProfileEntity;
import io.mrkuhne.mezo.feature.biometrics.profile.repository.BiometricProfileRepository;
import io.mrkuhne.mezo.feature.biometrics.weight.entity.WeightLogEntity;
import io.mrkuhne.mezo.feature.biometrics.weight.repository.WeightLogRepository;
import io.mrkuhne.mezo.feature.train.service.ActivityEnergyModel;
import io.mrkuhne.mezo.feature.goal.engine.service.LearnedBaseResolver;
import io.mrkuhne.mezo.feature.goal.entity.TdeeBootstrapJson;
import io.mrkuhne.mezo.feature.goal.engine.service.TdeeBootstrapService;
import io.mrkuhne.mezo.feature.nutrition.config.NutritionTargetsProperties;
import io.mrkuhne.mezo.feature.train.service.WeeklyScheduledActivityService;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

/**
 * The no-goal daily targets of ONE user (mezo-r36n9.312). Before this, every account without a
 * covering goal segment was served {@code mezo.nutrition} — the owner's personal 3100 kcal /
 * 220 g protein — so a second account saw someone else's numbers. Now the user's own maintenance
 * is derived the way the goal engine bootstraps it ({@link TdeeBootstrapService}: BMR × NEAT +
 * scheduled weekly training energy), and split into protein 1.8 g/kg, fat 27 % of kcal and carbs
 * the rest. {@code mezo.nutrition} stays the last resort when the profile or a weigh-in is missing.
 *
 * <p>The resting base is the learned expenditure base when the user has one and the learning switch
 * is on (mezo-r36n9.338, {@link LearnedBaseResolver} — the same rails a goal applies), so a closed
 * Rutin does not jump the target back to the formula.
 */
@Service
@RequiredArgsConstructor
public class PersonalNutritionFallback {

    static final BigDecimal PROTEIN_G_PER_KG = new BigDecimal("1.8");
    static final double FAT_KCAL_SHARE = 0.27;

    private final NutritionTargetsProperties config;
    private final BiometricProfileRepository profiles;
    private final WeightLogRepository weights;
    private final TdeeBootstrapService tdee;
    private final WeeklyScheduledActivityService weeklyActivity;
    private final LearnedBaseResolver learnedBase;
    private final DietPreferencesResolver dietPreferences;

    /** The user's own maintenance targets, or the static config when there is no basis for them. */
    public NutritionTargetsProperties forUser(UUID userId) {
        BiometricProfileEntity profile = profiles.findByCreatedByAndDeletedFalse(userId).orElse(null);
        if (profile == null || profile.getSex() == null || profile.getHeightCm() == null
            || profile.getBirthDate() == null) {
            return config;
        }
        List<WeightLogEntity> logs = weights.findAllOwned(userId);
        if (logs.isEmpty()) {
            return config;
        }
        BigDecimal kg = logs.get(logs.size() - 1).getWeightKg();
        BigDecimal rest = ActivityEnergyModel.restKcalPerHour(tdee.bmr(profile, kg), kg).orElse(null);
        BigDecimal weeklyEat = weeklyActivity.totalWeeklyEatKcalPerDay(userId, rest);
        TdeeBootstrapJson bootstrap = learnedBase.apply(userId, tdee.compute(profile, kg, weeklyEat),
            dietPreferences.resolve(userId).learningEnabled());
        int kcal = bootstrap.tdee().setScale(0, RoundingMode.HALF_UP).intValueExact();
        return split(kcal, kg, config);
    }

    /** Pure macro split of a maintenance kcal; water passes through from the config. */
    public static NutritionTargetsProperties split(int kcal, BigDecimal weightKg, NutritionTargetsProperties config) {
        int p = PROTEIN_G_PER_KG.multiply(weightKg).setScale(0, RoundingMode.HALF_UP).intValueExact();
        int f = (int) Math.round(kcal * FAT_KCAL_SHARE / 9.0);
        int c = Math.max(0, (int) Math.round((kcal - 4.0 * p - 9.0 * f) / 4.0));
        return new NutritionTargetsProperties(kcal, p, c, f, config.water());
    }
}
