package io.mrkuhne.mezo.feature.companion.tools;

import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.port.ChatActionPort;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.ai.support.ToolCallbacks;
import org.springframework.ai.tool.ToolCallback;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * The V0.5 tool registry — the ONLY place companion tools are assembled (IDENT-2: everything in
 * here is a read over our own features; the ArchUnit rule companion_tools_are_internal_sphere_only
 * guards the boundary structurally). The {@code propose_*} tools (mezo-r36n9.407) only draft a card: they write
 * no domain data, the owner's tap does. Every callback is wrapped in RecordingToolCallback so the
 * per-turn audit + budget can never be bypassed.
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class CompanionToolRegistry {

    private final TrainTools trainTools;
    private final BiometricsTools biometricsTools;
    private final FuelTools fuelTools;
    private final GoalTools goalTools;
    private final MedicationTools medicationTools;
    private final MemoryTools memoryTools;
    private final PracticeTools practiceTools;
    private final InsightsTools insightsTools;
    private final LifeGoalTools lifeGoalTools;
    private final CompanionProperties properties;
    private final ConversationContextTools conversationContextTools;
    private final PersonalRecordTools personalRecordTools;
    private final FeedContextTools feedContextTools;
    /** Boop B3 (mezo-r36n9.13): get_wearable / get_calendar — conversation-first planner reads. */
    private final DayTools dayTools;
    /** Boop B6 Évad S2 (mezo-r36n9.16): get_season. */
    private final SeasonTools seasonTools;
    /** Boop B7 K2 (mezo-r36n9.17): get_capacity. */
    private final CapacityTools capacityTools;
    /** mezo-r36n9.407: the action cards' proposing tools; no bean = read-only chat. */
    private final ObjectProvider<ChatActionPort> chatActions;
    /** Atlas 3.3 (mezo-r36n9.485.11): read_fact_history — offered only while change-history is on. */
    private final FactHistoryTools factHistoryTools;
    private final io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties atlas;

    /** Same owned source readers, without a fabricated current conversation. */
    public List<ToolCallback> feedCallbacks(ToolCallAudit audit) {
        var all = new java.util.ArrayList<>(callbacks(audit));
        Arrays.stream(ToolCallbacks.from(personalRecordTools, feedContextTools))
                .map(cb -> new RecordingToolCallback(cb, audit)).forEach(all::add);
        return List.copyOf(all);
    }

    /** Full catalogue available on EVERY conversation-first turn, independent of topic. */
    public List<ToolCallback> conversationCallbacks(ToolCallAudit audit) {
        var all = new java.util.ArrayList<>(callbacks(audit));
        Arrays.stream(ToolCallbacks.from(conversationContextTools, personalRecordTools, dayTools))
                .map(cb -> new RecordingToolCallback(cb, audit)).forEach(all::add);
        if (atlas.changeHistory()) {
            // Atlas 3.3: off = the catalogue (and so the planner prompt) is what it was
            Arrays.stream(ToolCallbacks.from(factHistoryTools))
                    .map(cb -> new RecordingToolCallback(cb, audit)).forEach(all::add);
        }
        chatActions.ifAvailable(port -> port.tools().stream()
                .map(cb -> new RecordingToolCallback(cb, audit)).forEach(all::add));
        return List.copyOf(all);
    }

    public ToolCallAudit newTurnAudit() {
        return new ToolCallAudit(
                properties.tools().maxCallsPerTurn(), properties.tools().maxRefsPerTurn());
    }

    public List<ToolCallback> callbacks(ToolCallAudit audit) {
        return Arrays.stream(
                        ToolCallbacks.from(trainTools, biometricsTools, fuelTools, goalTools, medicationTools,
                                memoryTools, practiceTools, insightsTools, lifeGoalTools, seasonTools, capacityTools))
                .<ToolCallback>map(cb -> new RecordingToolCallback(cb, audit))
                .toList();
    }

    public Map<String, Object> toolContext(UUID userId, ToolCallAudit audit) {
        return Map.of(ToolContexts.USER_ID, userId, ToolContexts.AUDIT, audit);
    }
}
