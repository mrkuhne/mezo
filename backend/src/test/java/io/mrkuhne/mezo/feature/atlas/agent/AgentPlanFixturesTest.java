package io.mrkuhne.mezo.feature.atlas.agent;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasActionPlan;
import io.mrkuhne.mezo.api.dto.AtlasSafetyCheck;
import java.io.File;
import java.util.List;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.DeserializationFeature;
import tools.jackson.databind.json.JsonMapper;

/** The fixtures the client mocks against must match the contract: strict deserialisation into the generated DTOs. */
class AgentPlanFixturesTest {

    private static final File DIR = new File("../api/fixtures/atlas/agent");
    private final JsonMapper mapper = JsonMapper.builder().enable(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES).build();

    private AtlasActionPlan plan(String name) {
        return mapper.readValue(new File(DIR, name), AtlasActionPlan.class);
    }

    @Test
    void testFixtures_shouldDeserialiseStrictly_andKeepThePlanRules() {
        for (String name : List.of("plan-proposed.json", "plan-done.json", "plan-partial-failure.json", "plan-undone.json")) {
            AtlasActionPlan p = plan(name);
            assertThat(p.getSchemaVersion()).as(name).isEqualTo(1);
            assertThat(p.getConfirmationRequired()).as(name).isTrue();
            assertThat(p.getSteps()).as(name).hasSizeBetween(2, 8);
            assertThat(p.getSteps()).as(name).extracting(s -> s.getIndex()).containsExactlyElementsOf(
                java.util.stream.IntStream.rangeClosed(1, p.getSteps().size()).boxed().toList());
            p.getSteps().forEach(s -> {
                assertThat(s.getLine()).as(name).isNotBlank();
                assertThat(s.getDependencies()).as(name).allMatch(d -> d < s.getIndex());
                assertThat(s.getImpact()).as(name).isIn("adds_entry", "changes_schedule", "changes_plan", "changes_state");
                assertThat(s.getReversibility()).as(name).isIn("reversible", "irreversible");
            });
        }
    }

    @Test
    void testFixtures_shouldShowTheBriefsExampleAndTheStates() {
        AtlasActionPlan proposed = plan("plan-proposed.json");
        assertThat(proposed.getSteps()).extracting(s -> s.getActionType()).containsExactly("sport", "move_workout", "journal");
        assertThat(proposed.getSteps().get(1).getDependencies()).isEmpty();
        assertThat(proposed.getExecutionState()).isEqualTo("not_started");

        AtlasActionPlan partial = plan("plan-partial-failure.json");
        assertThat(partial.getExecutionState()).isEqualTo("partial");
        assertThat(partial.getSteps()).extracting(s -> s.getExecutionState()).containsExactly("done", "failed", "done");
        assertThat(partial.getSteps().get(1).getErrorCode()).isNotBlank();
        assertThat(plan("plan-done.json").getUndoUntil()).isNotNull();
        assertThat(plan("plan-undone.json").getSteps()).allMatch(s -> "undone".equals(s.getExecutionState()));
    }

    @Test
    void testFixtures_shouldShowARefusedSafetyCheck() {
        AtlasSafetyCheck refused = mapper.readValue(new File(DIR, "safety-check-refused.json"), AtlasSafetyCheck.class);
        assertThat(refused.getAllowed()).isFalse();
        assertThat(refused.getReasons()).singleElement().satisfies(r -> assertThat(r.getKind()).isEqualTo("blocked"));
    }
}
