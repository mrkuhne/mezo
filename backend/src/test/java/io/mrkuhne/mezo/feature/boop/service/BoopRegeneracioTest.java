package io.mrkuhne.mezo.feature.boop.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.common.wait.Waiting;
import io.mrkuhne.mezo.feature.boop.service.BoopDay.Kimelo;
import io.mrkuhne.mezo.feature.boop.service.BoopDay.Morning;
import io.mrkuhne.mezo.feature.boop.service.BoopDay.RegenInputs;
import io.mrkuhne.mezo.feature.boop.service.BoopDay.Sleep;
import io.mrkuhne.mezo.feature.boop.service.BoopDay.WorkoutLoad;
import io.mrkuhne.mezo.feature.boop.service.BoopRegeneracio.Contributor;
import io.mrkuhne.mezo.feature.boop.service.BoopRegeneracio.Result;
import io.mrkuhne.mezo.feature.boop.service.BoopRegeneracio.State;
import io.mrkuhne.mezo.feature.boop.service.BoopRegeneracio.Status;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.Collections;
import java.util.List;
import java.util.Objects;
import java.util.Random;
import org.junit.jupiter.api.Test;

/** Regeneráció v2 (mezo-r36n9.288.21) — every rule of spec 2026-12-12-boop-regeneracio-design.md §6. Invented numbers. */
class BoopRegeneracioTest {

    private static final List<Integer> PREV_410 = List.of(410, 410, 410);
    /** Mean 60, SD 2: one beat is half a z. */
    private static final List<Integer> PULSE_60 = List.of(58, 62, 58, 62, 58, 62, 58, 62);
    /** Weighted mean 0.28 → +3. */
    private static final Morning PLUS_3 = new Morning(7, 7, 5, 4, false, null);
    /** Weighted mean −0.4 → −4. */
    private static final Morning MINUS_4 = new Morning(3, 4, 6, 7, false, null);
    private static final Morning BAD = new Morning(2, 3, 8, 7, false, null);

    private final BoopRegeneracio regen = new BoopRegeneracio();

    private static BoopDay day(Integer lastMin, int target, List<Integer> prev, Integer rhr, List<Integer> history,
                               Morning morning, Kimelo kimelo) {
        Sleep s = lastMin == null ? null
            : new Sleep(null, "23:00", "07:00", lastMin, null, null, null, null, null, List.of());
        return new BoopDay(LocalDate.of(2026, 12, 12), s, target, LocalTime.of(23, 0), 5, List.of(), List.of(),
            history.isEmpty() ? null : (Double) history.stream().mapToInt(Integer::intValue).average().orElseThrow(),
            null, rhr, null, null, null, null, new WorkoutLoad(0, 0), List.of(), 0, 2000, 0, 0, 0, 0, List.of(), null,
            List.of(), null, null, null).withRegen(new RegenInputs(prev, history, morning, kimelo));
    }

    private static Contributor row(Result r, String key) {
        return r.contributors().stream().filter(c -> c.key().equals(key)).findFirst().orElseThrow();
    }

    private static List<Integer> points(Result r) {
        return r.contributors().stream().map(Contributor::points).toList();
    }

    @Test
    void theNightPulseIsNamedAsWhatItIs() {
        // A ring writes no resting pulse: the night's pulse stands in, judged against earlier nights only (mezo-r36n9.526).
        BoopDay ring = day(430, 480, PREV_410, 59, PULSE_60, PLUS_3, null);
        ring = ring.withRegen(new RegenInputs(PREV_410, PULSE_60, PLUS_3, null, true));

        Result r = regen.compute(ring, 40);

        assertThat(row(r, "pulzus").label()).isEqualTo("Éjszakai pulzus");
        assertThat(r.score()).isEqualTo(regen.compute(day(430, 480, PREV_410, 59, PULSE_60, PLUS_3, null), 40).score());
        assertThat(row(regen.compute(day(430, 480, PREV_410, 59, PULSE_60, PLUS_3, null), 40), "pulzus").label())
            .isEqualTo("Nyugalmi pulzus");
    }

    // The waiting counts of the pulse signal (mezo-r36n9.526): earlier readings of the kind in use.

    @Test
    void thePulseWaitsWithItsReadingCount_untilItHasSeven() {
        List<Integer> six = java.util.Collections.nCopies(BoopRegeneracio.MIN_PULSE_READINGS - 1, 60);
        BoopDay watch = day(430, 480, PREV_410, 59, six, PLUS_3, null);
        BoopDay ring = watch.withRegen(new RegenInputs(PREV_410, six, PLUS_3, null, true));

        assertThat(BoopRegeneracio.pulseWait(watch).counts()).containsExactly(
            Waiting.count(6, BoopRegeneracio.MIN_PULSE_READINGS, Waiting.Unit.DAY));
        assertThat(BoopRegeneracio.pulseWait(ring).counts()).containsExactly(
            Waiting.count(6, BoopRegeneracio.MIN_PULSE_READINGS, Waiting.Unit.NIGHT));
        assertThat(BoopRegeneracio.pulseWait(ring).state()).isEqualTo(Waiting.State.COLLECTING);
    }

    @Test
    void thePulseHasNoWait_onceItHasSevenReadingsOrMore() {
        List<Integer> seven = java.util.Collections.nCopies(BoopRegeneracio.MIN_PULSE_READINGS, 60);
        List<Integer> many = java.util.Collections.nCopies(40, 60);

        assertThat(BoopRegeneracio.pulseWait(day(430, 480, PREV_410, 59, seven, PLUS_3, null))).isNull();
        assertThat(BoopRegeneracio.pulseWait(day(430, 480, PREV_410, 59, many, PLUS_3, null))).isNull();
    }

    @Test
    void thePulseWaitsFromZero_withoutAnyReading() {
        assertThat(BoopRegeneracio.pulseWait(day(430, 480, PREV_410, null, List.of(), PLUS_3, null)).counts())
            .containsExactly(Waiting.count(0, BoopRegeneracio.MIN_PULSE_READINGS, Waiting.Unit.DAY));
    }

    @Test
    void allSignals() {
        Result r = regen.compute(day(430, 480, PREV_410, 59, PULSE_60, PLUS_3, null), 40);
        assertThat(r.score()).isEqualTo(83);
        assertThat(points(r)).containsExactly(6, 3, 1, 3);
        assertThat(r.state()).isEqualTo(State.OK);
        assertThat(r.usedSignals()).isEqualTo(4);
        assertThat(r.pulzus()).isEqualTo(79);
        assertThat(r.warning()).isNull();
    }

    @Test
    void noPulseLetsTheOthersCarryItsWeight() {
        Result r = regen.compute(day(400, 480, PREV_410, null, PULSE_60, MINUS_4, null), 40);
        assertThat(r.score()).isEqualTo(72);
        assertThat(points(r)).containsExactly(4, null, 2, -4);
        assertThat(row(r, "pulzus").status()).isEqualTo(Status.MISSING);
        assertThat(r.pulzus()).isNull();
        assertThat(r.usedSignals()).isEqualTo(3);
        assertThat(row(r, "alvas").detail()).isEqualTo("Tegnap 6\u00a0ó\u00a040\u00a0p, az előző napok átlaga 6\u00a0ó\u00a050\u00a0p");
    }

    @Test
    void estimateFromThePreviousNights() {
        Result r = regen.compute(day(null, 480, List.of(410, 410), null, PULSE_60, null, null), 40);
        assertThat(r.score()).isEqualTo(77);
        assertThat(r.state()).isEqualTo(State.ESTIMATE);
        assertThat(r.usedSignals()).isEqualTo(2);
    }

    @Test
    void oneOldNightIsNotEnough() {
        Result r = regen.compute(day(null, 480, List.of(410), null, List.of(), null, null), 40);
        assertThat(r.score()).isNull();
        assertThat(r.state()).isEqualTo(State.NODATA);
        assertThat(r.usedSignals()).isZero();
        assertThat(r.contributors()).extracting(Contributor::key)
            .containsExactly("alvas", "pulzus", "terheles", "checkin");
        assertThat(r.contributors()).allSatisfy(c -> {
            assertThat(c.points()).isNull();
            assertThat(c.detail()).isNotBlank();
        });
    }

    @Test
    void loadAndCheckinAloneGiveNoScore() {
        Result r = regen.compute(day(null, 480, List.of(), null, List.of(), PLUS_3, Kimelo.BETEG), 40);
        assertThat(r.score()).isNull();
        assertThat(r.state()).isEqualTo(State.NODATA);
        assertThat(r.usedSignals()).isZero();
    }

    @Test
    void todaysPulseAloneIsAScore() {
        Result r = regen.compute(day(null, 480, List.of(), 60, PULSE_60, null, null), null);
        assertThat(r.score()).isEqualTo(70);
        assertThat(r.state()).isEqualTo(State.OK);
    }

    @Test
    void shortNightCeiling() {
        List<Integer> full = List.of(480, 480, 480);
        assertThat(regen.compute(day(240, 480, full, null, List.of(), null, null), 10).score()).isEqualTo(49);
        assertThat(regen.compute(day(270, 480, full, 50, PULSE_60, null, null), 10).score()).isEqualTo(62);
        assertThat(regen.compute(day(300, 480, full, 50, PULSE_60, null, null), 10).score()).isEqualTo(74);
        Result r = regen.compute(day(240, 480, full, 50, PULSE_60, null, null), 10);
        assertThat(r.score()).isEqualTo(49);
        assertThat(row(r, "alvas").points()).isLessThan(-30);
    }

    @Test
    void pulseNeedsSevenReadings() {
        Result r = regen.compute(day(480, 480, List.of(), 60, List.of(60, 60, 60, 60, 60, 60), null, null), null);
        assertThat(row(r, "pulzus").status()).isEqualTo(Status.LEARNING);
        assertThat(row(r, "pulzus").points()).isNull();
        assertThat(row(r, "pulzus").detail()).contains("6/7");
        assertThat(r.pulzus()).isNull();
    }

    @Test
    void constantPulseDoesNotSwingOnOneBeat() {
        Result r = regen.compute(day(null, 480, List.of(), 61, Collections.nCopies(20, 60), null, null), null);
        assertThat(r.pulzus()).isEqualTo(61);
        assertThat(r.score()).isEqualTo(61);
    }

    @Test
    void checkinScale() {
        assertThat(checkin(new Morning(10, 10, 1, 1, false, null)).points()).isEqualTo(10);
        assertThat(checkin(new Morning(1, 1, 10, 10, true, 10)).points()).isEqualTo(-10);
        assertThat(checkin(new Morning(1, null, null, null, null, null)).points()).isEqualTo(-10);
        Contributor skipped = checkin(new Morning(null, null, null, null, null, null));
        assertThat(skipped.status()).isEqualTo(Status.MISSING);
        assertThat(skipped.points()).isNull();
        assertThat(checkin(null).status()).isEqualTo(Status.MISSING);
    }

    private Contributor checkin(Morning m) {
        // a pulse a little off 70 both ways leaves room for ±10
        return row(regen.compute(day(null, 480, List.of(), 60, PULSE_60, m, null), null), "checkin");
    }

    @Test
    void aPlusFromLowSorenessAndStressSaysSo() {
        Contributor c = checkin(new Morning(null, 6, 1, 1, false, null));
        assertThat(c.points()).isPositive();
        assertThat(c.detail()).isEqualTo("Alig van izomlázad, nyugodt vagy");
    }

    /** Spec §6.1: the pulse card's words and the breakdown row come from the same bands, and neither diagnoses. */
    @Test
    void thePulseWordsAgreeWithItsRow() {
        BoopScores scores = new BoopScores(9000);
        // mean 60.6, SD 2 (floored): 61 → z −0.2; 63 → z −1.2
        List<Integer> history = List.of(60, 61, 61, 60, 61, 61, 60, 61, 60, 61);
        for (int rhr : List.of(58, 61, 62, 63, 66)) {
            BoopDay d = day(430, 480, PREV_410, rhr, history, null, null);
            var s = scores.compute(d, LocalTime.of(9, 0));
            String row = row(s.regeneracio(), "pulzus").detail().toLowerCase(java.util.Locale.ROOT);
            var v = new RuleVerdicts(9000).write(d, s, LocalTime.of(9, 0));
            String words = (v.pulzus().headline() + " " + v.pulzus().sentence() + " "
                + v.brief().stream().map(l -> l.text()).toList()).toLowerCase(java.util.Locale.ROOT);
            assertThat(words).as("pulse %d", rhr).doesNotContain("betegség");
            assertThat(words).as("pulse %d", rhr).doesNotContain(rhr + " a szokásos " + rhr);
            assertThat(words.contains("magasabb")).as("pulse %d: %s / %s", rhr, row, words).isEqualTo(row.contains("magasabb"));
            assertThat(words.contains("nyugodt")).as("pulse %d: %s / %s", rhr, row, words).isEqualTo(row.contains("nyugodtabb"));
        }
    }

    @Test
    void kimeloCapsTheScore() {
        // pulse 59: 79
        Result ill = regen.compute(day(null, 480, List.of(), 59, PULSE_60, null, Kimelo.BETEG), null);
        assertThat(ill.score()).isEqualTo(45);
        assertThat(row(ill, "kimelo").points()).isEqualTo(-34);
        assertThat(ill.usedSignals()).isEqualTo(1);
        assertThat(regen.compute(day(null, 480, List.of(), 59, PULSE_60, null, Kimelo.EGYEB), null).score())
            .isEqualTo(65);
        // pulse 64: z −2 → 34, already under the cap
        Result low = regen.compute(day(null, 480, List.of(), 64, PULSE_60, null, Kimelo.BETEG), null);
        assertThat(low.score()).isEqualTo(34);
        assertThat(row(low, "kimelo").points()).isZero();
    }

    @Test
    void warningNeedsAHighPulseAndOneMore() {
        // 63 = z −1.5
        assertThat(regen.compute(day(480, 480, PREV_410, 63, PULSE_60, BAD, null), 40).warning()).isNotBlank();
        assertThat(regen.compute(day(330, 480, PREV_410, 63, PULSE_60, null, null), 40).warning()).isNotBlank();
        assertThat(regen.compute(day(480, 480, PREV_410, 63, PULSE_60, null, null), 40).warning()).isNull();
        assertThat(regen.compute(day(330, 480, PREV_410, 62, PULSE_60, BAD, null), 40).warning()).isNull();
    }

    @Test
    void zeroNightAndZeroTargetAreUnknown() {
        assertThat(regen.compute(day(0, 480, List.of(), null, List.of(), null, null), 40).score()).isNull();
        assertThat(regen.compute(day(480, 0, PREV_410, null, List.of(), null, null), 40).score()).isNull();
    }

    @Test
    void pointsAlwaysAddUp() {
        Random rnd = new Random(288_21);
        for (int i = 0; i < 10_000; i++) {
            Integer last = rnd.nextInt(4) == 0 ? null : rnd.nextInt(700);
            List<Integer> prev = rnd.ints(rnd.nextInt(7), 1, 650).boxed().toList();
            List<Integer> hist = rnd.ints(rnd.nextInt(60), 45, 75).boxed().toList();
            Integer rhr = rnd.nextBoolean() ? null : 40 + rnd.nextInt(60);
            Morning m = rnd.nextBoolean() ? null : new Morning(item(rnd), item(rnd), item(rnd), item(rnd),
                rnd.nextBoolean(), item(rnd));
            Kimelo k = switch (rnd.nextInt(6)) { case 0 -> Kimelo.BETEG; case 1 -> Kimelo.EGYEB; default -> null; };
            Result r = regen.compute(day(last, 480, prev, rhr, hist, m, k),
                rnd.nextInt(5) == 0 ? null : rnd.nextInt(160));
            if (r.score() == null) {
                assertThat(points(r)).containsOnlyNulls();
                continue;
            }
            int sum = points(r).stream().filter(Objects::nonNull).mapToInt(Integer::intValue).sum();
            assertThat(70 + sum).isEqualTo(r.score());
            assertThat(r.score()).isBetween(0, 100);
            Integer ch = row(r, "checkin").points();
            assertThat(ch == null ? 0 : ch).isBetween(-10, 10);
        }
    }

    private static Integer item(Random rnd) {
        return rnd.nextInt(4) == 0 ? null : 1 + rnd.nextInt(10);
    }
}
