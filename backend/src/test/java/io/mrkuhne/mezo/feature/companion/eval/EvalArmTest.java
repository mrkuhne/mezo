package io.mrkuhne.mezo.feature.companion.eval;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.io.InputStream;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Test;
import org.yaml.snakeyaml.Yaml;

class EvalArmTest {

    @Test
    @SuppressWarnings("unchecked")
    void overridesEveryProductionFeatureModel() throws Exception {
        Map<String, Object> root;
        try (InputStream in = getClass().getResourceAsStream("/application.yml")) {
            root = new Yaml().load(in);
        }
        Map<String, Object> openai = (Map<String, Object>) dig(root, "mezo", "companion", "llm", "openai");
        Map<String, Object> featureModels = (Map<String, Object>) openai.get("feature-models");
        Set<String> keys = featureModels.keySet().stream()
            .map(k -> k.replace("[", "").replace("]", ""))
            .collect(Collectors.toSet());

        assertThat(keys).isNotEmpty();
        assertThat(EvalArm.PRODUCTION_FEATURE_MODEL_KEYS).containsAll(keys);
    }

    @Test
    void l6LowCoversOnlyBackgroundFeatures() {
        EvalArm arm = EvalArm.of("L6-low");

        assertThat(arm.model()).isEqualTo("gpt-6-luna");
        assertThat(arm.effort()).isEqualTo("low");
        assertThat(arm.covers("proactive_feed")).isTrue();
        assertThat(arm.covers("companion_hypothesis")).isTrue();
        assertThat(arm.covers("chat_deep")).isFalse();
        assertThat(arm.covers("meal_draft")).isFalse();
    }

    @Test
    void s62CoversOnlyWeeklyReviewAndHypothesis() {
        EvalArm arm = EvalArm.of("S62");

        assertThat(arm.model()).isEqualTo("gpt-6.2-sol");
        assertThat(EvalArm.ALL_FEATURES.stream().filter(arm::covers))
            .containsExactlyInAnyOrder("proactive_weekly_review", "companion_hypothesis");
    }

    @Test
    void productionEffortArmsCoverEveryFeature() {
        for (String id : Set.of("L56", "L6", "T56", "T61")) {
            EvalArm arm = EvalArm.of(id);
            assertThat(arm.effort()).as(id).isNull();
            assertThat(EvalArm.ALL_FEATURES).allMatch(arm::covers);
        }
    }

    @Test
    void unknownArmThrows() {
        assertThatThrownBy(() -> EvalArm.of("X9")).isInstanceOf(IllegalArgumentException.class)
            .hasMessageContaining("X9");
    }

    @SuppressWarnings("unchecked")
    private static Object dig(Map<String, Object> map, String... path) {
        Object current = map;
        for (String key : path) {
            current = ((Map<String, Object>) current).get(key);
        }
        return current;
    }
}
