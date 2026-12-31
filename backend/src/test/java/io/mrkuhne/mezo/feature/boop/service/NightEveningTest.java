package io.mrkuhne.mezo.feature.boop.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.boop.service.NightEvening.Activity;
import io.mrkuhne.mezo.feature.boop.service.NightEvening.Eaten;
import io.mrkuhne.mezo.feature.boop.service.NightEvening.Inputs;
import io.mrkuhne.mezo.feature.boop.service.NightEvening.Item;
import io.mrkuhne.mezo.feature.boop.service.NightEvening.Pulse;
import io.mrkuhne.mezo.feature.boop.service.NightEvening.Water;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.List;
import org.junit.jupiter.api.Test;

/** mezo-r36n9.595: what is said about the hours before the night, and what of it stands out. */
class NightEveningTest {

    private static final LocalDate DAY = LocalDate.of(2026, 11, 9);
    private static final LocalDateTime BED = DAY.plusDays(1).atTime(0, 35);

    private LocalTime usualBed = LocalTime.of(23, 15);
    private List<Activity> activities = List.of();
    private Integer load;
    private List<Eaten> eaten = List.of();
    private List<Water> water = List.of();
    private Integer caffeine;
    private Integer alcohol;
    private Integer stress;
    private List<Pulse> pulse = List.of();
    private Integer usualPulse;

    @Test
    void testItems_shouldRunFromTheDayToTheBedtime() {
        load = 82;
        activities = List.of(sport("röplabda", 20, 0, 22, 10, 8.0, null));
        eaten = List.of(meal("pizza", 22, 40, 820, 38), meal("zabkása", 8, 10, 400, 8));
        List<Item> items = evening().items();

        assertThat(items).extracting(Item::kind).containsExactly("load", "training", "meal", "bedtime");
        assertThat(items).extracting(Item::time).containsExactly(null, "22:10", "22:40", "00:35");
        assertThat(items.get(1).title()).isEqualTo("Röplabda");
        assertThat(items.get(1).text()).isEqualTo("Kemény volt, és 2 óra 25 perccel lefekvés előtt ért véget.");
        assertThat(items.get(2).text()).isEqualTo("Pizza, 820 kcal, 1 óra 55 perccel lefekvés előtt. Zsíros étel volt.");
        assertThat(items.get(3).text()).isEqualTo("1 óra 20 perccel később, mint a szokásos 23:15.");
        assertThat(items).allMatch(Item::notable);
    }

    /** Hard: under 4 hours. Moderate: under 2. Light and a walk: never. */
    @Test
    void testTraining_shouldStandOut_onlyWhenItWasTooCloseForHowHardItWas() {
        assertThat(trainingNotable(sport("röplabda", 18, 0, 20, 40, 7.0, null))).isTrue(); // 3 h 55 min
        assertThat(trainingNotable(sport("röplabda", 18, 0, 20, 30, 7.0, null))).isFalse(); // 4 h 05 min
        assertThat(trainingNotable(sport("futás", 20, 0, 21, 0, null, 128))).isFalse();
        assertThat(trainingNotable(sport("futás", 22, 0, 23, 0, null, 128))).isTrue();
        assertThat(trainingNotable(sport("futás", 20, 0, 21, 0, null, 151))).isTrue();
        assertThat(trainingNotable(sport("jóga", 22, 0, 23, 30, 3.0, null))).isFalse();
        activities = List.of(new Activity("séta", at(22, 0), at(23, 30), null, 120, false, true));
        assertThat(evening().items()).extracting(Item::kind).containsExactly("bedtime");
    }

    @Test
    void testBedtime_shouldBeComparedWithHisOwnUsualAcrossMidnight() {
        usualBed = LocalTime.of(0, 30);
        assertThat(only("bedtime").text()).isEqualTo("Nagyjából a szokásos idődben.");
        usualBed = LocalTime.of(23, 50);
        assertThat(only("bedtime").text()).isEqualTo("45 perccel később, mint a szokásos 23:50.");
        assertThat(only("bedtime").notable()).isFalse();
        usualBed = null;
        assertThat(only("bedtime").text()).doesNotContain("null").contains("Még nem tudom");
    }

    /** Far above his own usual evening for a quarter of an hour, with no workout behind it. */
    @Test
    void testPulse_shouldStandOut_whenItWasHighWithoutAWorkout() {
        usualPulse = 66;
        pulse = buckets(at(21, 40), 64, 65, 70, 98, 104, 101, 97, 72, 66, 65, 64);
        Item p = only("pulse");
        assertThat(p.time()).isEqualTo("21:55");
        assertThat(p.title()).isEqualTo("Magas pulzus");
        assertThat(p.text()).isEqualTo("20 perc át 100 körül járt, esténként nálad 66 a szokásos. Edzést nem látok hozzá.");
        assertThat(p.notable()).isTrue();

        activities = List.of(new Activity("séta", at(21, 50), at(22, 10), null, null, false, true));
        assertThat(evening().items()).extracting(Item::kind).doesNotContain("pulse"); // the walk explains it
        activities = List.of();
        pulse = buckets(at(21, 40), 64, 98, 104, 66, 64, 65, 66, 64); // ten minutes only: the stairs
        assertThat(only("pulse").text()).isEqualTo("A lefekvés előtti órákban a szokásos volt, 66 körül.");
        usualPulse = null;
        assertThat(evening().items()).extracting(Item::kind).doesNotContain("pulse");
    }

    @Test
    void testMeal_shouldStandOut_whenItWasBigOrRightBeforeBed() {
        assertThat(mealNotable(meal("túró", 22, 50, 250, 5))).isTrue(); // 1 h 45 min
        assertThat(mealNotable(meal("túró", 22, 20, 250, 5))).isFalse();
        assertThat(mealNotable(meal("pörkölt", 22, 0, 900, 20))).isTrue(); // 2 h 35 min, big
        assertThat(mealNotable(meal("pörkölt", 21, 0, 900, 20))).isFalse();
    }

    @Test
    void testSays_shouldPutTheTwoStrongestIntoWords_orSayThatNothingStandsOut() {
        usualBed = LocalTime.of(0, 30);
        assertThat(evening().anythingNotable()).isFalse();
        assertThat(evening().says()).startsWith("Nem látok semmi feltűnőt");

        alcohol = 2;
        load = 90;
        stress = 8;
        activities = List.of(sport("röplabda", 20, 0, 22, 10, 8.0, null));
        String says = evening().says();
        assertThat(says).contains("Alkohol után", "a késői edzés").doesNotContain("Feszült", "Nagyon kemény nap");
        assertThat(only("alcohol").time()).isNull();
    }

    /** A thing he did not write down is not a thing that did not happen. */
    @Test
    void testNotSeen_shouldNameWhatHeDidNotWriteDown() {
        assertThat(evening().notSeen()).isEqualTo(
            "Aznapra nem írtál be étkezést, folyadékot, koffeint és alkoholt, ezért erről nem tudok mondani semmit.");
        eaten = List.of(meal("leves", 13, 0, 300, 5));
        water = List.of(new Water(at(23, 30), 300), new Water(at(23, 0), 400), new Water(at(12, 0), 500));
        caffeine = 0;
        assertThat(evening().notSeen()).isEqualTo("Aznapra nem írtál be alkoholt, ezért erről nem tudok mondani semmit.");
        assertThat(only("caffeine").text()).isEqualTo("Aznap nem volt.");
        assertThat(only("water").text()).startsWith("0,7 liter a lefekvés előtti két órában.");
        alcohol = 0;
        assertThat(evening().notSeen()).isNull();
    }

    private boolean trainingNotable(Activity a) {
        activities = List.of(a);
        return only("training").notable();
    }

    private boolean mealNotable(Eaten e) {
        eaten = List.of(e);
        return only("meal").notable();
    }

    private Item only(String kind) {
        return evening().items().stream().filter(i -> i.kind().equals(kind)).findFirst().orElseThrow();
    }

    private NightEvening evening() {
        return NightEvening.of(new Inputs(BED, usualBed, activities, load, eaten, water, caffeine, alcohol, stress,
            stress == null ? null : LocalTime.of(20, 0), pulse, usualPulse));
    }

    private static LocalDateTime at(int h, int m) {
        return DAY.atTime(h, m);
    }

    private static Activity sport(String name, int h1, int m1, int h2, int m2, Double rpe, Integer hr) {
        return new Activity(name, at(h1, m1), at(h2, m2), rpe, hr, false, false);
    }

    private static Eaten meal(String title, int h, int m, int kcal, double fat) {
        return new Eaten(title, at(h, m), kcal, fat, 0, false);
    }

    private static List<Pulse> buckets(LocalDateTime from, int... bpm) {
        List<Pulse> out = new ArrayList<>();
        for (int i = 0; i < bpm.length; i++) {
            out.add(new Pulse(from.plusMinutes(5L * i), bpm[i]));
        }
        return out;
    }
}
