package io.mrkuhne.mezo.feature.atlas.agent;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.ChatAction;
import io.mrkuhne.mezo.api.dto.AtlasActionPlan;
import io.mrkuhne.mezo.api.dto.WaterLogRequest;
import io.mrkuhne.mezo.feature.atlas.agent.entity.AtlasPlanStepEntity;
import io.mrkuhne.mezo.feature.atlas.agent.repository.AtlasPlanStepRepository;
import io.mrkuhne.mezo.feature.atlas.agent.service.AgentPlanIds;
import io.mrkuhne.mezo.feature.atlas.agent.service.AgentPlanService;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.chataction.entity.ChatActionEntity;
import io.mrkuhne.mezo.feature.chataction.repository.ChatActionRepository;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionErrors;
import io.mrkuhne.mezo.feature.meal.service.WaterLogService;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.Executors;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

/** Confirm, partial failure, retry and undo of a plan card, exactly-once included. */
class AgentPlanExecutionIT extends AbstractAgentPlanIT {

    @Autowired private WaterLogService water;
    @Autowired private AgentPlanService plans;
    @Autowired private AtlasPlanStepRepository ledger;
    @Autowired private ChatActionRepository cards;
    @Autowired private AtlasEventService events;

    private static Map<String, Object> glass(int ml) {
        return step("water", Map.of("amountMl", ml));
    }

    private static List<String> states(AtlasActionPlan p) {
        return p.getSteps().stream().map(s -> s.getExecutionState()).toList();
    }

    @Test
    void testConfirm_shouldRunEveryStepOnceAndAnotherTapChangeNothing_whenAllWork() {
        UUID user = user();
        ChatAction card = storePlan(user, planInput("Víz kétszer", glass(200), step("water", Map.of("amountMl", 300), 1)));
        assertThat(water.sumForDay(user, today.today())).isZero();

        ChatAction done = actions.confirm(user, card.getId(), null);
        ChatAction again = actions.confirm(user, card.getId(), null);

        assertThat(done.getStatus()).isEqualTo("done");
        assertThat(done.getUndoUntil()).isNotNull();
        assertThat(again.getExecutedAt()).isEqualTo(done.getExecutedAt());
        assertThat(water.sumForDay(user, today.today())).isEqualTo(500);
        AtlasActionPlan view = plans.view(user, card.getId());
        assertThat(view.getExecutionState()).isEqualTo("done");
        assertThat(states(view)).containsExactly("done", "done");
        assertThat(view.getSteps().get(1).getIdempotencyKey()).isEqualTo(AgentPlanIds.stepKey(card.getId(), 2));
        assertThat(events.recent(user, Set.of("plan_executed"), Instant.EPOCH, Instant.now().plusSeconds(60))).hasSize(1);
    }

    @Test
    void testConfirm_shouldRunOnce_whenTappedAtTheSameMoment() throws Exception {
        UUID user = user();
        ChatAction card = storePlan(user, planInput("Párhuzamos", glass(200), glass(300)));
        Callable<ChatAction> tap = () -> actions.confirm(user, card.getId(), null);
        try (var pool = Executors.newFixedThreadPool(2)) {
            for (var f : pool.invokeAll(List.of(tap, tap))) {
                assertThat(f.get().getStatus()).isEqualTo("done");
            }
        }
        assertThat(water.sumForDay(user, today.today())).isEqualTo(500);
        assertThat(ledger.findByCreatedByAndActionIdAndDeletedFalseOrderByStepIndexAsc(user, card.getId())).hasSize(2);
    }

    @Test
    void testConfirm_shouldSkipDependantsAndKeepTheRest_whenAStepFails() {
        UUID user = user();
        AgentProbeHandler.FAIL_EXECUTE.set(true);
        ChatAction card = storePlan(user, planInput("Részleges", glass(200), probe("B", true), probe("C", false, 2), glass(100)));

        ChatAction done = actions.confirm(user, card.getId(), null);

        assertThat(done.getStatus()).isEqualTo("done");
        AtlasActionPlan view = plans.view(user, card.getId());
        assertThat(view.getExecutionState()).isEqualTo("partial");
        assertThat(states(view)).containsExactly("done", "failed", "skipped", "done");
        assertThat(view.getSteps().get(1).getErrorCode()).isEqualTo("CHAT_ACTION_UNAVAILABLE");
        assertThat(water.sumForDay(user, today.today())).isEqualTo(300);
    }

    @Test
    void testRetry_shouldRunOnlyTheMissingSteps_whenTheCauseIsGone() {
        UUID user = user();
        AgentProbeHandler.FAIL_EXECUTE.set(true);
        ChatAction card = storePlan(user, planInput("Újra", glass(200), probe("B", true), probe("C", false, 2)));
        actions.confirm(user, card.getId(), null);

        AgentProbeHandler.FAIL_EXECUTE.set(false);
        AtlasActionPlan after = plans.retry(user, card.getId());
        AtlasActionPlan twice = plans.retry(user, card.getId());

        assertThat(after.getExecutionState()).isEqualTo("done");
        assertThat(states(twice)).containsExactly("done", "done", "done");
        assertThat(water.sumForDay(user, today.today())).isEqualTo(200); // the finished step never ran again
        assertThat(AgentProbeHandler.RUNS.get(AgentPlanIds.stepKey(card.getId(), 2)).get()).isEqualTo(2); // failed once, then done
        assertThat(AgentProbeHandler.RUNS.get(AgentPlanIds.stepKey(card.getId(), 3)).get()).isEqualTo(1);
    }

    @Test
    void testRetry_shouldNotRunAStepThatIsNoLongerAllowed_andRecordWhy() {
        UUID user = user();
        AgentProbeHandler.FAIL_EXECUTE.set(true);
        ChatAction card = storePlan(user, planInput("Már nem szabad", glass(200), probe("B", true)));
        actions.confirm(user, card.getId(), null);
        assertThat(AgentProbeHandler.RUNS.get(AgentPlanIds.stepKey(card.getId(), 2)).get()).isEqualTo(1);

        // the technical cause is gone, but the step would be refused today (a rule blocks it, its window passed)
        AgentProbeHandler.FAIL_EXECUTE.set(false);
        AgentProbeHandler.REFUSE_PREPARE.set(true);
        AtlasActionPlan after = plans.retry(user, card.getId());

        assertThat(states(after)).containsExactly("done", "failed");
        assertThat(after.getSteps().get(1).getErrorCode()).isEqualTo("TEST_PROBE_NO_LONGER_ALLOWED");
        assertThat(AgentProbeHandler.RUNS.get(AgentPlanIds.stepKey(card.getId(), 2)).get()).isEqualTo(1); // never executed again
        assertThat(water.sumForDay(user, today.today())).isEqualTo(200);
    }

    @Test
    void testRetry_shouldNotRunAStepThatNowNeedsItsOwnConfirmation_whenTheGuardAsksForOne() {
        UUID user = user();
        AgentProbeHandler.FAIL_EXECUTE.set(true);
        ChatAction card = storePlan(user, planInput("Víz később", probe("B", true), step("water", Map.of("amountMl", 300), 1)));
        actions.confirm(user, card.getId(), null); // B fails, so the water step is left out
        water.logWater(user, WaterLogRequest.builder().amountMl(4900).build()); // meanwhile the day fills up to the cap

        AgentProbeHandler.FAIL_EXECUTE.set(false);
        AtlasActionPlan after = plans.retry(user, card.getId());

        // the health guard would now ask for an explicit yes for this glass; the plan's old confirmation does not cover it
        assertThat(states(after)).containsExactly("done", "failed");
        assertThat(after.getSteps().get(1).getErrorCode()).isEqualTo("ATLAS_AGENT_STEP_NEEDS_CONFIRMATION");
        assertThat(water.sumForDay(user, today.today())).isEqualTo(4900);
    }

    @Test
    void testRetry_shouldBeRefused_whenTheUndoWindowPassed() {
        UUID user = user();
        AgentProbeHandler.FAIL_EXECUTE.set(true);
        ChatAction card = storePlan(user, planInput("Túl késő", glass(200), probe("B", true)));
        actions.confirm(user, card.getId(), null);
        ChatActionEntity row = cards.findById(card.getId()).orElseThrow();
        row.setExecutedAt(today.now().minus(Duration.ofHours(25)));
        cards.saveAndFlush(row);

        AgentProbeHandler.FAIL_EXECUTE.set(false);
        assertThatThrownBy(() -> plans.retry(user, card.getId())).hasMessage("ATLAS_AGENT_RETRY_NOT_POSSIBLE");
        assertThat(AgentProbeHandler.RUNS.get(AgentPlanIds.stepKey(card.getId(), 2)).get()).isEqualTo(1);
    }

    @Test
    void testRetry_shouldBeRefused_whenTheCardWasNeverConfirmed() {
        UUID user = user();
        ChatAction card = storePlan(user, planInput("Még nem", glass(200), glass(300)));
        assertThatThrownBy(() -> plans.retry(user, card.getId())).hasMessage("ATLAS_AGENT_RETRY_NOT_POSSIBLE");
        assertThat(plans.view(user, card.getId()).getExecutionState()).isEqualTo("not_started");
    }

    @Test
    void testUndo_shouldTakeStepsBackInReverseOrder_whenAllAreReversible() {
        UUID user = user();
        ChatAction card = storePlan(user, planInput("Vissza", glass(200), glass(300)));
        actions.confirm(user, card.getId(), null);

        ChatAction undone = actions.undo(user, card.getId());

        assertThat(undone.getStatus()).isEqualTo("undone");
        assertThat(water.sumForDay(user, today.today())).isZero();
        assertThat(plans.view(user, card.getId()).getExecutionState()).isEqualTo("undone");
        assertThat(actions.undo(user, card.getId()).getStatus()).isEqualTo("undone");
    }

    @Test
    void testUndo_shouldReverseTheOrderAndLeaveIrreversibleSteps_whenTheyAreMixed() {
        UUID user = user();
        // test_probe is not in the registry, so the plan view must not promise its undo either way
        ChatAction card = storePlan(user, planInput("Vegyes", step("test_note", Map.of("name", "N")), glass(200)));
        actions.confirm(user, card.getId(), null);
        AtlasActionPlan before = plans.view(user, card.getId());
        assertThat(before.getSteps().get(0).getReversibility()).isEqualTo("irreversible");
        assertThat(before.getSteps().get(1).getReversibility()).isEqualTo("reversible");

        actions.undo(user, card.getId());

        AtlasActionPlan after = plans.view(user, card.getId());
        assertThat(after.getExecutionState()).isEqualTo("partially_undone");
        assertThat(states(after)).containsExactly("done", "undone");
        assertThat(water.sumForDay(user, today.today())).isZero();
    }

    @Test
    void testConfirm_shouldNotOfferAnUndo_whenNothingDoneCanBeTakenBack() {
        UUID user = user();
        ChatAction card = storePlan(user, planInput("Csak jegyzet", step("test_note", Map.of("name", "A")),
            step("test_note", Map.of("name", "B"))));
        ChatAction done = actions.confirm(user, card.getId(), null);
        assertThat(done.getUndoUntil()).isNull();
        assertThatThrownBy(() -> actions.undo(user, card.getId())).hasMessage(ChatActionErrors.UNDO_EXPIRED);
    }

    @Test
    void testUndo_shouldRefuseOnlyTheChangedStepAndKeepGoing_whenOneChangedSince() {
        UUID user = user();
        ChatAction card = storePlan(user, planInput("Közben változott", probe("A", false), probe("B", false), probe("C", false)));
        // the probes are not in the registry: mark them reversible by their undo data in the ledger (they return some)
        actions.confirm(user, card.getId(), null);
        AgentProbeHandler.REFUSE_UNDO_OF_B.set(true);

        assertThatThrownBy(() -> actions.undo(user, card.getId())).hasMessage(ChatActionErrors.CHANGED);

        assertThat(AgentProbeHandler.UNDONE_ORDER).containsExactly("C", "A");
        AtlasActionPlan view = plans.view(user, card.getId());
        assertThat(states(view)).containsExactly("undone", "undo_refused", "undone");
        assertThat(view.getExecutionState()).isEqualTo("partially_undone");
        assertThat(view.getStatus()).isEqualTo("done");
        AgentProbeHandler.REFUSE_UNDO_OF_B.set(false);
        actions.undo(user, card.getId());
        assertThat(plans.view(user, card.getId()).getExecutionState()).isEqualTo("undone");
    }

    @Test
    void testUndo_shouldBeConflict_whenTheWindowPassed() {
        UUID user = user();
        ChatAction card = storePlan(user, planInput("Későn", glass(200), glass(300)));
        actions.confirm(user, card.getId(), null);
        ChatActionEntity row = cards.findById(card.getId()).orElseThrow();
        row.setExecutedAt(today.now().minus(Duration.ofHours(25)));
        cards.saveAndFlush(row);

        assertThatThrownBy(() -> actions.undo(user, card.getId())).hasMessage(ChatActionErrors.UNDO_EXPIRED);
        assertThat(water.sumForDay(user, today.today())).isEqualTo(500);
    }

    @Test
    void testConfirm_shouldNotRunADoneStepAgain_whenTheCardsOwnTransactionFailedAfterwards() {
        UUID user = user();
        ChatAction card = storePlan(user, planInput("Összeomlás után", glass(200), glass(300)));
        // a crash after step 1 committed: its ledger row is done while the card is still pending
        AtlasPlanStepEntity row = new AtlasPlanStepEntity();
        row.setCreatedBy(user);
        row.setActionId(card.getId());
        row.setStepIndex((short) 1);
        row.setType("water");
        row.setArgs(Map.of("amountMl", 200));
        row.setIdempotencyKey(AgentPlanIds.stepKey(card.getId(), 1));
        row.setState(AtlasPlanStepEntity.DONE);
        row.setUndo(Map.of("id", UUID.randomUUID().toString()));
        ledger.saveAndFlush(row);
        assertThat(plans.view(user, card.getId()).getExecutionState()).isEqualTo("running");

        actions.confirm(user, card.getId(), null);

        assertThat(water.sumForDay(user, today.today())).isEqualTo(300); // only step 2 wrote
        assertThat(plans.view(user, card.getId()).getExecutionState()).isEqualTo("done");
    }
}
