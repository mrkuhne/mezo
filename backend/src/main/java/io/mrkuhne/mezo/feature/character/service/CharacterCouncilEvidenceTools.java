package io.mrkuhne.mezo.feature.character.service;

import io.mrkuhne.mezo.feature.character.config.CharacterCouncilDebateProperties;
import io.mrkuhne.mezo.feature.companion.tools.PersonalRecordTools;
import io.mrkuhne.mezo.feature.companion.tools.RecordingToolCallback;
import io.mrkuhne.mezo.feature.companion.tools.ToolCallAudit;
import io.mrkuhne.mezo.feature.companion.tools.ToolContexts;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.ai.support.ToolCallbacks;
import org.springframework.ai.tool.ToolCallback;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallQuota;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.ai.tool.definition.ToolDefinition;
import org.springframework.ai.tool.metadata.ToolMetadata;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;
import tools.jackson.databind.ObjectMapper;

/** Explicit read-only catalogue: no chat identity, planner or data-generating tool is exposed. */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.CHARACTER_SWITCH, FeaturesConfiguration.COMPANION_SWITCH}, havingValue = "true")
public class CharacterCouncilEvidenceTools {
    private final PersonalRecordTools records;
    private final CharacterCouncilPeriodTools periods;
    private final CharacterCouncilDebateProperties properties;

    /** Raw results stay in the transient session; persisted comments retain only tool names. */
    public record Session(List<ToolCallback> callbacks, Map<String, Object> context, ToolCallAudit audit) {
        /** LLM calls of the verdict phase (Szkeptikus + integrator). */
        static final int VERDICT_CALLS = 2;

        /**
         * mezo-o8tcu: what cross-talk must leave in the per-cycle quota — the verdict calls PLUS
         * every evidence read still allowed, because each read is charged to the same cap. With a
         * flat reserve of 2, cross-talk's own reads ate the reserve and the Szkeptikus was refused
         * (CHARACTER_COUNCIL_QUOTA_EXHAUSTED, 17× in production).
         */
        public int verdictReserve() {
            return VERDICT_CALLS + audit.remainingCalls();
        }

        public List<String> successfulToolNames(int fromCall) {
            return audit.toolOutcomes().stream().skip(fromCall).filter(outcome -> {
                if (outcome.result() == null) return false;
                try {
                    var result = new ObjectMapper().readTree(outcome.result());
                    return !result.has("error") && (result.has("records") || result.has("sources") || result.has("domains") || result.has("current") && result.has("baseline"));
                } catch (RuntimeException error) {
                    return false;
                }
            }).map(outcome -> outcome.name()).distinct().toList();
        }
    }

    public Session open(UUID owner) {
        var audit = new ToolCallAudit(properties.maxToolCalls(), properties.maxRefs());
        var callbacks = Arrays.stream(ToolCallbacks.from(records, periods))
                .map(callback -> bounded(callback, audit)).toList();
        return new Session(callbacks, Map.of(ToolContexts.USER_ID, owner, ToolContexts.AUDIT, audit,
                ToolContexts.COMPACT_RECORDS, true), audit);
    }
    private ToolCallback bounded(ToolCallback delegate, ToolCallAudit audit) {
        var recording = new RecordingToolCallback(delegate, audit);
        var quota = LlmCallQuota.capture();
        return new ToolCallback() {
            @Override public ToolDefinition getToolDefinition() { return recording.getToolDefinition(); }
            @Override public ToolMetadata getToolMetadata() { return recording.getToolMetadata(); }
            @Override public String call(String input) { return call(input, null); }
            @Override public String call(String input, ToolContext context) {
                // One critical section covers check + execution/recording, including parallel tool batches.
                synchronized (audit) {
                    // mezo-r36n9.323: refuse the extra read softly. Throwing here aborted the whole
                    // LLM call (the Szkeptikus failed 28 of 42 times once cross-talk had spent the
                    // shared reads) and refused the cycle quota for the integrator too. The model
                    // now gets the "answer from what you already read" result instead.
                    if (audit.budgetExhausted()) {
                        // mezo-r36n9.573: on record, so the integrator sees that the read never ran.
                        if (audit.callCount() < 2 * properties.maxToolCalls()) {
                            audit.recordResult(audit.recordCall(getToolDefinition().name(), input),
                                    RecordingToolCallback.BUDGET_EXHAUSTED);
                        }
                        return RecordingToolCallback.BUDGET_EXHAUSTED;
                    }
                    if (quota != null) quota.charge(false);
                    return recording.call(input, context);
                }
            }
        };
    }

}
