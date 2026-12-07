package io.mrkuhne.mezo.feature.meal.kaja;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.meal.service.kaja.EfsaReference;
import java.math.BigDecimal;
import java.util.Map;
import org.junit.jupiter.api.Test;

class EfsaReferenceTest {

    private static BigDecimal bd(String v) { return new BigDecimal(v); }

    @Test
    void testMicros_shouldReturnAdultMaleValues_whenMaleForty() {
        Map<String, BigDecimal> m = EfsaReference.micros("M", 40);
        assertThat(m.get("potassium")).isEqualByComparingTo(bd("3500"));
        assertThat(m.get("magnesium")).isEqualByComparingTo(bd("350"));
        assertThat(m.get("calcium")).isEqualByComparingTo(bd("950"));
        assertThat(m.get("iron")).isEqualByComparingTo(bd("11"));
        assertThat(m.get("zinc")).isEqualByComparingTo(bd("14"));
        assertThat(m.get("vitc")).isEqualByComparingTo(bd("110"));
        assertThat(m.get("vitd")).isEqualByComparingTo(bd("15"));
        assertThat(m.get("b12")).isEqualByComparingTo(bd("4"));
        assertThat(m.get("folate")).isEqualByComparingTo(bd("330"));
    }

    @Test
    void testMicros_shouldDifferOnlyWhereEfsaDiffers_whenFemaleThirtyFive() {
        Map<String, BigDecimal> f = EfsaReference.micros("F", 35);
        Map<String, BigDecimal> m = EfsaReference.micros("M", 35);
        assertThat(f.get("magnesium")).isEqualByComparingTo(bd("300"));
        assertThat(f.get("iron")).isEqualByComparingTo(bd("16"));
        assertThat(f.get("zinc")).isEqualByComparingTo(bd("10"));
        assertThat(f.get("vitc")).isEqualByComparingTo(bd("95"));
        for (String k : new String[] {"potassium", "calcium", "vitd", "b12", "folate"}) {
            assertThat(f.get(k)).as(k).isEqualByComparingTo(m.get(k));
        }
    }

    @Test
    void testLimits_shouldFollowTenPercentOfKcal_andFiveGramSalt() {
        assertThat(EfsaReference.sugarLimitG(2400)).isEqualByComparingTo(bd("60"));
        assertThat(EfsaReference.satfatLimitG(2700)).isEqualByComparingTo(bd("30"));
        assertThat(EfsaReference.SALT_LIMIT_G).isEqualByComparingTo(bd("5"));
    }
}
