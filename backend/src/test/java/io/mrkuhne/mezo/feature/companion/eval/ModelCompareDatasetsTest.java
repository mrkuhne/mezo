package io.mrkuhne.mezo.feature.companion.eval;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import org.junit.jupiter.api.Test;

/** Shape of the invented model-comparison datasets (mezo-r36n9.466): counts, unique ids, internal consistency. */
class ModelCompareDatasetsTest {

    @Test
    void testDatasets_shouldHaveTheAgreedCountsAndUniqueIds() {
        var personas = ModelComparePersonas.all();
        var questions = ModelComparePersonas.deepQuestions();
        var meals = ModelComparePersonas.mealCases();
        var pairs = ModelComparePersonas.factPairs();

        assertThat(personas).hasSizeGreaterThanOrEqualTo(6);
        assertThat(questions).hasSize(20);
        assertThat(meals).hasSize(20);
        assertThat(pairs).hasSize(20);
        assertThat(unique(personas.stream().map(ModelComparePersonas.Persona::id).toList())).hasSize(personas.size());
        assertThat(unique(questions.stream().map(ModelComparePersonas.DeepQuestion::id).toList())).hasSize(20);
        assertThat(unique(meals.stream().map(ModelComparePersonas.Meal::id).toList())).hasSize(20);
        assertThat(unique(pairs.stream().map(ModelComparePersonas.FactPair::id).toList())).hasSize(20);
        assertThat(pairs.stream().filter(ModelComparePersonas.FactPair::merge).count()).isEqualTo(10);
    }

    @Test
    void testPersonas_shouldCarryFourWeeksOfDataAndTheFirstFourFiveQuestionsEach() {
        var originals = ModelComparePersonas.original();
        var originalIds = originals.stream().map(ModelComparePersonas.Persona::id).toList();
        assertThat(originalIds).containsExactly("bence", "ilona", "mate", "anna");
        for (var p : ModelComparePersonas.all()) {
            assertThat(p.sleep()).as(p.id() + " sleep").hasSize(ModelComparePersonas.DAYS);
            assertThat(p.weight()).as(p.id() + " weight").hasSize(ModelComparePersonas.DAYS);
            assertThat(p.checkins()).as(p.id() + " check-ins").hasSize(ModelComparePersonas.DAYS);
            assertThat(p.water()).as(p.id() + " water").hasSize(ModelComparePersonas.DAYS);
            assertThat(p.facts().size()).as(p.id() + " facts").isBetween(6, 10);
            assertThat(p.workouts()).as(p.id() + " workouts").isNotEmpty();
            assertThat(p.meals()).as(p.id() + " meals").isNotEmpty();
            assertThat(p.journal()).as(p.id() + " journal").isNotEmpty();
            assertThat(p.workouts()).allSatisfy(w -> assertThat(w.day()).isBetween(0, ModelComparePersonas.DAYS - 1));
        }
        for (var p : originals) {
            assertThat(p.sleep()).as(p.id() + " sleep every day").doesNotContainNull();
            assertThat(p.water()).as(p.id() + " water every day").doesNotContainNull();
            assertThat(ModelComparePersonas.deepQuestions().stream()
                .filter(q -> q.personaId().equals(p.id())).count()).as(p.id() + " questions").isEqualTo(5);
        }
        assertThat(ModelComparePersonas.deepQuestions()).allSatisfy(q -> {
            assertThat(originalIds).contains(q.personaId());
            assertThat(q.mustMention()).isNotEmpty();
        });
    }

    @Test
    void testSparsePersona_shouldLeaveWholeDaysUnloggedForThreeToSixDays() {
        var sparse = ModelComparePersonas.persona("dora");
        List<Integer> gaps = new ArrayList<>();
        int run = 0;
        for (int day = 0; day < ModelComparePersonas.DAYS; day++) {
            if (ModelComparePersonas.hasData(sparse, day)) {
                if (run > 0) {
                    gaps.add(run);
                }
                run = 0;
            } else {
                run++;
            }
        }
        assertThat(run).as("yesterday is logged").isZero();
        assertThat(gaps).isNotEmpty().allSatisfy(g -> assertThat(g).isBetween(3, 6));
    }

    private static Set<String> unique(List<String> ids) {
        return new HashSet<>(ids);
    }
}
