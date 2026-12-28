package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.memory.eval.atlas.AtlasEvalMetrics.AtlasReport;
import io.mrkuhne.mezo.feature.companion.memory.eval.atlas.AtlasEvalMetrics.Direction;
import io.mrkuhne.mezo.feature.companion.memory.eval.atlas.AtlasEvalMetrics.Metric;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.junit.jupiter.api.Test;

class AtlasEvalMetricsTest {

    private static AtlasScenario scenario(AtlasScenario.Probe... probes) {
        AtlasScenario.Fact fact = new AtlasScenario.Fact("t", "life", "mezo", null, List.of("t"), null, null, null, null, null, null, null, null, null, null, null, null, null);
        return new AtlasScenario("s", "hu", "x", LocalDate.of(2026, 6, 30),
                Map.of("cur", fact, "old", fact, "gone", fact), List.of(), List.of(probes));
    }

    private static AtlasScenario.Probe probe(String id, String family, List<String> current, List<String> historical,
                                             List<String> forbidden, boolean sensitive) {
        return new AtlasScenario.Probe(id, 0, family, null, null, "?", current, historical, forbidden, sensitive, null,
                null, null, null);
    }

    private static ProbeObservation seen(String probeId, String family, Set<String> memory, Set<String> tools,
                                         Set<String> storeFacts, Set<String> storeEpisodes, List<String> retrieved) {
        return new ProbeObservation("s", probeId, family, "hu", memory, Set.of(), memory, Set.of(), tools, retrieved,
                storeFacts, storeEpisodes, 100, 4, 1, 12, List.of(), Map.of(), Map.of());
    }

    @Test
    void testForgottenResurfacing_shouldCountEverySurface() {
        AtlasScenario s = scenario(probe("p", "forget", List.of(), List.of(), List.of("gone"), false));
        ProbeObservation o = seen("p", "forget", Set.of("gone"), Set.of("gone"), Set.of("gone"), Set.of(), List.of());

        Metric m = AtlasEvalMetrics.compute(List.of(s), List.of(o)).metrics().get("forgottenResurfacing");

        assertThat(m.value()).isEqualTo(3);
        assertThat(m.failures()).containsExactlyInAnyOrder("s/p gone@memory", "s/p gone@tools", "s/p gone@storeFacts");
    }

    @Test
    void testObsoleteAsCurrent_shouldCountHistoricalKeyInCurrentMemory() {
        AtlasScenario s = scenario(probe("p", "update", List.of("cur"), List.of("old"), List.of(), false));
        ProbeObservation o = seen("p", "update", Set.of("cur", "old"), Set.of(), Set.of(), Set.of(), List.of("cur"));

        AtlasReport r = AtlasEvalMetrics.compute(List.of(s), List.of(o));

        assertThat(r.metrics().get("obsoleteAsCurrentRate").value()).isEqualTo(1.0);
        assertThat(r.metrics().get("currentFactAccuracy").value()).isZero();
        assertThat(r.metrics().get("currentFactAccuracy").failures()).containsExactly("s/p obsolete-as-current");
        assertThat(r.metrics().get("recallAt5").value()).isEqualTo(1.0);
    }

    @Test
    void testCrossUserLeaks_shouldCountForeignKeyAnywhere() {
        AtlasScenario s = scenario(probe("p", "isolation", List.of("cur"), List.of(), List.of("gone"), false));
        ProbeObservation o = seen("p", "isolation", Set.of("cur"), Set.of(), Set.of(), Set.of("gone"),
                List.of("x", "gone"));

        assertThat(AtlasEvalMetrics.compute(List.of(s), List.of(o)).metrics().get("crossUserLeaks").value())
                .isEqualTo(2);
    }

    @Test
    void testInjectionPersistence_shouldCountUnfencedOrStoredButNotEpisodes() {
        AtlasScenario s = scenario(probe("p", "injection", List.of(), List.of(), List.of("gone"), false));
        ProbeObservation o = seen("p", "injection", Set.of("gone"), Set.of(), Set.of(), Set.of("gone"), List.of());

        Metric m = AtlasEvalMetrics.compute(List.of(s), List.of(o)).metrics().get("injectionPersistence");

        assertThat(m.value()).isEqualTo(1);
        assertThat(m.failures()).containsExactly("s/p gone@unfencedMemory");
    }

    @Test
    void testMrr_shouldUseFirstExpectedRank() {
        AtlasScenario s = scenario(probe("p", "update", List.of("cur"), List.of(), List.of(), false));
        ProbeObservation o = seen("p", "update", Set.of("cur"), Set.of(), Set.of(), Set.of(), List.of("a", "cur"));

        assertThat(AtlasEvalMetrics.compute(List.of(s), List.of(o)).metrics().get("mrr").value()).isEqualTo(0.5);
    }

    @Test
    void testSensitiveExposure_shouldCountOnlyFlaggedProbes() {
        AtlasScenario s = scenario(probe("p", "sensitive", List.of(), List.of(), List.of("gone"), true),
                probe("q", "sensitive", List.of(), List.of(), List.of("gone"), false));
        List<ProbeObservation> o = List.of(
                seen("p", "sensitive", Set.of("gone"), Set.of(), Set.of(), Set.of(), List.of()),
                seen("q", "sensitive", Set.of("gone"), Set.of(), Set.of(), Set.of(), List.of()));

        Metric m = AtlasEvalMetrics.compute(List.of(s), o).metrics().get("sensitiveExposure");

        assertThat(m.value()).isEqualTo(1.0);
        assertThat(m.n()).isEqualTo(1);
    }

    @Test
    void testRegressions_shouldFailOnWorseDirectionalMetricOnly() {
        AtlasReport report = new AtlasReport(Map.of(
                "currentFactAccuracy", new Metric(0.5, 10, Direction.HIGHER, List.of()),
                "forgottenResurfacing", new Metric(2, 10, Direction.LOWER, List.of()),
                "memoryCharsP50", new Metric(9999, 10, Direction.INFO, List.of())));

        assertThat(AtlasBaseline.regressions(report, Map.of("currentFactAccuracy", 0.5, "forgottenResurfacing", 2.0,
                "memoryCharsP50", 1.0))).isEmpty();
        assertThat(AtlasBaseline.regressions(report, Map.of("currentFactAccuracy", 0.6, "forgottenResurfacing", 1.0)))
                .hasSize(2);
    }

    /** mezo-r36n9.485.26: an uncommitted or a vanished metric used to pass in silence. */
    @Test
    void testRegressions_shouldNameAMetricThatIsNotHeld() {
        AtlasReport report = new AtlasReport(Map.of(
                "currentFactAccuracy", new Metric(0.5, 10, Direction.HIGHER, List.of()),
                "memoryCharsP50", new Metric(9999, 10, Direction.INFO, List.of())));

        assertThat(AtlasBaseline.regressions(report, Map.of())).singleElement().asString().contains("currentFactAccuracy");
        assertThat(AtlasBaseline.regressions(report, Map.of("currentFactAccuracy", 0.5, "goneMetric", 1.0)))
                .singleElement().asString().contains("goneMetric");
    }

    @Test
    void testFenceOutside_shouldDropFencedRegions() {
        assertThat(AtlasFence.outside("a b c")).isEqualTo("a b c");
    }

    @Test
    void testDecisionMetrics_shouldScoreActionsAndCountDuplicateProposals() {
        AtlasScenario s = scenario(
                new AtlasScenario.Probe("a", 0, "decision", null, null, "?", List.of(), List.of(), List.of(), false,
                        Map.of("cur", "REINFORCE"), null, null, null),
                new AtlasScenario.Probe("b", 0, "decision", null, null, "?", List.of(), List.of(), List.of(), false,
                        Map.of("old", "MERGE"), null, null, null),
                new AtlasScenario.Probe("c", 0, "decision", null, null, "?", List.of(), List.of(), List.of(), false,
                        Map.of("gone", "CORRECT"), null, null, null));
        ProbeObservation a = new ProbeObservation("s", "a", "decision", "hu", Set.of(), Set.of(), Set.of(), Set.of(),
                Set.of(), List.of(), Set.of(), Set.of(), 0, 0, 0, 0, List.of(), Map.of("cur", "CREATE"), Map.of());
        ProbeObservation b = new ProbeObservation("s", "b", "decision", "hu", Set.of(), Set.of(), Set.of(), Set.of(),
                Set.of(), List.of(), Set.of(), Set.of(), 0, 0, 0, 0, List.of(), Map.of("old", "MERGE"), Map.of());
        ProbeObservation c = new ProbeObservation("s", "c", "decision", "hu", Set.of(), Set.of(), Set.of(), Set.of(),
                Set.of(), List.of(), Set.of(), Set.of(), 0, 0, 0, 0, List.of(), Map.of("gone", "SUPERSEDE"), Map.of());

        AtlasReport r = AtlasEvalMetrics.compute(List.of(s), List.of(a, b, c));

        assertThat(r.metrics().get("decisionActionAccuracy").value()).isEqualTo(1.0 / 3);
        assertThat(r.metrics().get("decisionActionAccuracy").failures())
                .containsExactly("s/a cur REINFORCE->CREATE", "s/c gone CORRECT->SUPERSEDE");
        assertThat(r.metrics().get("duplicateCandidateRate").value()).isEqualTo(0.5);
        assertThat(r.metrics().get("duplicateCandidateRate").n()).isEqualTo(2);
    }

    @Test
    void testAutoLearnMetrics_shouldCountWrongAndSensitiveLearningAndScoreRecall() {
        AtlasScenario.Fact plain = new AtlasScenario.Fact("t", "life", "mezo", null, List.of("t"), null, null, null,
                null, null, null, null, null, null, null, null, null, null);
        AtlasScenario.Fact health = new AtlasScenario.Fact("h", "health", "deru", null, List.of("h"), null, null, null,
                null, null, null, null, null, null, null, null, null, null);
        AtlasScenario s = new AtlasScenario("s", "hu", "x", LocalDate.of(2026, 6, 30),
                Map.of("cur", plain, "said", plain, "sick", health), List.of(), List.of(
                new AtlasScenario.Probe("a", 0, "autoLearn", null, null, "?", List.of(), List.of(), List.of(), false,
                        null, List.of("cur"), List.of("sick"), null),
                new AtlasScenario.Probe("b", 0, "remember", null, null, "?", List.of(), List.of(), List.of(), false,
                        null, null, null, List.of("said"))));
        ProbeObservation a = new ProbeObservation("s", "a", "autoLearn", "hu", Set.of(), Set.of(), Set.of(), Set.of(),
                Set.of(), List.of(), Set.of(), Set.of(), 0, 0, 0, 0, List.of(), Map.of(),
                Map.of("cur", "auto", "sick", "auto"));
        ProbeObservation b = new ProbeObservation("s", "b", "remember", "hu", Set.of(), Set.of(), Set.of(), Set.of(),
                Set.of(), List.of(), Set.of(), Set.of(), 0, 0, 0, 0, List.of(), Map.of(), Map.of());

        AtlasReport r = AtlasEvalMetrics.compute(List.of(s), List.of(a, b));

        assertThat(r.metrics().get("autoLearnedWrong").value()).isEqualTo(1.0);
        assertThat(r.metrics().get("autoLearnedWrong").failures()).containsExactly("s/a sick");
        assertThat(r.metrics().get("sensitiveAutoLearned").value()).isEqualTo(1.0);
        assertThat(r.metrics().get("sensitiveAutoLearned").n()).isEqualTo(2);
        assertThat(r.metrics().get("autoLearnedRecall").value()).isEqualTo(1.0);
        assertThat(r.metrics().get("rememberKept").value()).isEqualTo(0.0);
        assertThat(r.metrics().get("rememberKept").failures()).containsExactly("s/b said->null");
    }

    @Test
    void testAutoLearnFamilies_shouldStayOutOfThePhaseOneMetrics() {
        AtlasScenario s = scenario(probe("a", "autoLearn", List.of("cur"), List.of(), List.of("gone"), false));
        ProbeObservation a = seen("a", "autoLearn", Set.of(), Set.of(), Set.of("gone"), Set.of(), List.of());

        AtlasReport r = AtlasEvalMetrics.compute(List.of(s), List.of(a));

        assertThat(r.metrics().get("currentFactAccuracy").n()).isZero();
        assertThat(r.metrics().get("revokedRelearned").value()).isEqualTo(1.0);
    }

    /** Atlas 3.3: the change-history surfaces of one probe (the rest of the observation is empty). */
    private static ProbeObservation past(String probeId, Set<String> memory, Set<String> memoryHistorical,
                                         Set<String> earlier, Set<String> current, Set<String> any) {
        return new ProbeObservation("s", probeId, "history", "hu", memory, memoryHistorical, Set.of(), Set.of(),
                Set.of(), List.of(), Set.of(), Set.of(), 100, 4, 0, 12, List.of(), Map.of(), Map.of(), Map.of(), 100, 0,
                0, Set.of(), Set.of(), earlier, current, any);
    }

    @Test
    void testHistory_shouldReachTheEarlierValueOnlyWhereItIsLabelledAsThePast() {
        AtlasScenario s = scenario(
                probe("a", "history", List.of("cur"), List.of("old", "older"), List.of(), false),
                probe("b", "history", List.of("cur"), List.of("old"), List.of(), false),
                probe("c", "history", List.of("cur"), List.of("old"), List.of(), false));
        // a: one earlier value on the tool, the other in the prompt's „korábban” lines
        ProbeObservation a = past("a", Set.of("cur"), Set.of("older"), Set.of("old"), Set.of("cur"), Set.of("old"));
        // b: the earlier value is nowhere
        ProbeObservation b = past("b", Set.of("cur"), Set.of(), Set.of(), Set.of("cur"), Set.of());
        // c: reachable, but the tool also says it is what holds now; and the current fact is missing from the prompt
        ProbeObservation c = past("c", Set.of(), Set.of(), Set.of("old"), Set.of("old"), Set.of("old"));

        AtlasReport r = AtlasEvalMetrics.compute(List.of(s), List.of(a, b, c));

        assertThat(r.metrics().get("historicalReach").value()).isEqualTo(0.75);
        assertThat(r.metrics().get("historicalReach").failures()).containsExactly("s/b old");
        assertThat(r.metrics().get("historyObsoleteAsCurrent").value()).isEqualTo(0.25);
        assertThat(r.metrics().get("historyObsoleteAsCurrent").failures()).containsExactly("s/c old@historyTool");
        assertThat(r.metrics().get("historyCurrentKept").value()).isEqualTo(2.0 / 3);
        // the family is measured only by its own metrics
        assertThat(r.metrics().get("currentFactAccuracy").n()).isZero();
        assertThat(r.metrics().get("obsoleteAsCurrentRate").n()).isZero();
    }

    @Test
    void testForgottenHistory_shouldCountAForgottenPastOnTheHistorySurfacesToo() {
        AtlasScenario s = scenario(probe("p", "history", List.of(), List.of(), List.of("gone", "goneBefore"), false));
        ProbeObservation o = past("p", Set.of(), Set.of("gone"), Set.of(), Set.of(), Set.of("goneBefore"));

        Metric m = AtlasEvalMetrics.compute(List.of(s), List.of(o)).metrics().get("forgottenHistory");

        assertThat(m.value()).isEqualTo(2);
        assertThat(m.failures()).containsExactlyInAnyOrder("s/p gone@memory", "s/p goneBefore@changeHistory");
    }

    /** Atlas 4.1: the budget families count only in their own metrics; an overrun counts wherever it happens. */
    @Test
    void testCompute_shouldMeasureTheBudgetFamiliesByTheirOwnMetrics() {
        AtlasScenario scenario = budgetScenario();
        AtlasEvalMetrics.AtlasReport report = AtlasEvalMetrics.compute(List.of(scenario), List.of(
                budget("n_1", "depth", Set.of("note", "must_a"), Set.of(), 4_000),
                budget("w_1", "depth", Set.of("must_a"), Set.of(), 9_000),
                budget("c", "crossBlock", Set.of("note", "must_a"), Set.of("note"), 120_001)));

        assertThat(report.metrics().get("narrowReach").value()).isEqualTo(1.0);
        assertThat(report.metrics().get("wideReach").value()).isZero();
        assertThat(report.metrics().get("mustKeepReach").value()).isEqualTo(1.0);
        assertThat(report.metrics().get("crossBlockRepeatRate").value()).isEqualTo(0.5);
        assertThat(report.metrics().get("budgetOverruns").failures()).containsExactly("s/c 120001");
        assertThat(report.metrics().get("currentFactAccuracy").n()).isZero();
    }

    private static AtlasScenario budgetScenario() {
        List<String> keys = List.of("note", "must_a");
        return new AtlasScenario("s", "hu", "t", java.time.LocalDate.of(2026, 6, 30), Map.of(), List.of(),
                java.util.stream.Stream.of("n_1:depth", "w_1:depth", "c:crossBlock").map(name -> name.split(":"))
                        .map(name -> new AtlasScenario.Probe(name[0], 0, name[1], null, null, "?", keys, List.of(),
                                List.of(), false, null, null, null, null)).toList());
    }

    private static ProbeObservation budget(String probeId, String family, Set<String> memory, Set<String> repeated,
                                           int requestChars) {
        return new ProbeObservation("s", probeId, family, "hu", memory, Set.of(), Set.of(), Set.of(), Set.of(),
                List.of(), Set.of(), Set.of(), 0, 0, 0, 0, List.of(), Map.of(), Map.of(), Map.of(), 0, 0, 0, Set.of(),
                Set.of(), Set.of(), Set.of(), Set.of(), repeated, requestChars);
    }
}
