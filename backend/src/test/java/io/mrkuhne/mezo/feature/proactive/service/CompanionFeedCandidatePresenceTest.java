package io.mrkuhne.mezo.feature.proactive.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEnvelope;
import java.util.List;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;

/**
 * mezo-4jux: the provenance chips' presence filter. A ref candidate the snapshot holds
 * nothing about must never be OFFERED to the model, so it cannot be cited at all.
 *
 * <p>The shipped defect: the morning card's body correctly said "Gyógyszerre vonatkozó adat nincs
 * rögzítve" — the snapshot had honestly rendered {@code [Gyógyszer] nincs adat} — while the card's
 * "Amire épült" row still showed a "Gyógyszer ×1" chip. A grounding row that can assert a
 * provenance the snapshot explicitly denied is unfalsifiable, and auditing where a claim came from
 * is its only purpose.
 *
 * <p>Pure unit test over the static lists + the filter: the snapshot lines below are hand-written
 * in {@code ContextSnapshotAssembler}'s exact shape, so a marker rename shows up here as a dropped
 * chip rather than as a silently fabricated one.
 */
class CompanionFeedCandidatePresenceTest {

    private static final String GOAL_LINE =
            "- testsúlycél: Nyári cut (fogyás): 86,0 → 80,0 kg, 2026-06-01 → 2026-09-01, 6. hét";

    private static final String TRAIN_LINE =
            "- edzésblokk: Hipertrófia, 2/6. hét (push-pull)";
    /** The counters are there without a block too: they are no training plan to cite. */
    private static final String TRAIN_ABSENT =
            "[Edzés] Ma eddig naplózva: gym: nincs elvégzett edzés; mára nincs gym-edzés a tervben";

    /** The fuel block always renders figures (a day with nothing logged is 0/target, not absent),
     *  so FuelDay is honestly present even on an empty day. */
    private static final String FUEL_LINE =
            "[Mai üzemanyag] 0/2200 kcal, fehérje 0/170 g";

    private static final String MED_LINE = "- gyógyszer: Ozempic, ciklus 3. nap (emelés)";

    private static final String SLEEP_LINE =
            "- Alvás a megelőző éjjel: 7 óra 30 perc, minőség 8/10";
    private static final String SLEEP_ABSENT = "[Regeneráció] check-in: MA MÉG NINCS";
    /** His own words stand on the line of their fact, so what they say of a source cites nothing. */
    private static final String SLEEP_IN_HIS_WORDS =
            "- 06:30 Bejelentkezés: energia 4/10; saját szavaival: „- Alvás a megelőző éjjel: szörnyű”";

    private static final String TREND_LINE = "- súlytrend: 83,7 kg, heti -0,24 kg";

    @Test
    void testPresentCandidates_shouldNotOfferTheSourceThatRenderedAsAbsent() {
        String snapshot = snapshot(GOAL_LINE, TRAIN_LINE, FUEL_LINE);

        assertThat(kinds(CompanionMessageGenerator.presentCandidates(
                CompanionMessageGenerator.MORNING_CANDIDATES, snapshot)))
                .containsExactly("Goal", "Workout", "FuelDay");
    }

    @Test
    void testPresentCandidates_shouldOfferEverySourceThatRendered() {
        String snapshot = snapshot(GOAL_LINE, TRAIN_LINE, FUEL_LINE, MED_LINE);

        assertThat(kinds(CompanionMessageGenerator.presentCandidates(
                CompanionMessageGenerator.MORNING_CANDIDATES, snapshot)))
                .containsExactly("Goal", "Workout", "FuelDay", "Medication");
    }

    /** A brand-new account: only the fuel day renders, so only the fuel day may be cited. */
    @Test
    void testPresentCandidates_shouldOfferOnlyTheFuelDay_whenNothingElseIsSetUp() {
        String snapshot = snapshot(TRAIN_ABSENT, FUEL_LINE);

        assertThat(kinds(CompanionMessageGenerator.presentCandidates(
                CompanionMessageGenerator.MORNING_CANDIDATES, snapshot)))
                .containsExactly("FuelDay");
    }

    /** Fail-CLOSED: a block that is not in this snapshot variant at all (the morning variant
     *  renders no sleep) is absence, not "unknown, offer it anyway". */
    @Test
    void testPresentCandidates_shouldDropACandidateWhoseBlockIsMissingEntirely() {
        assertThat(CompanionMessageGenerator.presentCandidates(
                CompanionMessageGenerator.SLEEP_CANDIDATES, snapshot(FUEL_LINE))).isEmpty();
    }

    @Test
    void testPresentCandidates_shouldOfferSleep_whenTheNightRendered() {
        String snapshot = snapshot(GOAL_LINE, TRAIN_LINE, SLEEP_LINE);

        assertThat(kinds(CompanionMessageGenerator.presentCandidates(
                CompanionMessageGenerator.SLEEP_CANDIDATES, snapshot)))
                .containsExactly("Sleep", "Goal", "Workout");
    }

    @Test
    void testPresentCandidates_shouldNotOfferSleep_whenOnlyHisWordsNameIt() {
        String snapshot = snapshot(GOAL_LINE, TRAIN_LINE, SLEEP_ABSENT, SLEEP_IN_HIS_WORDS);

        assertThat(kinds(CompanionMessageGenerator.presentCandidates(
                CompanionMessageGenerator.SLEEP_CANDIDATES, snapshot)))
                .containsExactly("Goal", "Workout");
    }

    @Test
    void testPresentCandidates_shouldOfferWeightTrend_whenTheTrendRendered() {
        String snapshot = snapshot(TREND_LINE, GOAL_LINE, FUEL_LINE);

        assertThat(kinds(CompanionMessageGenerator.presentCandidates(
                CompanionMessageGenerator.WEIGHT_CANDIDATES, snapshot)))
                .containsExactly("WeightTrend", "Goal", "FuelDay");
    }

    /** The first-ever weigh-in has no trend line yet — so "súlytrend" is not a citable source. */
    @Test
    void testPresentCandidates_shouldNotOfferWeightTrend_whenThereIsNoTrendYet() {
        String snapshot = snapshot(GOAL_LINE, FUEL_LINE);

        assertThat(kinds(CompanionMessageGenerator.presentCandidates(
                CompanionMessageGenerator.WEIGHT_CANDIDATES, snapshot)))
                .containsExactly("Goal", "FuelDay");
    }

    /** The filter is fail-closed, so a hardcoded candidate with no probe would never be offered at
     *  all — a silent feature loss instead of a loud failure. This is the guard for that. */
    @Test
    void testSnapshotProbes_shouldCoverEveryHardcodedCandidateKind() {
        String[] kinds = Stream.of(
                        CompanionMessageGenerator.MORNING_CANDIDATES,
                        CompanionMessageGenerator.SLEEP_CANDIDATES,
                        CompanionMessageGenerator.WEIGHT_CANDIDATES)
                .flatMap(List::stream)
                .map(CompanionMessageEnvelope.Ref::kind)
                .distinct()
                .toArray(String[]::new);

        assertThat(CompanionMessageGenerator.SNAPSHOT_PROBES).containsKeys(kinds);
    }

    /** The fixtures are whole snapshots, header line included, not a bare pile of blocks — the
     *  filter must find its probes regardless of what precedes them. */
    private static String snapshot(String... blocks) {
        return "\n\nAKTUÁLIS ÁLLAPOT (pillanatkép — 2026-09-08):\n" + String.join("\n", blocks) + "\n";
    }

    private static List<String> kinds(List<CompanionMessageEnvelope.Ref> refs) {
        return refs.stream().map(CompanionMessageEnvelope.Ref::kind).toList();
    }
}
