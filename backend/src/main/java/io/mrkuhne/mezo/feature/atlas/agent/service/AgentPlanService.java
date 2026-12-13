package io.mrkuhne.mezo.feature.atlas.agent.service;

import io.mrkuhne.mezo.api.dto.AtlasActionPlan;
import io.mrkuhne.mezo.api.dto.AtlasActionPlanStep;
import io.mrkuhne.mezo.api.dto.AtlasSafetyReason;
import io.mrkuhne.mezo.feature.atlas.agent.config.AgentPlanEnabled;
import io.mrkuhne.mezo.feature.atlas.agent.entity.AtlasPlanStepEntity;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionProperties;
import io.mrkuhne.mezo.feature.chataction.entity.ChatActionEntity;
import io.mrkuhne.mezo.feature.chataction.entity.ChatActionStatus;
import io.mrkuhne.mezo.feature.chataction.mapper.ChatActionMapper;
import io.mrkuhne.mezo.feature.chataction.repository.ChatActionRepository;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionErrors;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.techcore.message.UserMessages;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The typed plan view (never executes) and the retry of an executed plan (mezo-r36n9.420). */
@Service
@RequiredArgsConstructor
@AgentPlanEnabled
public class AgentPlanService {

    private final ChatActionRepository cards;
    private final AgentPlanExecutor executor;
    private final ChatActionMapper mapper;
    private final OwnerToday today;
    private final UserMessages messages;
    private final ChatActionProperties properties;

    /** A foreign, missing or non-plan card is a 404. */
    @Transactional
    public AtlasActionPlan view(UUID owner, UUID actionId) {
        return assemble(plan(owner, actionId), owner);
    }

    /**
     * Re-runs failed and skipped steps of an executed plan under the card's row lock; done steps are never run again.
     * Possible only inside the card's undo window, and each step passes its handler's validation and the health guard again.
     */
    @Transactional
    public AtlasActionPlan retry(UUID owner, UUID actionId) {
        plan(owner, actionId);
        ChatActionEntity card = cards.findWithLockByIdAndCreatedByAndDeletedFalse(actionId, owner)
            .orElseThrow(ChatActionErrors::notFound);
        Instant now = today.now();
        // Only while the plan could still be undone: a step run later would be shown reversible with no way to undo it.
        boolean inWindow = card.getExecutedAt() != null && !card.getExecutedAt().plus(properties.undoWindow()).isBefore(now);
        if (ChatActionStatus.of(card.getStatus()) != ChatActionStatus.DONE || !inWindow) {
            throw ChatActionErrors.stale("ATLAS_AGENT_RETRY_NOT_POSSIBLE");
        }
        // Every step that runs now is validated and guarded again; the confirm-time check does not cover today's state.
        Map<String, Object> undo = executor.run(owner, card.getId(), AgentStep.stepsOf(card.getPayload()), true);
        card.setUndo(undo); // a step that only now ran may be reversible, and one that cannot be is never promised
        card.setUpdatedAt(today.now());
        return assemble(cards.saveAndFlush(card), owner);
    }

    private ChatActionEntity plan(UUID owner, UUID actionId) {
        return cards.findById(actionId).filter(c -> owner.equals(c.getCreatedBy()) && !c.isDeleted()
            && AgentPlanHandler.TYPE.equals(c.getType())).orElseThrow(ChatActionErrors::notFound);
    }

    private AtlasActionPlan assemble(ChatActionEntity card, UUID owner) {
        Instant now = today.now();
        ChatActionStatus status = ChatActionMapper.statusAt(card, now);
        List<AgentStep> steps = AgentStep.stepsOf(card.getPayload());
        Map<Integer, AtlasPlanStepEntity> rows = executor.rows(owner, card.getId()).stream()
            .collect(Collectors.toMap(r -> (int) r.getStepIndex(), Function.identity()));
        List<AtlasActionPlanStep> out = new ArrayList<>();
        for (AgentStep s : steps) {
            AtlasPlanStepEntity row = rows.get(s.index());
            String state = row == null ? AtlasPlanStepEntity.PENDING : row.getState();
            boolean noUndo = row != null && AtlasPlanStepEntity.DONE.equals(state) && row.getUndo() == null;
            boolean undoable = s.reversible() && !noUndo;
            out.add(AtlasActionPlanStep.builder().index(s.index()).actionType(s.type()).validatedArguments(s.args())
                .dependencies(new ArrayList<>(s.dependsOn())).line(s.line()).impact(s.impact())
                .confirmationRequired(s.confirmationRequired())
                .reversibility(undoable ? "reversible" : "irreversible")
                .executionState(state).idempotencyKey(AgentPlanIds.stepKey(card.getId(), s.index()))
                .undoReference(undoable && row != null && row.getUndo() != null && AtlasPlanStepEntity.DONE.equals(state)
                    ? "plan-step:" + row.getId() : null)
                .errorCode(row == null ? null : row.getErrorCode())
                .executedAt(row == null || row.getExecutedAt() == null ? null : row.getExecutedAt().atOffset(ZoneOffset.UTC))
                .safetyReasons(reasons(s)).build());
        }
        OffsetDateTime undoUntil = mapper.toDto(card, now).getUndoUntil();
        String title = String.valueOf(card.getPayload().get("title"));
        return AtlasActionPlan.builder().schemaVersion(1).planId(card.getId()).title(title).status(status.wire())
            .executionState(executionState(status, steps.size(), rows.values().stream().map(AtlasPlanStepEntity::getState).toList()))
            .steps(out).confirmationRequired(true).undoUntil(undoUntil)
            .fallbackText(title + ": " + steps.stream().map(s -> s.index() + ". " + s.line()).collect(Collectors.joining("; ")))
            .build();
    }

    private List<AtlasSafetyReason> reasons(AgentStep s) {
        List<AtlasSafetyReason> out = new ArrayList<>();
        for (Map<String, Object> r : s.safetyReasons()) {
            List<?> args = r.get("args") instanceof List<?> l ? l : List.of();
            out.add(AtlasSafetyReason.builder().code(String.valueOf(r.get("code"))).kind("needs_confirmation")
                .message(messages.text(String.valueOf(r.get("code")), args.toArray()))
                .field(r.get("field") == null ? null : String.valueOf(r.get("field"))).build());
        }
        return out.isEmpty() ? null : out;
    }

    /** Pure: the plan's state from the card's status and its ledger. */
    static String executionState(ChatActionStatus status, int stepCount, List<String> ledger) {
        long done = ledger.stream().filter(AtlasPlanStepEntity.DONE::equals).count();
        long undone = ledger.stream().filter(AtlasPlanStepEntity.UNDONE::equals).count();
        long ran = ledger.stream().filter(x -> !AtlasPlanStepEntity.PENDING.equals(x)).count();
        if (status != ChatActionStatus.DONE && status != ChatActionStatus.UNDONE) {
            return ran > 0 ? "running" : "not_started";
        }
        if (undone > 0) {
            long left = done + ledger.stream().filter(AtlasPlanStepEntity.UNDO_REFUSED::equals).count();
            return left == 0 ? "undone" : "partially_undone";
        }
        if (done == stepCount) {
            return "done";
        }
        return done > 0 ? "partial" : "failed";
    }
}
