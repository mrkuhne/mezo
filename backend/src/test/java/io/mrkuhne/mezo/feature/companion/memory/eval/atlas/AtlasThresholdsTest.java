package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity;
import io.mrkuhne.mezo.feature.companion.memory.eval.atlas.AtlasThresholdCorpus.Topic;
import io.mrkuhne.mezo.feature.companion.service.FactNeighbourLookup;
import io.mrkuhne.mezo.feature.companion.service.FactRelation;
import io.mrkuhne.mezo.feature.companion.service.MemoryAction;
import io.mrkuhne.mezo.feature.companion.service.MemoryDecisionEngine;
import io.mrkuhne.mezo.feature.companion.service.MemoryDecisionEngine.Neighbour;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;

/**
 * Atlas 4.5 (mezo-r36n9.485.22): the similarity thresholds against the production embedder's recorded vectors of
 * {@link AtlasThresholdCorpus}. How they were chosen, on the {@code tune} topics only:
 * <ul>
 *   <li>forget veto {@value #VETO}: the lowest step that, with the conflict guard, drops no change, correction, end or
 *   different fact (0.85), plus one step of margin;</li>
 *   <li>near a forgotten fact {@value #NEAR}: nine rewordings in ten are at or above it; a false hit only costs a
 *   question;</li>
 *   <li>decision band {@value #AMBIGUOUS}: the lowest step at which an owner with 90 facts has at most one unrelated
 *   pair per sentence in the relation call (1.1 % of the unrelated pairs) — the call itself is made once per turn
 *   whatever the band. From 0.60 up most ended facts („már nem teázik”) look unrelated to what they end.</li>
 * </ul>
 * The {@code holdout} topics are only checked. Free and offline; the tables go to {@code target/atlas-eval/thresholds/}.
 */
class AtlasThresholdsTest {

    static final double VETO = 0.86;
    static final double NEAR = 0.55;
    static final double AMBIGUOUS = 0.55;
    private static final double SAME = 0.93;

    private static final Map<String, MemoryAction> EXPECTED = Map.of("SAME", MemoryAction.REINFORCE,
            "REFINEMENT", MemoryAction.REFINE, "TEMPORAL_CHANGE", MemoryAction.SUPERSEDE,
            "CORRECTION", MemoryAction.CORRECT, "ENDS", MemoryAction.ARCHIVE, "COEXISTS", MemoryAction.CREATE);

    private final AtlasVectorFixture fixture = AtlasVectorFixture.load();
    private final List<Topic> topics = AtlasThresholdCorpus.load();

    private record Pair(String relation, String known, String said) {
    }

    // --- the forget veto

    @Test
    void testForgetVeto_shouldNeverDropAnUnrelatedStatement_andLoseNoNewStatementWithTheGuard() throws IOException {
        StringBuilder md = new StringBuilder("| split | threshold | guard | rewordings dropped | refinements dropped |"
                + " changed / corrected / ended / other dropped | unrelated dropped |\n|---|---|---|---|---|---|---|\n");
        for (String split : List.of("tune", "holdout")) {
            for (double threshold : new double[] {0.80, 0.82, 0.84, 0.85, VETO, 0.88}) {
                for (boolean guard : new boolean[] {false, true}) {
                    md.append(row(split, threshold, guard)).append('\n');
                }
            }
        }
        write("forget-veto.md", md.toString());

        for (String split : List.of("tune", "holdout")) {
            assertThat(unrelated(split).stream().filter(p -> dropped(p, VETO, true)).toList())
                    .as("unrelated statements dropped, " + split).isEmpty();
            assertThat(newStatements(split).stream().filter(p -> dropped(p, VETO, true)).toList())
                    .as("new statements dropped, " + split).isEmpty();
            assertThat(count(pairs(split, "SAME"), VETO, true)).as("rewordings caught, " + split)
                    .isGreaterThan(count(pairs(split, "SAME"), 0.88, false));
            // a refinement holds the forgotten sentence itself, so dropping one is right; it must stay an exception
            assertThat(count(pairs(split, "REFINEMENT"), VETO, true)).as("refinements dropped, " + split)
                    .isLessThanOrEqualTo(2);
        }
        assertThat(newStatements("tune").stream().filter(p -> dropped(p, VETO, false)).toList())
                .as("without the guard a lower threshold drops corrections").isNotEmpty();
    }

    @Test
    void testNearAForgottenFact_shouldCoverNineRewordingsInTen() {
        for (String split : List.of("tune", "holdout")) {
            List<Pair> same = pairs(split, "SAME");
            long near = same.stream().filter(p -> vetoCosine(p) >= NEAR).count();
            long before = same.stream().filter(p -> vetoCosine(p) >= 0.65).count();
            assertThat(near / (double) same.size()).as(split).isGreaterThanOrEqualTo(0.90);
            assertThat(before / (double) same.size()).as(split + " at 0.65").isLessThan(0.75);
        }
    }

    private String row(String split, double threshold, boolean guard) {
        List<Pair> same = pairs(split, "SAME");
        List<Pair> refined = pairs(split, "REFINEMENT");
        List<Pair> fresh = newStatements(split);
        List<Pair> other = unrelated(split);
        return String.format(Locale.ROOT, "| %s | %.2f | %s | %d / %d | %d / %d | %d / %d | %d / %d |", split, threshold,
                guard ? "on" : "off", count(same, threshold, guard), same.size(), count(refined, threshold, guard),
                refined.size(), count(fresh, threshold, guard), fresh.size(), count(other, threshold, guard), other.size());
    }

    private long count(List<Pair> pairs, double threshold, boolean guard) {
        return pairs.stream().filter(p -> dropped(p, threshold, guard)).count();
    }

    /** The rule of {@code ForgetVetoVectors.checkSaid} ({@code AtlasVetoTuningIT} holds the real one to it). */
    private boolean dropped(Pair p, double threshold, boolean guard) {
        return vetoCosine(p) >= threshold && !(guard && FactNeighbourLookup.saidDiffers(p.known(), p.said()));
    }

    private double vetoCosine(Pair p) {
        return AtlasVectorFixture.cosine(vector(MemoryForgetVetoEntity.factTextVetoKey(p.known())),
                vector(MemoryForgetVetoEntity.factTextVetoKey(p.said())));
    }

    private List<Pair> pairs(String split, String relation) {
        List<Pair> out = new ArrayList<>();
        topics.stream().filter(t -> t.split().equals(split)).forEach(t -> {
            if ("SAME".equals(relation)) {
                t.same().forEach(s -> out.add(new Pair(relation, t.base(), s)));
                out.add(new Pair(relation, t.same().getFirst(), t.same().getLast()));
            } else {
                out.add(new Pair(relation, t.base(), t.variants().get(relation)));
            }
        });
        return out;
    }

    private List<Pair> newStatements(String split) {
        List<Pair> out = new ArrayList<>();
        List.of("TEMPORAL_CHANGE", "CORRECTION", "ENDS", "COEXISTS").forEach(r -> out.addAll(pairs(split, r)));
        return out;
    }

    /** Every pair of sentences of two different topics in the same language. */
    private List<Pair> unrelated(String split) {
        List<Topic> own = topics.stream().filter(t -> t.split().equals(split)).toList();
        List<Pair> out = new ArrayList<>();
        for (int i = 0; i < own.size(); i++) {
            for (int j = i + 1; j < own.size(); j++) {
                if (own.get(i).lang().equals(own.get(j).lang())) {
                    for (String a : own.get(i).all()) {
                        own.get(j).all().forEach(b -> out.add(new Pair("UNRELATED", a, b)));
                    }
                }
            }
        }
        return out;
    }

    // --- the decision engine

    /** How the relation call answers about the fact a sentence belongs to; every other pair is COEXISTS. */
    private enum Judge { RIGHT, NO_LABEL, FAILED, WRONG }

    private record Outcome(Pair pair, FactRelation given, MemoryAction action, int asked) {
    }

    @Test
    void testDecisionBand_shouldReachTheRelationCallForMostRelatedSentences() throws IOException {
        StringBuilder md = new StringBuilder("| split | band from | right action (all) | "
                + String.join(" | ", EXPECTED.keySet().stream().sorted().toList()) + " | pairs asked per sentence |\n"
                + "|---|---|---|---|---|---|---|---|---|---|\n");
        for (String split : List.of("tune", "holdout")) {
            for (double band : new double[] {0.50, AMBIGUOUS, 0.60, 0.65, 0.70, 0.80}) {
                List<Outcome> all = decide(split, band, Judge.RIGHT);
                md.append(String.format(Locale.ROOT, "| %s | %.2f | %.2f |", split, band, accuracy(all)));
                EXPECTED.keySet().stream().sorted().forEach(r -> md.append(String.format(Locale.ROOT, " %.2f |",
                        accuracy(all.stream().filter(o -> o.pair().relation().equals(r)).toList()))));
                md.append(String.format(Locale.ROOT, " %.2f |%n",
                        all.stream().mapToInt(Outcome::asked).average().orElse(0)));
            }
        }
        write("decision-band.md", md.toString());
        for (String split : List.of("tune", "holdout")) {
            assertThat(accuracy(decide(split, AMBIGUOUS, Judge.RIGHT))).as("right action, " + split)
                    .isGreaterThanOrEqualTo(accuracy(decide(split, 0.80, Judge.RIGHT)) + 0.10);
            long reached = unrelated(split).stream().filter(p -> AtlasVectorFixture.cosine(vector(p.known()),
                    vector(p.said())) >= AMBIGUOUS).count();
            assertThat(reached / (double) unrelated(split).size()).as("unrelated pairs in the band, " + split)
                    .isLessThan(0.011);
        }
    }

    /** A missing, failed or wrong label may cost a question; what it must not do is swallow a new statement. */
    @Test
    void testBadLabels_shouldAskRatherThanSwallowANewStatement() throws IOException {
        StringBuilder md = new StringBuilder("| split | label | band | known fact strengthened, new statement lost |"
                + " asked | became a new fact |\n|---|---|---|---|---|---|\n");
        Map<String, Double> swallowed = new LinkedHashMap<>();
        for (String split : List.of("tune", "holdout")) {
            for (Judge judge : List.of(Judge.NO_LABEL, Judge.FAILED, Judge.WRONG)) {
                for (double band : new double[] {0.80, AMBIGUOUS}) {
                    List<Outcome> fresh = decide(split, band, judge).stream()
                            .filter(o -> !"SAME".equals(o.pair().relation())).toList();
                    double lost = share(fresh, MemoryAction.REINFORCE, MemoryAction.MERGE, MemoryAction.IGNORE);
                    swallowed.put(split + judge + band, lost);
                    md.append(String.format(Locale.ROOT, "| %s | %s | %.2f | %.2f | %.2f | %.2f |%n", split, judge, band,
                            lost, share(fresh, MemoryAction.REQUEST_CONFIRMATION), share(fresh, MemoryAction.CREATE)));
                }
            }
        }
        write("bad-labels.md", md.toString());
        swallowed.forEach((key, lost) -> {
            if (!key.contains(Judge.WRONG.name())) {
                assertThat(lost).as("new statements lost, " + key).isZero();
            }
        });
        // a wrong SAME without a differing number or negation is the one way to lose one: 1 wrong label in 6
        for (String split : List.of("tune", "holdout")) {
            assertThat(decide(split, AMBIGUOUS, Judge.WRONG).stream()
                    .filter(o -> !"SAME".equals(o.pair().relation()) && o.action() == MemoryAction.REINFORCE))
                    .as("lost only to a wrong SAME, " + split)
                    .allMatch(o -> o.given() == FactRelation.SAME
                            && !FactNeighbourLookup.conflictCue(o.pair().known(), o.pair().said()));
        }
    }

    /** Every sentence said by an owner who already has the base fact of every topic of its split and language. */
    private List<Outcome> decide(String split, double band, Judge judge) {
        FactNeighbourLookup lookup = new FactNeighbourLookup(new EmbeddingPort() {
            @Override
            public List<float[]> embedDocuments(List<String> texts) {
                return texts.stream().map(AtlasThresholdsTest.this::vector).toList();
            }

            @Override
            public float[] embedQuery(String text) {
                return vector(text);
            }
        }, new LlmCallContextHolder());
        List<Outcome> out = new ArrayList<>();
        for (Topic topic : topics) {
            if (!topic.split().equals(split)) {
                continue;
            }
            Map<String, UUID> ids = new LinkedHashMap<>();
            topics.stream().filter(t -> t.lang().equals(topic.lang()) && t.split().equals(split))
                    .forEach(t -> ids.put(t.base(), UUID.randomUUID()));
            List<FactNeighbourLookup.PoolEntry> pool = ids.entrySet().stream().map(e ->
                    new FactNeighbourLookup.PoolEntry(Neighbour.Kind.LIVE, e.getValue(), "life", e.getKey())).toList();
            List<Pair> said = new ArrayList<>();
            topic.same().forEach(s -> said.add(new Pair("SAME", topic.base(), s)));
            topic.variants().forEach((relation, text) -> said.add(new Pair(relation, topic.base(), text)));
            List<List<Neighbour>> found = lookup.lookup(UUID.randomUUID(), said.stream().map(Pair::said).toList(), pool)
                    .neighbours();
            for (int i = 0; i < said.size(); i++) {
                Pair pair = said.get(i);
                FactRelation right = FactRelation.valueOf(pair.relation());
                List<Neighbour> asked = found.get(i).stream()
                        .filter(n -> MemoryDecisionEngine.ambiguous(n, SAME, band)).toList();
                for (FactRelation given : answers(judge, right)) {
                    Map<UUID, FactRelation> labels = new HashMap<>();
                    asked.forEach(n -> labels.put(n.id(),
                            n.id().equals(ids.get(topic.base())) ? given : FactRelation.COEXISTS));
                    if (judge == Judge.FAILED) {
                        labels.clear();
                    }
                    MemoryAction action = MemoryDecisionEngine.decide(new MemoryDecisionEngine.Input("life", null, null,
                            null, null, found.get(i), labels, judge == Judge.FAILED), SAME, band).action();
                    out.add(new Outcome(pair, given, action, asked.size()));
                }
            }
        }
        return out;
    }

    private static List<FactRelation> answers(Judge judge, FactRelation right) {
        return switch (judge) {
            case RIGHT, FAILED -> List.of(right);
            case NO_LABEL -> List.of(FactRelation.AMBIGUOUS); // FactRelationJudge.Result: a pair left out is AMBIGUOUS
            case WRONG -> java.util.Arrays.stream(FactRelation.values()).filter(r -> r != right).toList();
        };
    }

    private static double accuracy(List<Outcome> outcomes) {
        return outcomes.stream().filter(o -> o.action() == EXPECTED.get(o.pair().relation())).count()
                / (double) outcomes.size();
    }

    private static double share(List<Outcome> outcomes, MemoryAction... actions) {
        return outcomes.stream().filter(o -> List.of(actions).contains(o.action())).count() / (double) outcomes.size();
    }

    private float[] vector(String text) {
        float[] v = fixture.get(text);
        assertThat(v).as("recorded vector of: " + text + " — run AtlasVectorRecorderIT").isNotNull();
        return v;
    }

    private static void write(String name, String text) throws IOException {
        Path dir = Path.of("target", "atlas-eval", "thresholds");
        Files.createDirectories(dir);
        Files.writeString(dir.resolve(name), text);
    }
}
