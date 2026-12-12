package io.mrkuhne.mezo.feature.atlas.view;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.atlas.view.text.NumberCheck;
import java.util.List;
import org.junit.jupiter.api.Test;

class NumberCheckTest {

    private static final List<String> DIGEST = List.of("Lépésszám, 2026-12-06..2026-12-12 (7 nap): átlag 8432 (8432), 6/7 napon van adat.",
        "alváshossz: 7 ó 12 p (7,2)", "ráta 12,5%");

    @Test
    void testUnsourced_shouldTolerateFormatting() {
        assertThat(NumberCheck.unsourced("Átlag 7.2 óra, 8 432 lépés, 8.432 és 8,432 is, 12,5 %", DIGEST)).isEmpty();
    }

    @Test
    void testUnsourced_shouldFindWhatNoDigestHas() {
        assertThat(NumberCheck.unsourced("Átlag 9 óra és 8500 lépés, de 7 nap.", DIGEST)).containsExactly("9", "8500");
    }

    @Test
    void testUnsourced_shouldAcceptARoundedNumber_butOnlyAtItsOwnPrecision() {
        assertThat(NumberCheck.unsourced("7,2 óra", DIGEST)).isEmpty();
        assertThat(NumberCheck.unsourced("12 százalék", DIGEST)).isEmpty();
        assertThat(NumberCheck.unsourced("7,3 óra", DIGEST)).containsExactly("7,3");
    }

    @Test
    void testUnsourced_shouldReadDatesAndTimesAsTheirParts() {
        assertThat(NumberCheck.unsourced("2026-12-06 és 12", DIGEST)).isEmpty();
        assertThat(NumberCheck.unsourced("nincs szám itt", DIGEST)).isEmpty();
        assertThat(NumberCheck.unsourced("1.2.3", DIGEST)).containsExactly("1.2.3");
    }
}
