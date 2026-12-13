package io.mrkuhne.mezo.feature.atlas.agent.service;

import io.mrkuhne.mezo.feature.atlas.agent.config.AgentPlanEnabled;
import io.mrkuhne.mezo.feature.atlas.agent.entity.AtlasPlanStepEntity;
import io.mrkuhne.mezo.feature.atlas.agent.repository.AtlasPlanStepRepository;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.atlas.safety.config.GuardedHandlerPostProcessor;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionErrors;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionHandler;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionHandlers;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Supplier;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Runs and takes back the steps of a plan card (mezo-r36n9.420). Every step commits in a transaction of its own TOGETHER
 * with its ledger row, so a failing step cannot poison the others or the card's transaction; before a step runs its ledger
 * row is read, and a {@code done} one is never run again (exactly once across retries, double taps and crashes). The
 * caller (the card's confirm, or the retry) holds the card's row lock, so two executions never overlap.
 */
@Slf4j
@Service
@AgentPlanEnabled
public class AgentPlanExecutor {

    public static final int PLAN_VERSION = 1;
    static final String STEP_FAILED = "ATLAS_AGENT_STEP_FAILED";
    static final String STEP_SKIPPED = "ATLAS_AGENT_STEP_SKIPPED";
    static final String STEP_NEEDS_CONFIRMATION = "ATLAS_AGENT_STEP_NEEDS_CONFIRMATION";
    private static final int MAX_CODE = 64;

    private final AtlasPlanStepRepository ledger;
    private final ObjectProvider<ChatActionHandlers> handlers;
    private final AtlasEventService events;
    private final OwnerToday today;
    private final TransactionTemplate separately;

    public AgentPlanExecutor(AtlasPlanStepRepository ledger, ObjectProvider<ChatActionHandlers> handlers,
                             AtlasEventService events, OwnerToday today, PlatformTransactionManager transactionManager) {
        this.ledger = ledger;
        this.handlers = handlers;
        this.events = events;
        this.today = today;
        this.separately = new TransactionTemplate(transactionManager);
        this.separately.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
    }

    /**
     * Runs every step that is not done yet, in dependency order. Returns the plan's undo map, or null when nothing done can
     * be taken back (so the card never promises an undo that cannot happen).
     */
    public Map<String, Object> run(UUID owner, UUID cardId, List<AgentStep> steps) {
        return run(owner, cardId, steps, false);
    }

    /**
     * As {@link #run(UUID, UUID, List)}; with {@code revalidate} every step that is about to run first passes its own
     * handler's {@code prepare} again (and so the health guard). A retry needs this: the steps were validated when the
     * owner confirmed the plan, and what was allowed then may be refused now (a recovery period opened, the date left
     * the capture window). A refused step is recorded as failed with the rule's code and is not executed.
     */
    public Map<String, Object> run(UUID owner, UUID cardId, List<AgentStep> steps, boolean revalidate) {
        Map<Integer, String> state = new LinkedHashMap<>();
        rows(owner, cardId).forEach(r -> state.put((int) r.getStepIndex(), r.getState()));
        for (AgentStep step : steps) {
            String current = state.get(step.index());
            if (current != null && !retryable(current)) {
                continue;
            }
            boolean dependenciesDone = step.dependsOn().stream().allMatch(d -> AtlasPlanStepEntity.DONE.equals(state.get(d)));
            if (!dependenciesDone) {
                state.put(step.index(), record(owner, cardId, step, AtlasPlanStepEntity.SKIPPED, STEP_SKIPPED));
                continue;
            }
            state.put(step.index(), runStep(owner, cardId, step, revalidate));
        }
        long done = state.values().stream().filter(AtlasPlanStepEntity.DONE::equals).count();
        events.record(owner, AtlasEventService.PLAN_EXECUTED, "action", cardId, today.now(),
            Map.of("steps", steps.size(), "done", done, "failed", steps.size() - done), "plan:" + cardId);
        return undoMap(owner, cardId, steps);
    }

    private static boolean retryable(String state) {
        return AtlasPlanStepEntity.PENDING.equals(state) || AtlasPlanStepEntity.FAILED.equals(state)
            || AtlasPlanStepEntity.SKIPPED.equals(state);
    }

    private String runStep(UUID owner, UUID cardId, AgentStep step, boolean revalidate) {
        ChatActionHandler child = handlers.getObject().require(step.type());
        try {
            inNewTransaction(() -> {
                if (revalidate) {
                    revalidate(owner, child, step);
                }
                AtlasPlanStepEntity row = row(owner, cardId, step);
                Map<String, Object> undo = child.execute(owner, row.getIdempotencyKey(), step.args());
                row.setState(AtlasPlanStepEntity.DONE);
                row.setUndo(undo == null || undo.isEmpty() ? null : undo);
                row.setErrorCode(null);
                row.setExecutedAt(today.now());
                ledger.saveAndFlush(row);
                return null;
            });
            return AtlasPlanStepEntity.DONE;
        } catch (RuntimeException e) {
            String code = e instanceof SystemRuntimeErrorException && e.getMessage() != null
                && e.getMessage().length() <= MAX_CODE ? e.getMessage() : STEP_FAILED;
            log.info("Plan {} step {} ({}) failed: {}", cardId, step.index(), step.type(), e.getClass().getSimpleName());
            return record(owner, cardId, step, AtlasPlanStepEntity.FAILED, code);
        }
    }

    /**
     * The guarded handler refuses with its own code when a rule now blocks the step. A step that now needs the owner's
     * explicit confirmation, and did not when the plan was confirmed, is not run either: that consent was never given.
     * The stored arguments are executed unchanged, so the ledger and the undo stay consistent.
     */
    private void revalidate(UUID owner, ChatActionHandler child, AgentStep step) {
        Map<String, Object> fresh = child.prepare(owner, new LinkedHashMap<>(step.args()));
        if (Boolean.TRUE.equals(fresh.get(GuardedHandlerPostProcessor.CONFIRMATION_REQUIRED)) && !step.confirmationRequired()) {
            throw ChatActionErrors.stale(STEP_NEEDS_CONFIRMATION);
        }
    }

    private String record(UUID owner, UUID cardId, AgentStep step, String state, String code) {
        inNewTransaction(() -> {
            AtlasPlanStepEntity row = row(owner, cardId, step);
            row.setState(state);
            row.setErrorCode(code);
            ledger.saveAndFlush(row);
            return null;
        });
        return state;
    }

    private AtlasPlanStepEntity row(UUID owner, UUID cardId, AgentStep step) {
        return ledger.findByCreatedByAndActionIdAndDeletedFalseOrderByStepIndexAsc(owner, cardId).stream() // inside the step's own transaction
            .filter(r -> r.getStepIndex() == step.index()).findFirst().orElseGet(() -> {
                AtlasPlanStepEntity r = new AtlasPlanStepEntity();
                r.setCreatedBy(owner);
                r.setActionId(cardId);
                r.setStepIndex((short) step.index());
                r.setType(step.type());
                r.setArgs(step.args());
                r.setIdempotencyKey(AgentPlanIds.stepKey(cardId, step.index()));
                return r;
            });
    }

    /** The undo map the card keeps; null when no done step can be taken back. */
    Map<String, Object> undoMap(UUID owner, UUID cardId, List<AgentStep> steps) {
        java.util.Set<Integer> promised = steps.stream().filter(AgentStep::reversible).map(AgentStep::index)
            .collect(java.util.stream.Collectors.toSet());
        List<AtlasPlanStepEntity> rows = rows(owner, cardId);
        boolean anyReversible = rows.stream().anyMatch(r -> AtlasPlanStepEntity.DONE.equals(r.getState()) && r.getUndo() != null
            && promised.contains((int) r.getStepIndex()));
        if (!anyReversible) {
            return null;
        }
        Map<String, Object> undo = new LinkedHashMap<>();
        undo.put("planVersion", PLAN_VERSION);
        undo.put("planId", cardId.toString());
        List<Map<String, Object>> list = new ArrayList<>();
        rows.forEach(r -> list.add(Map.of("index", (int) r.getStepIndex(), "state", r.getState())));
        undo.put("steps", list);
        return undo;
    }

    /**
     * Takes the done, reversible steps back in reverse order, each in its own transaction. A step the world changed since
     * is recorded {@code undo_refused} and the rest go on; at the end any refusal is a {@code 409} (the card stays done and
     * the plan view shows which steps were and were not taken back). An irreversible step is left, as promised.
     */
    public void undo(UUID owner, UUID cardId, List<AgentStep> steps) {
        List<AtlasPlanStepEntity> rows = new ArrayList<>(rows(owner, cardId));
        boolean refused = false;
        java.util.Set<Integer> promised = steps.stream().filter(AgentStep::reversible).map(AgentStep::index)
            .collect(java.util.stream.Collectors.toSet());
        for (int i = rows.size() - 1; i >= 0; i--) {
            AtlasPlanStepEntity row = rows.get(i);
            boolean again = AtlasPlanStepEntity.DONE.equals(row.getState()) || AtlasPlanStepEntity.UNDO_REFUSED.equals(row.getState());
            if (!again || row.getUndo() == null || !promised.contains((int) row.getStepIndex())) {
                continue;
            }
            ChatActionHandler child = handlers.getObject().require(row.getType());
            UUID rowId = row.getId();
            try {
                inNewTransaction(() -> {
                    child.undo(owner, row.getArgs(), row.getUndo());
                    AtlasPlanStepEntity fresh = ledger.findById(rowId).orElseThrow(ChatActionErrors::notFound);
                    fresh.setState(AtlasPlanStepEntity.UNDONE);
                    fresh.setErrorCode(null);
                    fresh.setUndoneAt(today.now());
                    ledger.saveAndFlush(fresh);
                    return null;
                });
            } catch (RuntimeException e) {
                refused = true;
                String code = e instanceof SystemRuntimeErrorException && e.getMessage() != null
                    && e.getMessage().length() <= MAX_CODE ? e.getMessage() : ChatActionErrors.CHANGED;
                inNewTransaction(() -> {
                    AtlasPlanStepEntity fresh = ledger.findById(rowId).orElseThrow(ChatActionErrors::notFound);
                    fresh.setState(AtlasPlanStepEntity.UNDO_REFUSED);
                    fresh.setErrorCode(code);
                    ledger.saveAndFlush(fresh);
                    return null;
                });
            }
        }
        if (refused) {
            throw ChatActionErrors.changed();
        }
    }

    /** Fresh, detached rows: read in a transaction of their own so the caller's persistence context never serves stale ones. */
    public List<AtlasPlanStepEntity> rows(UUID owner, UUID cardId) {
        return inNewTransaction(() -> ledger.findByCreatedByAndActionIdAndDeletedFalseOrderByStepIndexAsc(owner, cardId));
    }

    private <T> T inNewTransaction(Supplier<T> work) {
        return separately.execute(tx -> work.get());
    }
}
