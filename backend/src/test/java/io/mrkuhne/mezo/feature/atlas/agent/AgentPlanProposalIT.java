package io.mrkuhne.mezo.feature.atlas.agent;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.feature.atlas.agent.service.AgentStep;
import io.mrkuhne.mezo.feature.atlas.agent.tools.AgentPlanTools;
import io.mrkuhne.mezo.feature.atlas.agent.tools.AgentPlanTurnTools;
import io.mrkuhne.mezo.feature.companion.port.ChatActionDraft;
import io.mrkuhne.mezo.feature.companion.port.ChatActionPort;
import io.mrkuhne.mezo.feature.companion.tools.ToolCallAudit;
import io.mrkuhne.mezo.feature.companion.tools.ToolContexts;
import io.mrkuhne.mezo.feature.meal.service.WaterLogService;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.beans.factory.annotation.Autowired;

/** What a plan card accepts and refuses at proposal time; nothing is written before the tap. */
class AgentPlanProposalIT extends AbstractAgentPlanIT {

    @Autowired private WaterLogService water;
    @Autowired private AgentPlanTools tools;
    @Autowired private AgentPlanTurnTools turnTools;

    private static Map<String, Object> glass(int ml) {
        return step("water", Map.of("amountMl", ml));
    }

    private String fieldOf(Throwable t) {
        return ((SystemRuntimeErrorException) t).getMessages().getFirst().getFieldName();
    }

    @Test
    void testPrepare_shouldValidateEveryStepAndWriteNothing_whenThePlanIsGood() {
        UUID user = user();
        Map<String, Object> payload = handlers.require("agent_plan").prepare(user,
            planInput("Röplabda és jegyzet", glass(500), step("test_note", Map.of("name", "B"), 1), step("journal", Map.of("text", "Fáradt volt a vállam."), 1)));

        List<AgentStep> steps = AgentStep.stepsOf(payload);
        assertThat(steps).extracting(AgentStep::index).containsExactly(1, 2, 3);
        assertThat(steps.get(0)).satisfies(s -> {
            assertThat(s.line()).contains("víz");
            assertThat(s.impact()).isEqualTo("adds_entry");
            assertThat(s.reversible()).isTrue();
        });
        assertThat(steps.get(1).reversible()).isFalse(); // test_probe is not in the registry: never promised
        assertThat(steps.get(2).dependsOn()).containsExactly(1);
        assertThat(water.sumForDay(user, today.today())).isZero();
    }

    @Test
    void testPrepare_shouldAssignIndicesFromTheListOrder_whenTheyAreAbsent() {
        UUID user = user();
        var swapped = glass(300);
        swapped.put("index", 2);
        var first = glass(200);
        first.put("index", 1);
        Map<String, Object> payload = handlers.require("agent_plan").prepare(user, planInput("Sorrend", swapped, first));
        assertThat(AgentStep.stepsOf(payload)).extracting(s -> s.args().get("amountMl")).containsExactly(200, 300);
    }

    @Test
    void testPrepare_shouldRefuse_whenATypeIsUnknownOrNeverAStep() {
        UUID user = user();
        for (String type : List.of("nincs_ilyen", "agent_plan", "open_screen", "rutin")) {
            assertThatThrownBy(() -> handlers.require("agent_plan").prepare(user, planInput("x", glass(100), step(type, Map.of()))))
                .satisfies(e -> assertThat(fieldOf(e)).isEqualTo("steps[1].type"));
        }
    }

    @Test
    void testPrepare_shouldRefuse_whenADependencyIsForwardSelfOrUnknown() {
        UUID user = user();
        for (Integer dep : List.of(2, 3, 9)) { // step 2 may only depend on step 1
            assertThatThrownBy(() -> handlers.require("agent_plan").prepare(user, planInput("x", glass(100), step("water", Map.of("amountMl", 100), dep))))
                .satisfies(e -> assertThat(fieldOf(e)).isEqualTo("steps[1].dependsOn"));
        }
        assertThatThrownBy(() -> handlers.require("agent_plan").prepare(user, planInput("ciklus", step("water", Map.of("amountMl", 100), 2),
            step("water", Map.of("amountMl", 100), 1)))).satisfies(e -> assertThat(fieldOf(e)).isEqualTo("steps[0].dependsOn"));
    }

    @Test
    void testPrepare_shouldRefuse_whenTheStepCountIsOutOfRange() {
        UUID user = user();
        assertThatThrownBy(() -> handlers.require("agent_plan").prepare(user, planInput("egy", glass(100))))
            .satisfies(e -> assertThat(fieldOf(e)).isEqualTo("steps"));
        List<Map<String, Object>> nine = new ArrayList<>();
        for (int i = 0; i < 9; i++) {
            nine.add(glass(100));
        }
        assertThatThrownBy(() -> handlers.require("agent_plan").prepare(user, Map.of("title", "sok", "steps", nine)))
            .satisfies(e -> assertThat(fieldOf(e)).isEqualTo("steps"));
    }

    @Test
    void testPrepare_shouldRefuse_whenIndicesRepeat() {
        UUID user = user();
        var a = glass(100);
        a.put("index", 1);
        var b = glass(100);
        b.put("index", 1);
        assertThatThrownBy(() -> handlers.require("agent_plan").prepare(user, planInput("x", a, b)))
            .satisfies(e -> assertThat(fieldOf(e)).isEqualTo("steps[1].index"));
    }

    @Test
    void testPrepare_shouldNameTheStepFieldPath_whenAChildRefusesItsArguments() {
        UUID user = user();
        assertThatThrownBy(() -> handlers.require("agent_plan").prepare(user, planInput("x", glass(100), glass(0))))
            .satisfies(e -> assertThat(fieldOf(e)).isEqualTo("steps[1].amountMl"));
    }

    @Test
    void testPrepare_shouldFlagTheStepForConfirmation_whenTheGuardFindsARecordUnusual() {
        UUID user = user();
        Map<String, Object> payload = handlers.require("agent_plan").prepare(user,
            planInput("x", glass(100), step("journal", Map.of("text", "Megduplázom a gyógyszerem adagját."))));
        assertThat(AgentStep.stepsOf(payload)).extracting(AgentStep::confirmationRequired).containsExactly(false, true);
        assertThat(AgentStep.stepsOf(payload).get(1).args()).doesNotContainKey("confirmationRequired");
    }

    @Test
    void testTool_shouldDraftOneProposal_whenCalledDirectly() {
        UUID user = user();
        ToolCallAudit audit = new ToolCallAudit(10, 10);
        ToolContext context = new ToolContext(Map.of(ToolContexts.USER_ID, user, ToolContexts.AUDIT, audit));

        String result = tools.plan("Két pohár", List.of(
            new AgentPlanTools.StepInput(null, "water", Map.of("amountMl", 250), null),
            new AgentPlanTools.StepInput(null, "water", Map.of("amountMl", 300), List.of(1))), context);

        assertThat(result).startsWith(ChatActionPort.READY_MARKER);
        assertThat(audit.proposals()).singleElement().extracting(ChatActionDraft::type).isEqualTo("agent_plan");
        assertThat(turnTools.tools()).extracting(cb -> cb.getToolDefinition().name()).containsExactly("propose_agent_plan");
        String refused = tools.plan("Rossz", List.of(new AgentPlanTools.StepInput(null, "water", Map.of("amountMl", 0), null),
            new AgentPlanTools.StepInput(null, "water", Map.of("amountMl", 5), null)), context);
        assertThat(refused).contains("steps[0].amountMl");
        assertThat(audit.proposals()).hasSize(1);
    }
}
