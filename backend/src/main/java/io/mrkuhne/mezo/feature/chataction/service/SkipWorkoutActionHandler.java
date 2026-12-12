package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.PlannedSkipKind;
import io.mrkuhne.mezo.api.dto.PlannedSkipRequest;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService.Window;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/** Skipping a planned gym or weekly sport session: {@code {kind: gym|sport, date, time?, label, reason, reasonText?}}. */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class SkipWorkoutActionHandler implements ChatActionHandler {

    private final PlannedWorkouts workouts;
    private final SkipWrites writes;
    private final OwnerToday today;

    @Override
    public String type() {
        return "skip_workout";
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        LocalDate date = in.date("date", today.today());
        if (date.isBefore(today.today())) {
            throw ChatActionErrors.field("date");
        }
        String kind = in.text("kind");
        var gym = "sport".equals(kind) ? null : workouts.gym(owner, date).orElse(null);
        List<Window> sport = PlannedWorkouts.GYM.equals(kind) ? List.of() : workouts.sport(owner, date).stream()
            .filter(w -> !in.has("time") || PlannedWorkouts.hhmm(w.start()).equals(PlannedWorkouts.hhmm(in.time("time"))))
            .toList();
        if (gym == null && sport.isEmpty()) {
            throw ChatActionErrors.stale(PlannedWorkouts.NO_SESSION);
        }
        if ((gym == null ? 0 : 1) + sport.size() > 1) {
            throw ChatActionErrors.field(gym != null ? "kind" : "time"); // more than one that day: which one?
        }
        boolean isGym = gym != null;
        return ActionPayload.of("kind", isGym ? PlannedWorkouts.GYM : "sport", "date", date.toString(),
            "time", PlannedWorkouts.hhmm(isGym ? gym.time() : sport.getFirst().start()),
            "label", isGym ? gym.label() : sport.getFirst().label(),
            "reason", SkipWrites.reason(in).getValue(), "reasonText", in.text("reasonText"));
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        LocalDate date = p.date("date", null);
        PlannedSkipRequest request = new PlannedSkipRequest().date(date)
            .reasonCategory(SkipWrites.reason(p)).reasonText(p.text("reasonText"));
        if (PlannedWorkouts.GYM.equals(p.text("kind"))) {
            request.kind(PlannedSkipKind.GYM);
        } else {
            request.kind(PlannedSkipKind.SPORT).dayOfWeek(date.getDayOfWeek().getValue() - 1).time(p.requireText("time"));
        }
        return writes.write(owner, request);
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        writes.undo(owner, new ActionPayload(payload).date("date", null), undo);
    }

    @Override
    public String line(Map<String, Object> payload) {
        return "edzés kihagyása (" + payload.get("date") + "): " + payload.getOrDefault("label", payload.get("kind"));
    }

    @Override
    public String slot(Map<String, Object> payload) {
        return payload.get("date") + " " + payload.get("kind") + " " + payload.get("time");
    }
}
