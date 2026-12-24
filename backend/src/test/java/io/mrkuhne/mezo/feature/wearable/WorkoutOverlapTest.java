package io.mrkuhne.mezo.feature.wearable;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.wearable.entity.WearableWorkoutEntity;
import io.mrkuhne.mezo.feature.wearable.service.WorkoutOverlap;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;

/** One session recorded by several devices counts once, and a ring app's copy never beats the watch's (mezo-r36n9.526). */
class WorkoutOverlapTest {

    private static final Instant T0 = Instant.parse("2026-03-02T17:00:00Z");
    private static final String WATCH = "com.example.watchapp";
    private static final String RING = "com.ouraring.oura";

    @Test
    void watchRowBeatsRingRow() {
        WearableWorkoutEntity watch = row(1, WATCH, 0, 60, 300);
        WearableWorkoutEntity ring = row(2, RING, 2, 61, 420);

        assertThat(WorkoutOverlap.distinct(List.of(ring, watch))).containsExactly(watch);
    }

    @Test
    void threeSourcesOneSurvivor() {
        WearableWorkoutEntity ring = row(1, "com.ultrahuman.app", 0, 55, 380);
        WearableWorkoutEntity phone = row(2, "com.example.phone", 1, 50, null);
        WearableWorkoutEntity watch = row(3, WATCH, 0, 58, 310);

        assertThat(WorkoutOverlap.distinct(List.of(ring, phone, watch))).containsExactly(watch);
    }

    @Test
    void touchingButUnderHalfStaysSeparate() {
        WearableWorkoutEntity walk = row(1, RING, 0, 90, 250);
        WearableWorkoutEntity gym = row(2, WATCH, 75, 115, 280);   // 15 of its 40 minutes overlap

        assertThat(WorkoutOverlap.distinct(List.of(walk, gym))).containsExactly(walk, gym);
    }

    @Test
    void halfOfTheShorterIsEnough() {
        WearableWorkoutEntity longer = row(1, WATCH, 0, 90, 400);
        WearableWorkoutEntity shorter = row(2, RING, 70, 110, 200);   // 20 of its 40 minutes overlap

        assertThat(WorkoutOverlap.distinct(List.of(longer, shorter))).containsExactly(longer);
    }

    @Test
    void withEnergyBeatsWithout() {
        WearableWorkoutEntity bare = row(1, WATCH, 0, 60, null);
        WearableWorkoutEntity withEnergy = row(2, "com.example.other", 0, 45, 260);

        assertThat(WorkoutOverlap.distinct(List.of(bare, withEnergy))).containsExactly(withEnergy);
    }

    @Test
    void longerBeatsShorter() {
        WearableWorkoutEntity shorter = row(1, WATCH, 0, 40, 200);
        WearableWorkoutEntity longer = row(2, "com.example.other", 0, 60, 200);

        assertThat(WorkoutOverlap.distinct(List.of(shorter, longer))).containsExactly(longer);
    }

    @Test
    void ringNamedOnlyBySourceNameStillLoses() {
        WearableWorkoutEntity ring = row(1, null, 0, 60, 400);
        ring.setSourceName("RingConn");
        WearableWorkoutEntity watch = row(2, WATCH, 0, 60, 300);

        assertThat(WorkoutOverlap.distinct(List.of(ring, watch))).containsExactly(watch);
    }

    @Test
    void rowWithoutTimesIsKept() {
        WearableWorkoutEntity open = row(1, WATCH, 0, 60, 300);
        open.setEndAt(null);
        WearableWorkoutEntity other = row(2, RING, 0, 60, 300);

        assertThat(WorkoutOverlap.distinct(List.of(open, other))).containsExactly(open, other);
    }

    @Test
    void separateSessionsKeepTheirOrder() {
        WearableWorkoutEntity morning = row(1, WATCH, 0, 30, 150);
        WearableWorkoutEntity evening = row(2, RING, 600, 640, 200);

        assertThat(WorkoutOverlap.distinct(List.of(morning, evening))).containsExactly(morning, evening);
    }

    @Test
    void aLongRowOverTwoSessionsDropsOnlyItself() {
        WearableWorkoutEntity gym = row(1, WATCH, 0, 60, 300);
        WearableWorkoutEntity walk = row(2, WATCH, 65, 95, 120);
        WearableWorkoutEntity ringAllAfternoon = row(3, RING, -5, 100, 480);   // covers both, a copy of neither alone

        assertThat(WorkoutOverlap.distinct(List.of(gym, walk, ringAllAfternoon))).containsExactly(gym, walk);
        assertThat(WorkoutOverlap.distinct(List.of(ringAllAfternoon, walk, gym))).containsExactly(walk, gym);
    }

    @Test
    void aChainOfCopiesKeepsTheBestAndWhatItDoesNotCover() {
        WearableWorkoutEntity first = row(1, WATCH, 0, 40, 200);
        WearableWorkoutEntity bridge = row(2, RING, 20, 80, 300);    // half of each neighbour
        WearableWorkoutEntity second = row(3, WATCH, 60, 100, 200);

        assertThat(WorkoutOverlap.distinct(List.of(first, bridge, second))).containsExactly(first, second);
    }

    /** Two equal copies: the one with more energy, whichever was stored first (ids are random). */
    @Test
    void amongEqualCopiesTheLargerEnergyWins() {
        WearableWorkoutEntity smaller = row(1, WATCH, 0, 60, 398);
        WearableWorkoutEntity larger = row(2, WATCH, 0, 60, 412);

        assertThat(WorkoutOverlap.distinct(List.of(smaller, larger))).containsExactly(larger);
        assertThat(WorkoutOverlap.distinct(List.of(larger, smaller))).containsExactly(larger);
    }

    @Test
    void nothingIsMutated() {
        WearableWorkoutEntity watch = row(1, WATCH, 0, 60, 300);
        WearableWorkoutEntity ring = row(2, RING, 0, 60, 420);
        List<WearableWorkoutEntity> input = List.of(ring, watch);

        WorkoutOverlap.distinct(input);

        assertThat(input).containsExactly(ring, watch);
        assertThat(ring.getKcal()).isEqualTo(420);
        assertThat(ring.isDeleted()).isFalse();
    }

    private static WearableWorkoutEntity row(int n, String bundle, int startMin, int endMin, Integer kcal) {
        WearableWorkoutEntity w = new WearableWorkoutEntity();
        w.setId(new UUID(0, n));
        w.setSourceBundle(bundle);
        w.setStartAt(T0.plusSeconds(startMin * 60L));
        w.setEndAt(T0.plusSeconds(endMin * 60L));
        w.setKcal(kcal);
        return w;
    }
}
