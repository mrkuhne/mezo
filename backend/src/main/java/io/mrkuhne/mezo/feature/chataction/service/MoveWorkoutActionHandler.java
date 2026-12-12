package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.feature.capacity.service.AdjustmentPayload;
import io.mrkuhne.mezo.feature.capacity.service.AdjustmentPayload.MoveSessionDay;
import io.mrkuhne.mezo.feature.capacity.service.AdjustmentPayload.ShiftSessionTime;
import io.mrkuhne.mezo.feature.capacity.service.DayAdjustmentService;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * Gym session to another day of the same week: {@code {templateSessionId, label, fromDate, fromTime?, toDate, time?,
 * days, targets}} ({@code time} only when it also starts at another hour; {@code days} and {@code targets} are the
 * card's week strip).
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class MoveWorkoutActionHandler implements ChatActionHandler {

    private static final String ALREADY_MOVED = "CHAT_ACTION_WORKOUT_ALREADY_MOVED";

    private final PlannedWorkouts workouts;
    private final DayAdjustmentService ledger;
    private final LedgerWrites writes;

    @Override
    public String type() {
        return "move_workout";
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        PlannedWorkouts.Gym gym = workouts.requireGym(owner, in.date("fromDate", null));
        if (!ledger.plannedTemplate(owner, gym.date()).filter(gym.templateId()::equals).isPresent()) {
            throw ChatActionErrors.stale(ALREADY_MOVED); // it stands here by an earlier move: that one is taken back first
        }
        LocalDate to = in.date("toDate", null);
        if (to == null || to.equals(gym.date())) {
            throw ChatActionErrors.field("toDate");
        }
        LocalTime time = in.time("time");
        if (time == null) {
            time = gym.time();
        }
        // a moved session falls back to the plan's own start, so a start shifted earlier has to move along explicitly
        if (Objects.equals(time, gym.time()) && Objects.equals(time, gym.plannedTime())) {
            time = null;
        }
        ledger.checkOwn(owner, steps(gym.templateId(), gym.date(), to, time));
        return ActionPayload.of("templateSessionId", gym.templateId().toString(), "label", gym.label(),
            "fromDate", gym.date().toString(), "fromTime", PlannedWorkouts.hhmm(gym.time()),
            "toDate", to.toString(), "time", PlannedWorkouts.hhmm(time),
            "days", workouts.week(owner, gym.date()),
            "targets", ledger.moveTargets(owner, gym.templateId(), gym.date()).stream().map(LocalDate::toString).toList());
    }

    private static List<AdjustmentPayload> steps(UUID template, LocalDate from, LocalDate to, LocalTime time) {
        List<AdjustmentPayload> out = new ArrayList<>();
        out.add(new MoveSessionDay(template, from, to));
        if (time != null) {
            out.add(new ShiftSessionTime(to, time));
        }
        return out;
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        return writes.apply(owner, steps(p.requireUuid("templateSessionId"), p.date("fromDate", null),
            p.date("toDate", null), p.time("time")), ref);
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        writes.undo(owner, undo);
    }

    @Override
    public String line(Map<String, Object> payload) {
        Object time = payload.getOrDefault("time", payload.get("fromTime"));
        return "edzés áthelyezése: " + payload.get("label") + ", " + payload.get("fromDate") + " → " + payload.get("toDate")
            + (time == null ? "" : " " + time);
    }

    @Override
    public String slot(Map<String, Object> payload) {
        return String.valueOf(payload.get("fromDate"));
    }
}
