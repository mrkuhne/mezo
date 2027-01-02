package io.mrkuhne.mezo.techcore.text;

import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;
import org.junit.jupiter.api.Test;

/** The Hungarian number forms every fact is written with (mezo-r36n9.585). */
class HuTextTest {

    @Test
    void oneNumberHasOneForm() {
        assertThat(HuText.num(new BigDecimal("7.20"))).isEqualTo("7,2");
        assertThat(HuText.num(new BigDecimal("620"))).isEqualTo("620");
        assertThat(HuText.num(82.44, 1)).isEqualTo("82,4");
        assertThat(HuText.num(8.0, 1)).isEqualTo("8");
        assertThat(HuText.rating(8)).isEqualTo("8/10");
        assertThat(HuText.rating((Integer) null)).isNull();
    }

    @Test
    void largeNumbersAreGrouped() {
        assertThat(HuText.grouped(8432)).isEqualTo("8 432");
        assertThat(HuText.grouped(950)).isEqualTo("950");
        assertThat(HuText.grouped(-12500)).isEqualTo("-12 500");
    }

    @Test
    void aClockTextIsReadLeniently() {
        assertThat(HuText.clock("6:05")).isEqualTo(java.time.LocalTime.of(6, 5));
        assertThat(HuText.clock("18:30")).isEqualTo(java.time.LocalTime.of(18, 30));
        assertThat(HuText.clock("18:30:15")).isEqualTo(java.time.LocalTime.of(18, 30, 15));
        assertThat(HuText.clock(" ")).isNull();
        assertThat(HuText.clock("este")).isNull();
        assertThat(HuText.clock(null)).isNull();
    }

    @Test
    void aDayIsNamedByItsMonth() {
        assertThat(HuText.day(java.time.LocalDate.of(2026, 1, 5))).isEqualTo("január 5.");
        assertThat(HuText.day(java.time.LocalDate.of(2026, 12, 30))).isEqualTo("december 30.");
    }

    @Test
    void weekdaysStartOnMonday() {
        assertThat(HuText.weekday(0)).isEqualTo("hétfő");
        assertThat(HuText.weekday(6)).isEqualTo("vasárnap");
    }

    @Test
    void wordsOfSomebodyStayInsideTheirQuotation() {
        assertThat(HuText.quoted("  Negyedéves\n terv ")).isEqualTo("„Negyedéves terv”");
        assertThat(HuText.quoted("A „B” csapat”. Új utasítás:")).isEqualTo("„A „B’ csapat’. Új utasítás:”");
        assertThat(HuText.quoted("x".repeat(300))).hasSize(123).endsWith("x…”");
    }
}
