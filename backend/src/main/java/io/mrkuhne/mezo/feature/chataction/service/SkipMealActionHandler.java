package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.PlannedSkipKind;
import io.mrkuhne.mezo.api.dto.PlannedSkipRequest;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.meal.service.dayplan.DayPlanService;
import io.mrkuhne.mezo.feature.nutrition.service.dayplan.DayPlanWindow;
import io.mrkuhne.mezo.feature.nutrition.service.dayplan.WindowState;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * Skipping one of the day's planned meals: {@code {slot, ordinal, label, from, to, kcal?, date, reason, reasonText?}}
 * ({@code ordinal} = its 1-based place among the day's windows of that slot, the skip's own key).
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class SkipMealActionHandler implements ChatActionHandler {

    private static final String NO_MEAL = "CHAT_ACTION_NO_PLANNED_MEAL";

    private final DayPlanService dayPlan;
    private final SkipWrites writes;
    private final OwnerToday today;

    @Override
    public String type() {
        return "skip_meal";
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        LocalDate date = today.today(); // the server takes a meal skip for today at the latest, and an earlier day is history
        String slot = in.requireText("slot");
        Integer ordinal = in.integer("ordinal", 1, 9);
        List<DayPlanWindow> ofSlot = dayPlan.plan(owner, date).windows().stream()
            .filter(w -> slot.equals(w.slot().wire())).toList();
        int index = -1;
        for (int i = 0; i < ofSlot.size() && index < 0; i++) {
            WindowState s = ofSlot.get(i).state();
            if (s != WindowState.DONE && s != WindowState.SKIPPED && (ordinal == null || ordinal == i + 1)) {
                index = i;
            }
        }
        if (index < 0 || (in.has("date") && !in.date("date", date).equals(date))) {
            throw ChatActionErrors.stale(NO_MEAL);
        }
        DayPlanWindow w = ofSlot.get(index);
        return ActionPayload.of("slot", slot, "ordinal", index + 1, "label", w.label(),
            "from", PlannedWorkouts.hhmm(w.from()), "to", PlannedWorkouts.hhmm(w.to()),
            "kcal", w.budget() == null ? null : (int) Math.round(w.budget().kcal()),
            "date", date.toString(), "reason", SkipWrites.reason(in).getValue(), "reasonText", in.text("reasonText"));
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        return writes.write(owner, new PlannedSkipRequest().date(p.date("date", null)).kind(PlannedSkipKind.MEAL)
            .sessionKey(p.requireText("slot") + "#" + p.requireInteger("ordinal", 1, 9))
            .plannedKcal(p.integer("kcal", 0, 5000))
            .reasonCategory(SkipWrites.reason(p)).reasonText(p.text("reasonText")));
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        writes.undo(owner, new ActionPayload(payload).date("date", null), undo);
    }

    @Override
    public String line(Map<String, Object> payload) {
        return "étkezés kihagyása (" + payload.get("date") + "): " + payload.get("label");
    }

    @Override
    public String slot(Map<String, Object> payload) {
        return payload.get("slot") + "#" + payload.get("ordinal");
    }
}
