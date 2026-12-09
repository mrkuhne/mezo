package io.mrkuhne.mezo.feature.nutrition;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.nutrition.config.NutritionTargetsProperties;
import io.mrkuhne.mezo.feature.nutrition.service.PersonalNutritionFallback;
import java.math.BigDecimal;
import org.junit.jupiter.api.Test;

class PersonalNutritionFallbackTest {

    private static final NutritionTargetsProperties CONFIG = new NutritionTargetsProperties(3100, 220, 380, 95, 4000);

    @Test
    void splitsMaintenanceKcalIntoProteinFatAndCarbs() {
        NutritionTargetsProperties t = PersonalNutritionFallback.split(2200, new BigDecimal("62.0"), CONFIG);

        assertThat(t.kcal()).isEqualTo(2200);
        assertThat(t.p()).isEqualTo(112);              // 1.8 g/kg × 62
        assertThat(t.f()).isEqualTo(66);               // 27 % of 2200 kcal ÷ 9
        assertThat(t.c()).isEqualTo(290);              // (2200 − 448 − 594) ÷ 4 = 289.5
        assertThat(t.water()).isEqualTo(4000);         // water is never derived here
    }

    @Test
    void carbsNeverGoNegative() {
        NutritionTargetsProperties t = PersonalNutritionFallback.split(900, new BigDecimal("150"), CONFIG);

        assertThat(t.c()).isNotNegative();
    }
}
