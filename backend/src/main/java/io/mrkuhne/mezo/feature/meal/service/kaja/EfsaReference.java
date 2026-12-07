package io.mrkuhne.mezo.feature.meal.service.kaja;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.LinkedHashMap;
import java.util.Map;

/**
 * EFSA dietary reference values for adults (PRI/AI, EFSA DRV Finder 2017–2019) — the automatic micronutrient targets
 * of the Kaja goals (spec §5.2), plus the WHO/EFSA limits (free sugar and saturated fat under 10 % of energy, salt 5 g).
 * Unknown sex reads as male, unknown age as 40 (the owner's profile normally has both).
 */
public final class EfsaReference {

    public static final BigDecimal SALT_LIMIT_G = new BigDecimal("5");

    private EfsaReference() {
    }

    /** Micronutrient targets keyed potassium, magnesium, calcium, iron, zinc, vitc, vitd, b12, folate. */
    public static Map<String, BigDecimal> micros(String sex, Integer age) {
        boolean female = "F".equals(sex);
        int a = age == null ? 40 : age;
        Map<String, BigDecimal> m = new LinkedHashMap<>();
        m.put("potassium", bd(3500));                              // mg, AI
        m.put("magnesium", bd(female ? 300 : 350));                // mg, AI
        m.put("calcium", bd(a < 25 ? 1000 : 950));                 // mg, PRI (18–24 y: 1000)
        m.put("iron", bd(female && a < 50 ? 16 : 11));             // mg, PRI (post-menopausal women: 11)
        m.put("zinc", bd(female ? 10 : 14));                       // mg, PRI at a moderate phytate intake
        m.put("vitc", bd(female ? 95 : 110));                      // mg, PRI
        m.put("vitd", bd(15));                                     // µg, AI
        m.put("b12", bd(4));                                       // µg, AI
        m.put("folate", bd(330));                                  // µg DFE, PRI
        return m;
    }

    /** Added/free sugar limit (g): 10 % of the day's kcal at 4 kcal/g. */
    public static BigDecimal sugarLimitG(int kcal) {
        return BigDecimal.valueOf(kcal).multiply(new BigDecimal("0.10")).divide(bd(4), 0, RoundingMode.HALF_UP);
    }

    /** Saturated fat limit (g): 10 % of the day's kcal at 9 kcal/g. */
    public static BigDecimal satfatLimitG(int kcal) {
        return BigDecimal.valueOf(kcal).multiply(new BigDecimal("0.10")).divide(bd(9), 0, RoundingMode.HALF_UP);
    }

    private static BigDecimal bd(int v) {
        return BigDecimal.valueOf(v);
    }
}
