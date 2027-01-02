package io.mrkuhne.mezo.feature.boop.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.boop.service.BoopDay.CalendarItem;
import io.mrkuhne.mezo.feature.boop.service.BoopScores.Scores;
import java.time.LocalTime;
import java.util.List;
import org.junit.jupiter.api.Test;

/** Final review M3 + I3 (mezo-r36n9.7): what the brief's LLM call is told. */
class BoopPromptsTest {

    private static final Scores SCORES = new Scores(70, 70, 40, 60, 70, 56, "okay");
    private final BoopPrompts prompts = new BoopPrompts(9000);

    @Test
    void calendarEventTitlesNeverReachTheModel() {
        List<CalendarItem> events = List.of(
            new CalendarItem("Fogorvos dr. Kovácsnál", LocalTime.of(9, 0), LocalTime.of(9, 45), false),
            new CalendarItem("Bérszámfejtés Annával", LocalTime.of(14, 0), LocalTime.of(15, 0), false),
            new CalendarItem("Nagymama születésnapja", null, null, true));
        BoopDay d = BoopBriefFixtures.day(BoopBriefFixtures.night("23:00", "06:30"), 4000, events);

        String prompt = prompts.context(d, SCORES, LocalTime.of(8, 0), null);

        assertThat(prompt).doesNotContain("Fogorvos", "Kovács", "Bérszámfejtés", "Annával", "Nagymama");
        assertThat(prompt).contains("09:00–09:45").contains("14:00–15:00");
    }

    @Test
    void aNightWithoutTimesIsNotWrittenAsNull() {
        BoopDay d = BoopBriefFixtures.day(BoopBriefFixtures.night(null, null), 4000, List.of());

        String prompt = prompts.context(d, SCORES, LocalTime.of(8, 0), null);

        assertThat(prompt).doesNotContain("null");
    }

    @Test
    void whatHeLoggedIsNotToldTwice() {
        BoopDay base = BoopBriefFixtures.day(BoopBriefFixtures.night("23:00", "06:30"), 4000, List.of());
        BoopDay d = new BoopDay(base.date(), base.sleep(), base.sleepTargetMin(), base.bedtimeTarget(),
            base.nightsKnown(), base.deepSleepWeek(), base.restingHrWeek(), base.baselineRestingHr(),
            base.baselineDeepMin(), base.restingHr(), base.hrToday(), base.steps(), base.activeKcal(),
            base.session(), base.yesterdayLoad(), base.meals(), base.kcalSoFar(), base.kcalTarget(),
            base.proteinG(), base.proteinTarget(), base.carbsG(), base.fatG(), base.checkins(),
            new BoopDay.Intention("Lassan", List.of("Séta ebéd után", "Víz")), base.observations(),
            base.calendar(), base.weight(), base.recovery());

        d = d.withSeasonRules("[Rutin] Őszi évad · 3. hét / 12").withMovements(new BoopDay.Movements(
            List.of("séta 09:10, 33 perc"), List.of("síelés 12:25, 70 perc")));

        String prompt = prompts.context(d, SCORES, LocalTime.of(8, 0), null);

        assertThat(prompt).as("the common source tells these").doesNotContain("Séta ebéd után", "Lassan", "Őszi évad",
            "33 perc", "síelés", "[Étkezések]", "[Edzés]", "[Kímélő mód]");
    }

    @Test
    void theMealsStillAheadAreTold() {
        BoopDay d = BoopBriefFixtures.day(BoopBriefFixtures.night("23:00", "06:30"), 4000, List.of(), List.of(
            new BoopDay.Meal(LocalTime.of(7, 30), "Zabkása", "breakfast", 450, 25, true),
            new BoopDay.Meal(LocalTime.of(12, 30), "Ebéd", "lunch", 700, 45, false)));

        String prompt = prompts.context(d, SCORES, LocalTime.of(8, 0), null);

        assertThat(prompt).contains("[Hátralévő étkezések] 12:30 Ebéd\n").doesNotContain("Zabkása");
    }

    /** In the evening a planned mid-morning snack was told as still ahead, and the tip put it to tomorrow morning. */
    @Test
    void aPlannedMealWhoseTimeIsOverIsNotAhead() {
        BoopDay d = BoopBriefFixtures.day(BoopBriefFixtures.night("23:00", "06:30"), 4000, List.of(), List.of(
            new BoopDay.Meal(LocalTime.of(9, 41), "Tízórai", "snack", 200, 10, false),
            new BoopDay.Meal(LocalTime.of(19, 30), "Vacsora", "dinner", 700, 45, false)));

        assertThat(prompts.context(d, SCORES, LocalTime.of(18, 0), null))
            .contains("[Hátralévő étkezések] 19:30 Vacsora\n").doesNotContain("Tízórai");
        assertThat(prompts.context(d, SCORES, LocalTime.of(20, 0), null)).contains("[Hátralévő étkezések] mára nincs\n");
    }

    @Test
    void regeneracioLineCarriesTheSignalsButNeverTheNumber() {
        BoopDay d = BoopBriefFixtures.day(BoopBriefFixtures.night("23:00", "06:30"), 4000, List.of())
            .withRegen(new BoopDay.RegenInputs(List.of(410, 410), List.of(),
                new BoopDay.Morning(2, 3, 8, 7, false, null), null));
        var s = new BoopScores(9000).compute(d, LocalTime.of(8, 0));

        String line = BoopPrompts.regeneracio(s);

        assertThat(s.forma()).isNotNull();
        assertThat(line).startsWith("[Regeneráció] ").contains("Alvás: Tegnap")
            .contains("Reggeli kérdések: Fáradtan ébredtél, erős izomláz (lefelé húzza)")
            .doesNotContain(String.valueOf(s.forma()));
        assertThat(prompts.context(d, s, LocalTime.of(8, 0), null)).contains(line).doesNotContain("[Forma]");
    }

    @Test
    void terhelesLineCarriesScoreBandAndState() {
        assertThat(BoopPrompts.terheles(new BoopTerheles.Terheles(112, 45, 75, "over")))
            .isEqualTo("[Terhelés] kemény napnál is több (a pontos százalékot ne írd, napközben nő), mai cél 45–75 %,"
                + " a cél fölött\n");
        assertThat(BoopPrompts.terheles(new BoopTerheles.Terheles(null, 45, 75, "nodata")))
            .isEqualTo("[Terhelés] nincs adat, mai cél 45–75 %\n");
        assertThat(BoopPrompts.terheles(new BoopTerheles.Terheles(30, null, null, "learning")))
            .contains("még nincs");
        BoopDay d = BoopBriefFixtures.day(BoopBriefFixtures.night("23:00", "06:30"), 4000, List.of());
        assertThat(prompts.context(d, new BoopScores(9000).compute(d, LocalTime.of(8, 0)), LocalTime.of(8, 0), null))
            .contains("[Terhelés] könnyű nap").doesNotContain("15 %");
    }


    /** mezo-r36n9.573: today's steps and yesterday's training must not be readable as one day. */
    @Test
    void movementLineSaysWhichDayEachNumberIsFrom() {
        BoopDay d = BoopBriefFixtures.day(BoopBriefFixtures.night("23:00", "06:30"), 4000, List.of());

        String prompt = prompts.context(d, SCORES, LocalTime.of(8, 0), null);

        assertThat(prompt).contains("ma eddig 4000 lépés (mai cél 9000); tegnap: nincs rögzített edzés")
            .doesNotContain("tegnapi edzés 0");
    }

    @Test
    void sleepLineStatesHowTheNightStandsAgainstGoalAndUsual() {
        BoopDay d = BoopBriefFixtures.day(BoopBriefFixtures.night("23:00", "06:30"), 4000, List.of())
            .withRegen(new BoopDay.RegenInputs(List.of(360, 360), List.of(), null, null));

        String prompt = prompts.context(d, SCORES, LocalTime.of(8, 0), null);

        assertThat(prompt).contains("7 óra: a célnál (8 óra) 1 óra kevesebb, az előző napok átlagánál (6 óra) "
            + "1 óra több");
    }

    @Test
    void theOverallWordFromTheMeasurementsIsStated() {
        BoopDay d = BoopBriefFixtures.day(BoopBriefFixtures.night("23:00", "06:30"), 4000, List.of());

        assertThat(prompts.context(d, SCORES, LocalTime.of(8, 0), null))
            .contains("[Összkép a mérésekből] átlagos: se nem fáradt, se nem kiemelkedő\n");
    }

    /** mezo-r36n9.581: today's and yesterday's logged movements move the brief's key; a still day keeps it. */
    @Test
    void loggedMovementsMoveTheKey() {
        BoopDay still = BoopBriefFixtures.day(BoopBriefFixtures.night("23:00", "06:30"), 4000, List.of());
        BoopDay moved = still.withMovements(new BoopDay.Movements(List.of("séta 09:10, 33 perc"),
            List.of("síelés 12:25, 70 perc")));

        assertThat(BoopBriefService.inputHash(moved, LocalTime.of(18, 0), null))
            .isNotEqualTo(BoopBriefService.inputHash(still, LocalTime.of(18, 0), null));
    }
}
