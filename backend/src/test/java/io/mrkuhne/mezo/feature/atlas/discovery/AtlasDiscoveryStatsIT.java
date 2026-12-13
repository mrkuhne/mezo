package io.mrkuhne.mezo.feature.atlas.discovery;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasDiscovery;
import io.mrkuhne.mezo.api.dto.AtlasDiscoveryList;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.TestPlanEnvelope;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import java.math.BigDecimal;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;

/** The confounder check against a constructed answer: a third series that drives both sides of the pair. */
class AtlasDiscoveryStatsIT extends AtlasW4Support {

    // sleep hours drive both: steps = 4000 + 800 * sleep + noise, resting pulse = 95 - 4 * sleep + noise (constructed once)
    private static final double[] SLEEP = {5.0, 8.5, 7.5, 6.5, 5.5, 9.0, 8.0, 7.0, 6.0, 5.0, 8.5, 7.5, 6.5, 5.5, 9.0, 8.0, 7.0,
        6.0, 5.0, 8.5, 7.5, 6.5, 5.5, 9.0, 8.0, 7.0, 6.0, 5.0, 8.5, 7.5};
    private static final int[] STEPS = {7971, 10836, 10255, 9179, 8405, 11252, 10211, 9607, 8878, 8176, 10556, 9882, 8954, 8586,
        11316, 10125, 9889, 9079, 8092, 10869, 9794, 8909, 8417, 10936, 10214, 9445, 8518, 7978, 10764, 10205};
    private static final int[] HR = {75, 61, 65, 69, 73, 58, 64, 68, 72, 76, 60, 64, 68, 72, 60, 63, 68, 71, 76, 62, 64, 68, 74, 59,
        64, 67, 70, 75, 62, 64};

    @Autowired private SleepLogPopulator sleepLogs;

    @Test
    void testConfounder_shouldFlagTheThirdSeriesThatExplainsThePair() {
        var auth = ownerAuthHeaders();
        var owner = ownerId();
        for (int i = 0; i < 30; i++) {
            var day = yesterday().minusDays(29L - i);
            dailyMetrics.createDay(owner, day, STEPS[i], HR[i]);
            sleepLogs.createSleepLog(owner, day, BigDecimal.valueOf(SLEEP[i]), 3);
        }
        stepsToHr(owner, PatternEntity.STATUS_MONITORING, 42, 14);

        AtlasDiscovery d = getForBody("/api/atlas/discoveries", auth, HttpStatus.OK, AtlasDiscoveryList.class).getDiscoveries().getFirst();

        assertThat(d.getEffect().getValue().doubleValue()).isBetween(-0.98, -0.95); // the raw association is strong...
        var sleep = d.getConfounders().stream().filter(c -> "sleep-duration-h".equals(c.getMetric())).findFirst().orElseThrow();
        assertThat(sleep.getWeakens()).isTrue(); // ...and sleep explains most of it (partial about +0.33, the sign flips)
        assertThat(sleep.getPartialValue().doubleValue()).isBetween(0.2, 0.45);
        assertThat(d.getUncertainty().getReasons()).contains("confounded");
        assertThat(d.getUncertainty().getLevel()).isIn("moderate", "high");
        assertThat(d.getUncertainty().getNote()).containsIgnoringCase("harmadik tényező");
    }

    @Test
    void testConfounder_shouldStayQuiet_whenTheThirdSeriesIsUnrelated() {
        var auth = ownerAuthHeaders();
        var owner = ownerId();
        seedStrongPair(owner, 30);
        for (int i = 0; i < 30; i++) {
            // sleep alternates 7 / 8 hours, unrelated to the steadily rising steps
            sleepLogs.createSleepLog(owner, yesterday().minusDays(29L - i), BigDecimal.valueOf(i % 2 == 0 ? 7.0 : 8.0), 3);
        }
        stepsToHr(owner, PatternEntity.STATUS_MONITORING, 42, 14);

        AtlasDiscovery d = getForBody("/api/atlas/discoveries", auth, HttpStatus.OK, AtlasDiscoveryList.class).getDiscoveries().getFirst();

        assertThat(d.getConfounders()).filteredOn(c -> "sleep-duration-h".equals(c.getMetric()))
            .allSatisfy(c -> assertThat(c.getWeakens()).isFalse());
    }

    // constructed once: over 30 days r(steps, pulse) = -0.317 (p 0.088) and the same pair read 3 days later r = -0.100 (p 0.62)
    private static final int[] BORDER_STEPS = {9500, 6450, 8200, 9800, 11400, 9850, 7800, 6550, 9250, 11900, 8200, 8500, 8650,
        6100, 6200, 6650, 11400, 8800, 10150, 7400, 11100, 8200, 6500, 9150, 8100, 11850, 9850, 9450, 8650, 11350};
    private static final int[] BORDER_HR = {61, 69, 60, 62, 68, 68, 73, 71, 61, 72, 68, 64, 63, 71, 62, 68, 70, 71, 59, 64, 64,
        73, 70, 67, 74, 58, 66, 59, 63, 59};

    @Test
    void testCorrection_shouldCountAPairTooWeakToListInTheFamily() {
        var auth = ownerAuthHeaders();
        var owner = ownerId();
        for (int i = 0; i < 30; i++) {
            dailyMetrics.createDay(owner, yesterday().minusDays(29L - i), BORDER_STEPS[i], BORDER_HR[i]);
        }
        stepsToHr(owner, PatternEntity.STATUS_MONITORING, 30, 14); // borderline: p 0.088 passes q = 0.10 alone
        // a second row on the same series read 3 days later: |effect| 0.10 is below the listing floor, but its p still counts
        patterns.reflection(owner, new TestPlanEnvelope("steps", "resting-hr", 3, "negative", 14, 3, 30), PatternEntity.STATUS_MONITORING);

        var discoveries = getForBody("/api/atlas/discoveries", auth, HttpStatus.OK, AtlasDiscoveryList.class).getDiscoveries();

        assertThat(discoveries).hasSize(1); // the weak row is not listed...
        AtlasDiscovery d = discoveries.getFirst();
        assertThat(d.getSignificance().getpValue().doubleValue()).isBetween(0.05, 0.10);
        assertThat(d.getSignificance().getTestedTogether()).isEqualTo(2); // ...but it is in the family
        assertThat(d.getSignificance().getSurvivesCorrection()).isFalse(); // so the borderline pair no longer survives (0.088 > 0.05)
    }
}
