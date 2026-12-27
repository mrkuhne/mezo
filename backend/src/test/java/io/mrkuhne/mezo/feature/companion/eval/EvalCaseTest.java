package io.mrkuhne.mezo.feature.companion.eval;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.Random;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Test;

class EvalCaseTest {

    private static final List<String> PERSONAS = List.of("anna", "bence", "csilla", "david", "dora", "gabor");

    private static EvalCase aCase(String feature, String persona, int n, String half) {
        return new EvalCase(feature + "-" + persona + "-" + n, feature, persona, LocalDate.of(2026, 12, 2), half,
            Map.of(), null);
    }

    private static List<EvalCase> cases(String feature, int perPersona) {
        List<EvalCase> cases = new ArrayList<>();
        for (String persona : PERSONAS) {
            for (int n = 0; n < perPersona; n++) {
                cases.add(aCase(feature, persona, n, null));
            }
        }
        return cases;
    }

    private static Map<String, Long> sizes(List<EvalCase> cases) {
        return cases.stream().collect(Collectors.groupingBy(EvalCase::half, Collectors.counting()));
    }

    @Test
    void load_shouldSplitHalvesEvenlyAcrossPersonas() {
        for (int perPersona : List.of(2, 3, 5, 10)) {
            List<EvalCase> split = EvalCase.split(cases("proactive_feed/morning", perPersona), EvalCase.SEED);

            Map<String, Long> sizes = sizes(split);
            assertThat(Math.abs(sizes.get(EvalCase.TUNING) - sizes.get(EvalCase.HELD))).as(perPersona + " per persona")
                .isLessThanOrEqualTo(1);
            for (String persona : PERSONAS) {
                assertThat(split.stream().filter(c -> c.persona().equals(persona)).map(EvalCase::half).distinct())
                    .as(persona + " with " + perPersona + " cases").containsExactlyInAnyOrder(EvalCase.TUNING,
                        EvalCase.HELD);
            }
        }
    }

    @Test
    void split_shouldGiveTheSameHalves_whenTheInputOrderChanges() {
        List<EvalCase> cases = cases("companion_hypothesis/propose", 5);
        List<EvalCase> shuffled = new ArrayList<>(cases);
        Collections.shuffle(shuffled, new Random(7));

        Map<String, String> first = EvalCase.split(cases, EvalCase.SEED).stream()
            .collect(Collectors.toMap(EvalCase::id, EvalCase::half));
        Map<String, String> second = EvalCase.split(shuffled, EvalCase.SEED).stream()
            .collect(Collectors.toMap(EvalCase::id, EvalCase::half));

        assertThat(second).isEqualTo(first);
    }

    @Test
    void split_shouldSplitEveryFunctionOnItsOwn_andKeepAPinnedHalf() {
        List<EvalCase> cases = new ArrayList<>(cases("character/observe", 3));
        cases.addAll(cases("meal_draft/draft", 5));
        cases.add(new EvalCase("pinned-1", "meal_draft/draft", "anna", LocalDate.of(2026, 12, 2), EvalCase.HELD,
            Map.of(), null));

        List<EvalCase> split = EvalCase.split(cases, EvalCase.SEED);

        for (String feature : List.of("character/observe", "meal_draft/draft")) {
            Map<String, Long> sizes = sizes(split.stream().filter(c -> c.feature().equals(feature)).toList());
            assertThat(Math.abs(sizes.get(EvalCase.TUNING) - sizes.get(EvalCase.HELD))).as(feature)
                .isLessThanOrEqualTo(1);
        }
        assertThat(split.stream().filter(c -> c.id().equals("pinned-1")).findFirst().orElseThrow().half())
            .isEqualTo(EvalCase.HELD);
    }

    @Test
    void split_shouldRefuse_whenTwoCasesShareAnId() {
        List<EvalCase> cases = List.of(aCase("f", "anna", 1, null), aCase("f", "anna", 1, null));

        assertThatThrownBy(() -> EvalCase.split(cases, EvalCase.SEED)).isInstanceOf(IllegalStateException.class)
            .hasMessageContaining("f-anna-1");
    }

    @Test
    void load_shouldBeEmpty_whenTheAreaHasNoCaseFile() {
        assertThat(EvalCase.load("no-such-area")).isEmpty();
    }

    /**
     * A half that is computed moves when a case is added or removed: every later case of that function would swap
     * between the half that is tuned on and the half that decides. So every committed case carries its half
     * ({@code node scripts/eval/pin-halves.mjs} writes it for new cases and never changes an existing one).
     */
    @Test
    void committedCases_shouldAllCarryTheirHalf() throws Exception {
        java.nio.file.Path dir = java.nio.file.Path.of("src", "test", "resources", "eval", "full-measure", "cases");
        List<String> open = new ArrayList<>();
        try (var files = java.nio.file.Files.list(dir)) {
            for (java.nio.file.Path file : files.filter(f -> f.toString().endsWith(".json")).sorted().toList()) {
                for (var node : tools.jackson.databind.json.JsonMapper.builder().build().readTree(file.toFile())) {
                    String half = node.hasNonNull("half") ? node.get("half").asString() : null;
                    if (!EvalCase.TUNING.equals(half) && !EvalCase.HELD.equals(half)) {
                        open.add(file.getFileName() + ":" + node.path("id").asString());
                    }
                }
            }
        }
        assertThat(open).as("cases without a half: run node scripts/eval/pin-halves.mjs").isEmpty();
    }
}
