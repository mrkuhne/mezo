package io.mrkuhne.mezo.feature.dayclose.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;

import io.mrkuhne.mezo.api.dto.CheckInResponse;
import io.mrkuhne.mezo.api.dto.CravingKind;
import io.mrkuhne.mezo.api.dto.PainRegion;
import io.mrkuhne.mezo.feature.dayclose.config.DayCloseProperties;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.ObjectProvider;

/** mezo-r36n9.340 spec §5.4: the check-in line reads every answered item and a compact 7-day context. */
class DayCloseLineWriterTest {

    private static final LocalDate DAY = LocalDate.parse("2026-06-15");

    @SuppressWarnings("unchecked")
    private final DayCloseLineWriter writer = new DayCloseLineWriter(mock(ObjectProvider.class),
        mock(LlmCallContextHolder.class), mock(DayCloseProperties.class));

    private static CheckInResponse full(LocalDate date, String slot, int energy, int stress) {
        return new CheckInResponse().date(date).slotTime(slot).state("done")
            .energy(energy).mood(6).stress(stress).body(5).mental(7).motivation(8).hunger(4)
            .craving(6).cravingKinds(List.of(CravingKind.EDES)).rested(5).soreness(3)
            .pain(true).painRegions(List.of(PainRegion.TERD)).painIntensity(4);
    }

    @Test
    void promptListsAllAnsweredItems() {
        String msg = writer.checkInPrompt(full(DAY, "06:30", 7, 3), List.of(), List.of(), List.of()).userMessage();
        assertThat(msg).contains("energia 7/10", "hangulat 6/10", "stressz 3/10", "fejtisztaság 7/10",
            "motiváció 8/10", "éhség 4/10", "sóvárgás 6/10 (édes)", "kipihentség 5/10", "izomláz 3/10",
            "fáj: térd 4/10");
    }

    @Test
    void earlierCheckInsCarryAllItems() {
        String msg = writer.checkInPrompt(full(DAY, "14:00", 5, 6), List.of(full(DAY, "06:30", 7, 3)), List.of(), List.of())
            .userMessage();
        assertThat(msg).contains("Korábban ma:").contains("06:30: energia 7/10, hangulat 6/10, stressz 3/10");
    }

    @Test
    void weekBlockOnlyItemsWithThreeDays() {
        List<CheckInResponse> week = new ArrayList<>();
        for (int d = 1; d <= 3; d++) {
            week.add(new CheckInResponse().date(DAY.minusDays(d)).slotTime("10:00").state("done").energy(4 + d));
        }
        week.add(new CheckInResponse().date(DAY.minusDays(1)).slotTime("14:00").state("done").digestion(5));
        String msg = writer.checkInPrompt(full(DAY, "14:00", 7, 3), List.of(), week, List.of()).userMessage();
        assertThat(msg).contains("Az elmúlt 7 nap:").contains("energia átlag 6,0").doesNotContain("emésztés átlag");
    }

    @Test
    void biggestDeviationNamed() {
        List<CheckInResponse> week = new ArrayList<>();
        for (int d = 1; d <= 3; d++) {
            week.add(new CheckInResponse().date(DAY.minusDays(d)).slotTime("10:00").state("done").energy(6).stress(3));
        }
        // stress 9 now vs a 3 average beats energy 7 vs 6
        String msg = writer.checkInPrompt(full(DAY, "14:00", 7, 9), List.of(), week, List.of()).userMessage();
        assertThat(msg).contains("Legnagyobb eltérés a heti átlagtól: stressz (most 9, átlag 3,0)");
    }

    @Test
    void noHistoryNoWeekBlock() {
        String msg = writer.checkInPrompt(full(DAY, "06:30", 7, 3), List.of(), List.of(), List.of()).userMessage();
        assertThat(msg).doesNotContain("Az elmúlt 7 nap:");
    }

    /** mezo-r36n9.581: what he did is told, a later log asks for a new sentence, a day without one keeps its key. */
    @Test
    void theLoggedMovementsAreToldAndMoveTheKey() {
        List<String> skiing = List.of("síelés 12:25, 70 perc");
        var day = new DayCloseLineWriter.DayInputs(DAY, 4, 7, null, null, List.of(), skiing);
        var still = new DayCloseLineWriter.DayInputs(DAY, 4, 7, null, null, List.of(), List.of());

        assertThat(writer.dayPrompt(day).userMessage()).contains("Elvégzett sport és mozgás ezen a napon: síelés 12:25, 70 perc");
        assertThat(writer.dayPrompt(still).userMessage()).doesNotContain("mozgás");
        assertThat(writer.dayPrompt(day).hash()).isNotEqualTo(writer.dayPrompt(still).hash());
        assertThat(writer.checkInPrompt(full(DAY, "14:00", 7, 3), List.of(), List.of(), skiing).userMessage())
            .contains("Elvégzett sport és mozgás ma eddig: síelés 12:25, 70 perc");
    }
}
