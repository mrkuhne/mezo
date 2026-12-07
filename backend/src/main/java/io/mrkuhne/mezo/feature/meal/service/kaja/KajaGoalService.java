package io.mrkuhne.mezo.feature.meal.service.kaja;

import io.mrkuhne.mezo.feature.biometrics.profile.entity.BiometricProfileEntity;
import io.mrkuhne.mezo.feature.biometrics.profile.repository.BiometricProfileRepository;
import io.mrkuhne.mezo.feature.goal.engine.service.DietPreferences;
import io.mrkuhne.mezo.feature.goal.engine.service.DietPreferencesPort;
import io.mrkuhne.mezo.feature.meal.entity.KajaGoalOverrideEntity;
import io.mrkuhne.mezo.feature.meal.repository.KajaGoalOverrideRepository;
import io.mrkuhne.mezo.feature.meal.service.FuelDayService;
import io.mrkuhne.mezo.feature.meal.service.kaja.KajaGoal.Group;
import io.mrkuhne.mezo.feature.nutrition.service.DailyTargets;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.Period;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The Kaja goals of a day (mezo-r36n9.288.8, spec §5): energy + macros from the goal engine's served day targets
 * ({@link FuelDayService#dailyTargets}), fiber + water from the diet settings, the limits from {@link EfsaReference}
 * on the day's effective kcal. An own value replaces only the Kaja target — nothing else reads it.
 */
@Service
@RequiredArgsConstructor
public class KajaGoalService {

    /** Every goal key in display order; the micronutrients joined in step 2 („Érd el” group, EFSA reference). */
    public static final List<String> KEYS = List.of("kcal", "protein", "carbs", "fat", "fiber", "water", "creatine",
        "sugar", "salt", "satfat", "potassium", "magnesium", "calcium", "iron", "zinc", "vitc", "vitd", "b12", "folate");
    private static final Map<String, String> MICRO_UNITS = Map.of("potassium", "mg", "magnesium", "mg", "calcium", "mg",
        "iron", "mg", "zinc", "mg", "vitc", "mg", "vitd", "µg", "b12", "µg", "folate", "µg");
    /** Owner decision 2026-12-07: creatine 20 g a day as an „Érd el” goal (supplement intakes, no score effect). */
    public static final BigDecimal CREATINE_G = new BigDecimal("20");
    private static final BigDecimal MAX_VALUE = new BigDecimal("20000");

    private final FuelDayService fuelDay;
    private final DietPreferencesPort dietPreferences;
    private final BiometricProfileRepository profiles;
    private final KajaGoalOverrideRepository overrides;

    @Transactional(readOnly = true)
    public List<KajaGoal> goals(UUID owner, LocalDate day) {
        Map<String, BigDecimal> own = overrides.findByCreatedBy(owner).stream()
            .collect(Collectors.toMap(KajaGoalOverrideEntity::getGoalKey, KajaGoalOverrideEntity::getValue));
        DailyTargets t = fuelDay.dailyTargets(owner, day);
        DietPreferences prefs = dietPreferences.resolve(owner);

        List<KajaGoal> out = new ArrayList<>();
        KajaGoal kcal = goal("kcal", Group.ENERGY, "kcal", bd(t.kcal()), own);
        int effectiveKcal = kcal.target().intValue();
        out.add(kcal);
        out.add(goal("protein", Group.ENERGY, "g", bd(t.p()), own));
        out.add(goal("carbs", Group.ENERGY, "g", bd(t.c()), own));
        out.add(goal("fat", Group.ENERGY, "g", bd(t.f()), own));
        out.add(goal("fiber", Group.TARGET, "g", bd(prefs.fiberG()), own));
        out.add(goal("water", Group.TARGET, "ml", bd(prefs.waterMl()), own));
        out.add(goal("creatine", Group.TARGET, "g", CREATINE_G, own));
        out.add(goal("sugar", Group.LIMIT, "g", EfsaReference.sugarLimitG(effectiveKcal), own));
        out.add(goal("salt", Group.LIMIT, "g", EfsaReference.SALT_LIMIT_G, own));
        out.add(goal("satfat", Group.LIMIT, "g", EfsaReference.satfatLimitG(effectiveKcal), own));
        microReference(owner, day).forEach((key, ref) -> out.add(goal(key, Group.TARGET, MICRO_UNITS.get(key), ref, own)));
        return out;
    }

    /** Sets the own value of one goal; {@code null} = back to the automatic value. */
    @Transactional
    public KajaGoal override(UUID owner, String key, BigDecimal value, LocalDate day) {
        override(owner, key, value);
        return goals(owner, day).stream().filter(g -> g.key().equals(key)).findFirst().orElseThrow();
    }

    @Transactional
    public void override(UUID owner, String key, BigDecimal value) {
        if (!KEYS.contains(key)) {
            throw new SystemRuntimeErrorException(SystemMessage.field("VALIDATION_INVALID_VALUE", "key").build(),
                HttpStatus.BAD_REQUEST);
        }
        if (value == null) {
            overrides.reset(owner, key);
            return;
        }
        if (value.signum() <= 0 || value.compareTo(MAX_VALUE) > 0) {
            throw new SystemRuntimeErrorException(SystemMessage.field("VALIDATION_INVALID_VALUE", "value").build(),
                HttpStatus.BAD_REQUEST);
        }
        overrides.upsert(owner, key, value);
    }

    /** Sex (M|F) and age at {@code day} from the biometric profile, for the micronutrient reference. */
    Map<String, BigDecimal> microReference(UUID owner, LocalDate day) {
        BiometricProfileEntity p = profiles.findByCreatedByAndDeletedFalse(owner).orElse(null);
        String sex = p == null ? null : p.getSex();
        Integer age = p == null || p.getBirthDate() == null ? null : Period.between(p.getBirthDate(), day).getYears();
        return new LinkedHashMap<>(EfsaReference.micros(sex, age));
    }

    private static KajaGoal goal(String key, Group group, String unit, BigDecimal auto, Map<String, BigDecimal> own) {
        BigDecimal mine = own.get(key);
        return new KajaGoal(key, group, unit, mine != null ? mine : auto, mine != null, auto);
    }

    private static BigDecimal bd(int v) {
        return BigDecimal.valueOf(v);
    }
}
