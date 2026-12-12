package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.feature.capacity.service.AdjustmentPayload;
import io.mrkuhne.mezo.feature.capacity.service.AdjustmentPayload.ShiftSessionTime;
import io.mrkuhne.mezo.feature.capacity.service.DayAdjustmentService;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import java.time.LocalTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/** Gym session at another hour of its day: {@code {label, date, fromTime?, time}}. */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class WorkoutTimeActionHandler implements ChatActionHandler {

    private final PlannedWorkouts workouts;
    private final DayAdjustmentService ledger;
    private final LedgerWrites writes;

    @Override
    public String type() {
        return "workout_time";
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        LocalTime time = in.time("time");
        PlannedWorkouts.Gym gym = workouts.requireGym(owner, in.date("date", null));
        if (time == null || time.equals(gym.time())) {
            throw ChatActionErrors.field("time");
        }
        ledger.checkOwn(owner, List.of(new ShiftSessionTime(gym.date(), time)));
        return ActionPayload.of("label", gym.label(), "date", gym.date().toString(),
            "fromTime", PlannedWorkouts.hhmm(gym.time()), "time", PlannedWorkouts.hhmm(time));
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        List<AdjustmentPayload> steps = List.of(new ShiftSessionTime(p.date("date", null), p.time("time")));
        return writes.apply(owner, steps, ref);
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        writes.undo(owner, undo);
    }

    @Override
    public String line(Map<String, Object> payload) {
        return "edzés időpontja (" + payload.get("date") + "): " + payload.get("label") + ", "
            + payload.getOrDefault("fromTime", "?") + " → " + payload.get("time");
    }

    @Override
    public String slot(Map<String, Object> payload) {
        return String.valueOf(payload.get("date"));
    }
}
