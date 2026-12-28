package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.LocalDate;
import org.junit.jupiter.api.Test;

/** mezo-r36n9.573: the month is told week by week, without an invented closing sentence. */
class PeriodSummaryMonthlyTest {

    private static final String PAYLOAD = "Hónap: 2026-11-01 – 2026-11-30\n"
            + "- november 9-i hét: Visszatértél az úszáshoz.\n"
            + "- november 16-i hét: Korábban feküdtél le.";

    @Test
    void testWeekLabel_shouldNameTheMondayInWords() {
        assertThat(PeriodSummaryService.weekLabel(LocalDate.of(2026, 11, 9))).isEqualTo("november 9-i hét");
        assertThat(PeriodSummaryService.weekLabel(LocalDate.of(2026, 6, 1))).isEqualTo("június 1-jei hét");
    }

    @Test
    void testMonthlyPrompt_shouldAllowOneSentencePerShortRow_andTwoPerLongRow() {
        assertThat(PeriodSummaryService.monthlyPrompt(PAYLOAD))
                .contains("Heti sorok száma: 2, ezért legfeljebb 2 mondatot írj.");
        assertThat(PeriodSummaryService.monthlyPrompt(PAYLOAD + " Hosszú rész.".repeat(60)))
                .contains("legfeljebb 4 mondatot írj (egy hétről legfeljebb kettőt)");
    }

    @Test
    void testDropClosingSummary_shouldRemoveOnlyTheAddedLastSentence() {
        String weeks = "A november 9-i héten visszatértél az úszáshoz. A november 16-i héten korábban feküdtél le.";

        assertThat(PeriodSummaryService.dropClosingSummary(weeks + " Mindkét héten figyeltél magadra.", PAYLOAD))
                .isEqualTo(weeks);
        assertThat(PeriodSummaryService.dropClosingSummary(weeks + " Jó irányba haladsz.", PAYLOAD))
                .isEqualTo(weeks);
        assertThat(PeriodSummaryService.dropClosingSummary(weeks, PAYLOAD)).isEqualTo(weeks);
    }

    @Test
    void testDropClosingSummary_shouldKeepTheSentence_whenTheRowsSayItOrItNamesAWeek() {
        String own = "A november 9-i héten úsztál. Végig fáradt voltál.";
        assertThat(PeriodSummaryService.dropClosingSummary(own, PAYLOAD + " Végig fáradt voltál.")).isEqualTo(own);
        String dated = "A november 9-i héten úsztál. A november 16-i héten végig korán feküdtél.";
        assertThat(PeriodSummaryService.dropClosingSummary(dated, PAYLOAD)).isEqualTo(dated);
    }
}
