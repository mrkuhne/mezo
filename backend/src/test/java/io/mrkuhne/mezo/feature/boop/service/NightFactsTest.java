package io.mrkuhne.mezo.feature.boop.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.boop.service.NightFacts.Night;
import io.mrkuhne.mezo.techcore.text.DigitGuard;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.List;
import org.junit.jupiter.api.Test;

/** mezo-r36n9.595: what the written evaluation of a night may be made of, computed here and never by the model. */
class NightFactsTest {

    private static final LocalDate DAY = LocalDate.of(2026, 11, 10);

    /** 00:35 awake 10, light 20, deep 40, light 60, awake 15, REM 50, deep 25, light 120, REM 35 = 375 min. */
    private static final List<BoopDay.Segment> COURSE = List.of(seg(0, 10), seg(2, 20), seg(3, 40), seg(2, 60),
        seg(0, 15), seg(1, 50), seg(3, 25), seg(2, 120), seg(1, 35));

    @Test
    void testText_shouldTellTheCourseOfTheNight() {
        String text = facts(night(DAY, "Oura", 350, 65, 85, 200, 25, 52), earlier("Oura", 4)).text();

        assertThat(text)
            .contains("lefekvés 00:35", "ébredés 06:50")
            .contains("alvás 5 óra 50 perc", "alvásigénye 8 óra", "ennyivel kevesebb: 2 óra 10 perc")
            .contains("elalvás 10 perc alatt")
            .contains("első mély szakasz 01:05-kor")
            .contains("leghosszabb mély szakasz 40 perc")
            .contains("felébredt 1 alkalommal, összesen 15 percre, a leghosszabb 02:45-kor 15 perc")
            .contains("mély alvás 1 óra 5 perc, az alvás 19 százaléka");
    }

    /** Two devices count the stages differently: a usual value comes from the same one only. */
    @Test
    void testUsual_shouldCompareStagesOnlyWithNightsOfTheSameDevice() {
        List<Night> before = new ArrayList<>(earlier("Sleep Cycle", 6));
        assertThat(facts(night(DAY, "Oura", 350, 65, 85, 200, 25, 52), before).text())
            .contains("a szakaszaihoz és a pulzusához még nincs mihez mérni")
            .contains("az előző 6 éjszakán átlagosan 7 óra"); // the length may be compared
        before.addAll(earlier("Oura", 3));
        assertThat(facts(night(DAY, "Oura", 350, 65, 85, 200, 25, 52), before).text())
            .contains("szokásos mély 1 óra 20 perc", "szokásos éjszakai pulzus 48");
    }

    @Test
    void testRuleReview_shouldBeWholeSentencesFromTheFactsAlone() {
        NightFacts f = facts(night(DAY, "Oura", 350, 65, 85, 200, 25, 52), earlier("Oura", 4));
        NightReview r = f.ruleReview();

        assertThat(r.aiWords()).isFalse();
        assertThat(r.headline()).isEqualTo("Rövid éjszaka volt");
        assertThat(r.paragraphs()).hasSize(3).allSatisfy(p -> assertThat(p).endsWith(".").doesNotContain("null", "±", "→"));
        assertThat(r.paragraphs().get(0)).contains("5 óra 50 percet aludtál", "2 óra 10 perccel");
        assertThat(r.paragraphs().get(1)).contains("mély", "álmodós");
        assertThat(r.paragraphs().get(2)).contains("pulzusod átlagosan 52", "4 ütéssel magasabb");
        assertThat(r.tonight()).contains("22:45");
        String all = r.headline() + String.join(" ", r.paragraphs()) + r.tonight();
        assertThat(DigitGuard.onlyKnownDigits(all, f.text())).isTrue();
    }

    /** The hours before the night are named to the model with what may have played a part, and carry their own words. */
    @Test
    void testText_shouldTellTheEveningBeforeTheNight() {
        NightEvening evening = NightEvening.of(new NightEvening.Inputs(DAY.atTime(0, 35), LocalTime.of(23, 0),
            List.of(), List.of(new NightEvening.Activity("röplabda", DAY.minusDays(1).atTime(20, 0), DAY.minusDays(1).atTime(22, 10),
                8.0, null, false, false)), null, List.of(), List.of(), null, null, null, null, List.of(), null, false));
        NightFacts f = NightFacts.of(night(DAY, "Oura", 350, 65, 85, 200, 25, 52), earlier("Oura", 4), 480,
            LocalTime.of(22, 45), BoopBriefFixtures.day(null, null, List.of()), null, evening, null);

        assertThat(f.text()).contains("[Lefekvés előtt] Röplabda 22:10: Kemény volt, és 2 óra 25 perccel lefekvés előtt ért"
            + " véget. (közrejátszhatott)", "Aznapra nem írtál be étkezést");
        assertThat(f.ruleReview().before()).contains("a késői edzés");
        NightReview without = new NightReview("Rövid éjszaka volt", f.ruleReview().paragraphs(), null, null, true);
        assertThat(NightReviewWriter.problem(without, f.text(), true)).contains("before");
        assertThat(NightReviewWriter.problem(without, f.text(), false)).isNull();
    }

    /** A night he wrote in by hand has a length and maybe two times; nothing else may be claimed. */
    @Test
    void testRuleReview_shouldSayWhatItCannotSee_whenTheNightHasNoStages() {
        Night manual = new Night(DAY, null, null, 480, null, null, null, null, null, null, "manual", List.of());
        NightFacts f = facts(manual, List.of());
        assertThat(f.text()).contains("szakaszok: nincs adat", "éjszakai pulzus: nincs adat");
        assertThat(f.ruleReview().headline()).isEqualTo("Megvolt az alvásod");
        assertThat(f.ruleReview().paragraphs()).hasSize(2);
        assertThat(f.ruleReview().paragraphs().get(1)).contains("nem látom");
    }

    /** Some devices tell light sleep only: the page then has no empty paragraph. */
    @Test
    void testRuleReview_shouldHaveNoEmptyParagraph_whenOnlyLightSleepIsKnown() {
        Night light = new Night(DAY, null, null, 420, null, null, null, 400, null, null, "manual", List.of());
        assertThat(facts(light, List.of()).ruleReview().paragraphs()).allMatch(p -> !p.isBlank());
    }

    @Test
    void testText_shouldNameWhatYesterdayMayHaveDone() {
        BoopDay yesterday = BoopBriefFixtures.day(null, null, List.of())
            .withMovements(new BoopDay.Movements(List.of("Röplabda 20:00, 90 perc"), List.of()));
        String text = NightFacts.of(night(DAY, "Oura", 350, 65, 85, 200, 25, 52), List.of(), 480, LocalTime.of(22, 45),
            BoopBriefFixtures.day(null, null, List.of()), yesterday, null, null).text();
        assertThat(text).contains("[Tegnap]", "Röplabda 20:00, 90 perc");
    }

    /** mezo-r36n9.618: written at nine in the evening, it told the 18:00 volleyball as still to come. */
    @Test
    void testText_shouldNotTellAPassedPlanAsComing() {
        List<BoopDay.Sport> sport = List.of(new BoopDay.Sport("volleyball", LocalTime.of(18, 0), 90));

        assertThat(today(sport, LocalTime.of(8, 30))).contains("most 08:30 van", "18:00 (még hátravan)");
        assertThat(today(sport, LocalTime.of(21, 8))).contains("most 21:08 van",
            "18:00 (az időpontja már elmúlt, nem tudni, megvolt-e)").doesNotContain("hátravan");
        assertThat(today(List.of(new BoopDay.Sport("volleyball", LocalTime.of(18, 0), 90, true, 95, null)), LocalTime.of(21, 8)))
            .contains("18:00 (már megvolt)");
    }

    private static String today(List<BoopDay.Sport> sport, LocalTime now) {
        return NightFacts.of(night(DAY, "Oura", 350, 65, 85, 200, 25, 52), List.of(), 480, LocalTime.of(22, 45),
            BoopBriefFixtures.withSport(sport), null, null, now).text();
    }

    static NightFacts facts(Night night, List<Night> before) {
        return NightFacts.of(night, before, 480, LocalTime.of(22, 45), BoopBriefFixtures.day(null, null, List.of()), null, null, null);
    }

    static Night night(LocalDate date, String device, int total, Integer deep, Integer rem, Integer light, Integer awake,
                       Integer hr) {
        return new Night(date, "00:35", "06:50", total, 375, deep, rem, light, awake, hr, device, COURSE);
    }

    /** {@code n} nights before {@link #DAY}: 7 h, deep 80, REM 90, light 250, awake 20, pulse 48. */
    static List<Night> earlier(String device, int n) {
        List<Night> out = new ArrayList<>();
        for (int i = 1; i <= n; i++) {
            out.add(new Night(DAY.minusDays("Oura".equals(device) ? i : i + 10), "23:30", "06:50", 420, 440, 80, 90, 250,
                20, 48, device, List.of()));
        }
        return out;
    }

    private static BoopDay.Segment seg(int stage, int minutes) {
        return new BoopDay.Segment(stage, minutes);
    }
}
