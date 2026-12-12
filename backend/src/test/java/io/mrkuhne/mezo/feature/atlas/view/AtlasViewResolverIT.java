package io.mrkuhne.mezo.feature.atlas.view;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.feature.atlas.view.service.AtlasViewService;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;

/** Every data kind over synthetic days: maths, gaps, caps, data use. */
class AtlasViewResolverIT extends AbstractAtlasViewIT {

    @Test
    void testMetric_shouldAverageThePeriodAndCompareWithThePreviousOne_whenThereAreGaps() {
        UUID owner = newOwner();
        seedSleep(owner, 13, 7, 6.0, 6);
        seedSleep(owner, 6, 0, 7.5, 8, 3);

        AtlasBlock block = only(compose(owner, req("metric", "metric", "SLEEP_DURATION_H", "days", 7)));

        assertThat(block.getType()).isEqualTo("metric");
        assertThat(block.getId()).isEqualTo("v0");
        Map<String, Object> p = block.getPayload();
        assertThat(num(map(p.get("value")).get("value"))).isEqualTo(7.5);
        assertThat(map(p.get("value")).get("formatted")).isEqualTo("7 ó 30 p");
        assertThat(map(p.get("delta")).get("direction")).isEqualTo("up");
        assertThat(num(map(p.get("delta")).get("value"))).isEqualTo(1.5);
        assertThat(num(map(p.get("delta")).get("percent"))).isEqualTo(25.0);
        assertThat(p.get("sampleSize")).isEqualTo(6);
        assertThat(block.getUncertainty().getLevel()).isEqualTo("insufficient");
        assertThat(block.getEvidenceRefs()).singleElement().asString().startsWith("metric:SLEEP_DURATION_H:");
    }

    @Test
    void testMetric_shouldStandAboveTheOwnBaseline_andBeSolid_whenThereIsALongSteadyHistory() {
        UUID owner = newOwner();
        seedSleep(owner, 40, 7, 6.5, 6);
        seedSleep(owner, 6, 0, 8.5, 8);

        AtlasViewService.Composed c = compose(owner, req("metric", "metric", "sleep-duration-h", "days", 7));

        AtlasBlock block = only(c);
        assertThat(block.getPayload().get("standing")).isEqualTo("above");
        assertThat(num(map(block.getPayload().get("baseline")).get("value"))).isEqualTo(6.5);
        assertThat(c.digests()).singleElement().asString().contains("8 ó 30 p").contains("(8,5)");
    }

    @Test
    void testMetric_shouldBeInsufficient_whenNothingIsLogged() {
        AtlasBlock block = only(compose(newOwner(), req("metric", "metric", "SLEEP_DURATION_H")));

        assertThat(map(block.getPayload().get("value")).get("formatted")).isEqualTo("–");
        assertThat(map(block.getPayload().get("value"))).doesNotContainKey("value");
        assertThat(block.getPayload()).doesNotContainKey("delta");
        assertThat(block.getUncertainty().getLevel()).isEqualTo("insufficient");
        assertThat(block.getUncertainty().getSampleSize()).isZero();
    }

    @Test
    void testMetric_shouldRefuse_whenTheMetricIsUnknownOrMissing() {
        UUID owner = newOwner();

        AtlasViewService.Composed c = compose(owner, req("metric", "metric", "NOT_A_METRIC"), req("metric"));

        assertThat(c.response().getBlocks()).isEmpty();
        assertThat(c.refusals()).hasSize(2);
        assertThat(c.refusals().getFirst()).contains("Ismeretlen mutató");
    }

    @Test
    void testMetric_shouldRefuse_whenTheDomainIsSwitchedOffForAtlas() {
        UUID owner = newOwner();
        seedSleep(owner, 6, 0, 7.0, 7);
        dataUse.set(owner, Map.of("sleep", false));

        AtlasViewService.Composed c = compose(owner, req("metric", "metric", "SLEEP_DURATION_H"),
            req("metric_group", "metrics", List.of("SLEEP_QUALITY", "STEPS")));

        assertThat(c.refusals()).first().asString().contains("ki vannak kapcsolva");
        assertThat(c.response().getBlocks()).singleElement().satisfies(b -> {
            assertThat(b.getType()).isEqualTo("metric_group");
            assertThat((List<?>) b.getPayload().get("metrics")).hasSize(1);
        });
    }

    @Test
    void testMetricGroup_shouldCapTheMetricsAtSix() {
        UUID owner = newOwner();
        AtlasBlock block = only(compose(owner, req("metric_group", "metrics",
            List.of("SLEEP_DURATION_H", "SLEEP_QUALITY", "STEPS", "RESTING_HR", "HRV_MS", "DAILY_KCAL", "DAILY_WATER_ML", "CHECKIN_MOOD"))));

        assertThat((List<?>) block.getPayload().get("metrics")).hasSize(6);
    }

    @Test
    void testTimeSeries_shouldKeepTheGapsAndTheBaseline() {
        UUID owner = newOwner();
        seedSleep(owner, 40, 15, 7.0, 7);
        seedSleep(owner, 13, 0, 8.0, 8, 5, 4);

        AtlasBlock block = only(compose(owner, req("time_series", "metric", "SLEEP_DURATION_H", "days", 14)));

        Map<String, Object> p = block.getPayload();
        List<Map<String, Object>> points = points(p);
        assertThat(points).hasSize(14);
        assertThat(points.stream().filter(pt -> !pt.containsKey("value"))).hasSize(2);
        assertThat(points.get(8)).doesNotContainKey("value");
        assertThat(num(p.get("baseline"))).isEqualTo(7.0);
        assertThat(block.getUncertainty().getLevel()).isIn("moderate", "high");
    }

    @Test
    void testTimeSeries_shouldCapThePeriodAt180DaysAndAllowTwoSeries() {
        UUID owner = newOwner();

        AtlasBlock block = only(compose(owner, req("time_series", "metric", "SLEEP_DURATION_H", "metric2", "SLEEP_QUALITY", "days", 1000)));

        assertThat(map(((List<?>) block.getPayload().get("series")).getFirst()).get("points")).asList().hasSize(180);
        assertThat((List<?>) block.getPayload().get("series")).hasSize(2);
    }

    @Test
    void testComparison_shouldCompareTwoPeriodsWithTheirOwnSampleSizes() {
        UUID owner = newOwner();
        seedSleep(owner, 13, 7, 6.0, 6);
        seedSleep(owner, 6, 0, 7.0, 7, 0);

        AtlasBlock block = only(compose(owner, req("comparison", "metric", "SLEEP_DURATION_H", "days", 7, "compareDays", 7)));

        Map<String, Object> p = block.getPayload();
        assertThat(num(map(map(p.get("a")).get("value")).get("value"))).isEqualTo(7.0);
        assertThat(map(p.get("a")).get("sampleSize")).isEqualTo(6);
        assertThat(num(map(map(p.get("b")).get("value")).get("value"))).isEqualTo(6.0);
        assertThat(map(p.get("b")).get("sampleSize")).isEqualTo(7);
        assertThat(map(p.get("difference")).get("direction")).isEqualTo("up");
        assertThat(block.getEvidenceRefs()).hasSize(2);
    }

    @Test
    void testComparison_shouldAcceptExplicitDates_andRefuseAReversedPeriod() {
        UUID owner = newOwner();
        String a1 = today().minusDays(6).toString();
        String a2 = today().toString();

        AtlasViewService.Composed ok = compose(owner, req("comparison", "metric", "STEPS", "aFrom", a1, "aTo", a2,
            "bFrom", today().minusDays(13).toString(), "bTo", today().minusDays(7).toString()));
        AtlasViewService.Composed bad = compose(owner, req("comparison", "metric", "STEPS", "aFrom", a2, "aTo", a1,
            "bFrom", a1, "bTo", a2));

        assertThat(only(ok).getType()).isEqualTo("comparison");
        assertThat(bad.refusals()).hasSize(1);
    }

    @Test
    void testDistribution_shouldBucketTheValuesAndGiveTheMedian() {
        UUID owner = newOwner();
        for (int ago = 0; ago < 10; ago++) {
            sleep.createSleepLog(owner, today().minusDays(ago), java.math.BigDecimal.valueOf(6 + ago * 0.25), 7);
        }

        AtlasBlock block = only(compose(owner, req("distribution", "metric", "SLEEP_DURATION_H", "days", 30)));

        List<Map<String, Object>> buckets = list(block.getPayload().get("buckets"));
        assertThat(buckets.stream().mapToInt(b -> (Integer) b.get("count")).sum()).isEqualTo(10);
        assertThat(block.getPayload().get("sampleSize")).isEqualTo(10);
        assertThat(num(map(block.getPayload().get("median")).get("value"))).isEqualTo(7.13);
    }

    @Test
    void testRelationship_shouldDescribeAnAssociationWithoutCausalWording() {
        UUID owner = newOwner();
        for (int ago = 0; ago < 20; ago++) {
            sleep.createSleepLog(owner, today().minusDays(ago), java.math.BigDecimal.valueOf(6 + (ago % 5) * 0.5), 5 + ago % 5);
            final int energy = 3 + ago % 5;
            checkIns.createCheckIn(owner, today().minusDays(ago), "10:00", e -> e.setEnergy(energy));
        }

        AtlasViewService.Composed c = compose(owner, req("relationship", "metricX", "SLEEP_DURATION_H", "metricY", "CHECKIN_ENERGY"));

        AtlasBlock block = only(c);
        assertThat(block.getType()).isEqualTo("evidence");
        assertThat(block.getPayload().get("sampleSize")).isEqualTo(20);
        assertThat(list(block.getPayload().get("points"))).hasSize(20);
        assertThat((String) block.getPayload().get("statement")).contains("nem magyarázat").doesNotContain("okozza");
        assertThat(block.getUncertainty().getReasons()).contains("confounded");
    }

    @Test
    void testRelationship_shouldSayThereIsNotEnoughData_whenTheMetricsShareFewDays() {
        UUID owner = newOwner();
        sleep.createSleepLog(owner, today(), java.math.BigDecimal.valueOf(7), 7);

        AtlasBlock block = only(compose(owner, req("relationship", "metricX", "SLEEP_DURATION_H", "metricY", "STEPS")));

        assertThat(block.getPayload()).doesNotContainKey("effect");
        assertThat(block.getUncertainty().getLevel()).isEqualTo("insufficient");
    }

    @Test
    void testDataTable_shouldHaveOneRowPerDay_andDashesForGaps() {
        UUID owner = newOwner();
        seedSleep(owner, 2, 0, 7.0, 7, 1);

        AtlasBlock block = only(compose(owner, req("data_table", "metrics", List.of("SLEEP_DURATION_H", "SLEEP_QUALITY"), "days", 3)));

        List<Map<String, Object>> rows = list(block.getPayload().get("rows"));
        assertThat(rows).hasSize(3);
        assertThat(map(rows.get(1).get("cells")).get("SLEEP_DURATION_H")).isEqualTo("–");
        assertThat(map(rows.get(2).get("cells")).get("SLEEP_DURATION_H")).isEqualTo("7 ó 0 p");
        assertThat(list(block.getPayload().get("columns"))).hasSize(3);
    }

    @Test
    void testDailySummary_shouldListWhatIsMissing() {
        UUID owner = newOwner();
        sleep.createSleepLog(owner, today(), java.math.BigDecimal.valueOf(7.5), 8);

        AtlasBlock block = only(compose(owner, req("daily_summary")));

        assertThat(block.getType()).isEqualTo("daily_summary");
        List<Map<String, Object>> items = list(block.getPayload().get("items"));
        assertThat(items.stream().filter(i -> "sleep_duration_h".equals(i.get("key"))).findFirst().orElseThrow().get("state"))
            .isNotEqualTo("missing");
        @SuppressWarnings("unchecked")
        List<String> missing = (List<String>) block.getPayload().get("missing");
        assertThat(missing).contains("energia-szint").doesNotContain("alváshossz");
        assertThat(block.getUncertainty().getLevel()).isEqualTo("insufficient");
    }

    @Test
    void testDailySummary_shouldRefuseAFutureDay() {
        AtlasViewService.Composed c = compose(newOwner(), req("daily_summary", "date", today().plusDays(2).toString()));

        assertThat(c.response().getBlocks()).isEmpty();
        assertThat(c.refusals()).hasSize(1);
    }

    @Test
    void testRoutineProgress_shouldCountDoneDaysAndTheStreak() {
        UUID owner = newOwner();
        String key = habits.pendingDay(owner, today()).getFirst().getHabitKey();
        for (int ago = 1; ago <= 4; ago++) {
            habits.row(owner, today().minusDays(ago), key, ago == 3 ? "missed" : "done");
        }

        AtlasBlock block = only(compose(owner, req("routine_progress", "habit", key, "days", 7)));

        assertThat(block.getType()).isEqualTo("routine_progress");
        assertThat(block.getPayload().get("doneDays")).isEqualTo(3);
        assertThat(block.getPayload().get("plannedDays")).isEqualTo(4);
        assertThat(block.getPayload().get("streak")).isEqualTo(2);
    }

    @Test
    void testRoutineProgress_shouldRefuseAnUnknownHabit() {
        AtlasViewService.Composed c = compose(newOwner(), req("routine_progress", "habit", "nincs-ilyen"));

        assertThat(c.refusals()).hasSize(1);
    }

    @Test
    void testWorkoutSummary_shouldRefuse_whenNothingWasFinished() {
        AtlasViewService.Composed c = compose(newOwner(), req("workout_summary", "last", true));

        assertThat(c.response().getBlocks()).isEmpty();
        assertThat(c.refusals()).singleElement().asString().contains("Nincs befejezett edzés");
    }

    @Test
    void testTimeline_shouldListWhatHappened_inOrder() {
        UUID owner = newOwner();
        seedSleep(owner, 2, 0, 7.0, 7);

        AtlasBlock block = only(compose(owner, req("timeline", "days", 3, "kinds", List.of("sleep"))));

        List<Map<String, Object>> items = list(block.getPayload().get("items"));
        assertThat(items).hasSize(3);
        assertThat(items.stream().map(i -> (String) i.get("date")).toList()).isSorted();
    }

    @Test
    void testSources_shouldListTheEvidenceOfTheOtherBlocks_inRequestOrderRegardlessOfWhereItIsAsked() {
        UUID owner = newOwner();
        seedSleep(owner, 6, 0, 7.0, 7);

        AtlasViewService.Composed c = compose(owner, req("sources"), req("metric", "metric", "SLEEP_DURATION_H"),
            req("time_series", "metric", "SLEEP_QUALITY"));

        assertThat(c.response().getBlocks()).extracting(AtlasBlock::getType).containsExactly("source_list", "metric", "time_series");
        List<Map<String, Object>> sources = list(c.response().getBlocks().getFirst().getPayload().get("sources"));
        assertThat(sources).hasSize(2);
        assertThat(c.response().getEvidence()).hasSize(2);
    }

    @Test
    void testCompose_shouldRefuseUnknownKinds_andKeepTheRest() {
        UUID owner = newOwner();

        AtlasViewService.Composed c = compose(owner, req("hologram"), req("metric", "metric", "STEPS"));

        assertThat(c.response().getBlocks()).hasSize(1);
        assertThat(c.refusals()).singleElement().asString().contains("Ismeretlen blokktípus: hologram");
    }

    @Test
    void testCompose_shouldWriteTheOwnersLanguage() {
        UUID owner = newOwner();

        AtlasViewService.Composed c = compose(owner, req("metric", "metric", "SLEEP_DURATION_H"));

        assertThat(only(c).getPayload().get("label")).isEqualTo("alváshossz");
    }

    @SuppressWarnings("unchecked")
    private static List<Map<String, Object>> list(Object o) {
        return (List<Map<String, Object>>) o;
    }

    private static List<Map<String, Object>> points(Map<String, Object> payload) {
        return list(map(list(payload.get("series")).getFirst()).get("points"));
    }
}
