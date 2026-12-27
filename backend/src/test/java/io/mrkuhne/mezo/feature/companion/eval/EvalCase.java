package io.mrkuhne.mezo.feature.companion.eval;

import java.io.IOException;
import java.io.InputStream;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * One case of the full measurement (mezo-r36n9.534): a function, an invented persona, the day it is "today", the
 * function's own input, and, where there is one right answer, what is expected.
 *
 * <p>Every function's cases are split in two by a fixed seed: the {@code tuning} half is what the instructions are
 * improved on, the {@code held} half is looked at once, at the end, and decides whether the bar is met. A case file may
 * pin a half; otherwise the split alternates inside each persona so both halves see every persona.
 *
 * <p>Files: {@code src/test/resources/eval/full-measure/cases/<area>.json}, an array of
 * {@code {id, feature, persona?, asOf?, half?, input, expected?}}.
 */
public record EvalCase(String id, String feature, String persona, LocalDate asOf, String half,
                       Map<String, Object> input, JsonNode expected) {

    public static final String TUNING = "tuning";
    public static final String HELD = "held";

    /** Changing it reshuffles every half: never change it once the first measurement has run. */
    static final long SEED = 534L;

    private static final JsonMapper JSON = JsonMapper.builder().build();

    /** The area's cases with their halves assigned; an area without a case file has none. */
    public static List<EvalCase> load(String area) {
        String file = "/eval/full-measure/cases/" + area + ".json";
        try (InputStream in = EvalCase.class.getResourceAsStream(file)) {
            if (in == null) {
                return List.of();
            }
            List<EvalCase> cases = new ArrayList<>();
            for (JsonNode node : JSON.readTree(in)) {
                cases.add(new EvalCase(text(node, "id"), text(node, "feature"), text(node, "persona"),
                    node.hasNonNull("asOf") ? LocalDate.parse(node.get("asOf").asString()) : EvalClock.pinnedDay(),
                    text(node, "half"),
                    node.hasNonNull("input") ? JSON.convertValue(node.get("input"), new TypeReference<>() { })
                        : Map.of(),
                    node.hasNonNull("expected") ? node.get("expected") : null));
            }
            return split(cases, SEED);
        } catch (IOException e) {
            throw new IllegalStateException("Cannot read " + file, e);
        }
    }

    private static String text(JsonNode node, String field) {
        return node.hasNonNull(field) ? node.get(field).asString() : null;
    }

    /**
     * Assigns a half to every case that has none. Per function the cases are ordered by persona and, inside a persona,
     * by a seeded hash of the id, then the halves alternate along that order: every persona with two or more cases is
     * in both halves and the two halves differ by at most one case. The input order does not matter.
     */
    static List<EvalCase> split(List<EvalCase> cases, long seed) {
        var ids = cases.stream().collect(Collectors.groupingBy(EvalCase::id, Collectors.counting()));
        ids.values().removeIf(n -> n == 1);
        if (!ids.isEmpty()) {
            throw new IllegalStateException("Duplicate case ids: " + ids.keySet());
        }
        Map<String, List<EvalCase>> byFeature = new LinkedHashMap<>();
        cases.forEach(c -> byFeature.computeIfAbsent(c.feature(), f -> new ArrayList<>()).add(c));
        Map<String, String> halves = new LinkedHashMap<>();
        for (List<EvalCase> ofFeature : byFeature.values()) {
            List<EvalCase> ordered = ofFeature.stream().filter(c -> c.half() == null)
                .sorted(Comparator.comparing((EvalCase c) -> c.persona() == null ? "" : c.persona())
                    .thenComparing(c -> (seed + "|" + c.id()).hashCode()).thenComparing(EvalCase::id))
                .toList();
            long pinnedTuning = ofFeature.stream().filter(c -> TUNING.equals(c.half())).count();
            long pinnedHeld = ofFeature.stream().filter(c -> HELD.equals(c.half())).count();
            // pinned cases count: the alternation starts on the half that is behind
            boolean tuningNext = pinnedTuning <= pinnedHeld;
            for (EvalCase c : ordered) {
                halves.put(c.id(), tuningNext ? TUNING : HELD);
                tuningNext = !tuningNext;
            }
        }
        return cases.stream().map(c -> c.half() != null ? c : new EvalCase(c.id(), c.feature(), c.persona(), c.asOf(),
            halves.get(c.id()), c.input(), c.expected())).toList();
    }
}
