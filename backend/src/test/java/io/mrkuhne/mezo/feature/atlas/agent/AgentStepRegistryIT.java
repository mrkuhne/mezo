package io.mrkuhne.mezo.feature.atlas.agent;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.atlas.agent.service.AgentStepKinds;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionHandler;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Stream;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.MethodSource;
import org.springframework.beans.factory.annotation.Autowired;

/** The registry must match reality: a type promised reversible really returns undo data; every handler is classified. */
class AgentStepRegistryIT extends AbstractAgentPlanIT {

    private static final Set<String> TEST_ONLY = Set.of("test_probe", "test_note", "test_dose");

    @Autowired private List<ChatActionHandler> allHandlers;

    static Stream<Map.Entry<String, Map<String, Object>>> samples() {
        return Stream.of(
            Map.entry("water", Map.<String, Object>of("amountMl", 250)),
            Map.entry("weight", Map.<String, Object>of("weightKg", 82.4)),
            Map.entry("journal", Map.<String, Object>of("text", "Ma jól aludtam.")),
            Map.entry("checkin", Map.<String, Object>of("energy", 7, "mood", 6)),
            Map.entry("recovery", Map.<String, Object>of("category", "ILLNESS", "estimate", "FEW_DAYS")),
            Map.entry("test_probe", Map.<String, Object>of("name", "P")),
            Map.entry("test_note", Map.<String, Object>of("name", "N")));
    }

    @ParameterizedTest(name = "{0}")
    @MethodSource("samples")
    void testRegistry_shouldMatchWhatExecuteReturns_forEachSampledType(Map.Entry<String, Map<String, Object>> sample) {
        UUID user = user();
        String type = sample.getKey();
        ChatActionHandler handler = handlers.require(type);
        Map<String, Object> payload = handler.prepare(user, sample.getValue());

        Map<String, Object> undo = handler.execute(user, UUID.randomUUID(), payload);

        boolean returnsUndo = undo != null && !undo.isEmpty();
        boolean promised = handler instanceof io.mrkuhne.mezo.feature.atlas.agent.service.AgentStepTraits t
            ? t.planReversible() : AgentStepKinds.reversible(type);
        assertThat(promised).as("%s promises undo=%s but execute returned undo data=%s", type, promised, returnsUndo)
            .isEqualTo(returnsUndo);
    }

    @org.junit.jupiter.api.Test
    void testRegistry_shouldClassifyEveryEnabledHandler() {
        for (ChatActionHandler h : allHandlers) {
            String type = h.type();
            boolean classified = AgentStepKinds.known().contains(type) || !AgentStepKinds.mayBeStep(type)
                || h instanceof io.mrkuhne.mezo.feature.atlas.agent.service.AgentStepTraits || TEST_ONLY.contains(type);
            assertThat(classified).as("handler type %s is neither in the registry nor excluded", type).isTrue();
        }
    }

    @org.junit.jupiter.api.Test
    void testRegistry_shouldNeverPromiseAnUndo_forTheTypesThatWriteNothing() {
        for (String type : List.of("open_screen", "rutin", "agent_plan")) {
            assertThat(AgentStepKinds.mayBeStep(type)).isFalse();
            assertThat(AgentStepKinds.reversible(type)).isFalse();
        }
    }
}
