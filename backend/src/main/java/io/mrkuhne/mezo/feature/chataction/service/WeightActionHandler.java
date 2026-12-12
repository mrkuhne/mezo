package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.LogWeightRequest;
import io.mrkuhne.mezo.api.dto.WeightLogResponse;
import io.mrkuhne.mezo.feature.biometrics.weight.service.WeightLogService;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.goal.engine.service.GoalEngineService;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.util.Comparator;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/** Weight: {@code {weightKg, date, lastKg?, lastDate?}} — the last earlier weigh-in is shown beside the new one. */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class WeightActionHandler implements ChatActionHandler {

    private final WeightLogService weights;
    private final GoalEngineService goals;
    private final OwnerToday today;

    @Override
    public String type() {
        return "weight";
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        LocalDate date = ActionDays.recent(in.date("date", today.today()), today.today());
        var kg = in.requireDecimal("weightKg", "30", "300").setScale(2, RoundingMode.HALF_UP);
        Optional<WeightLogResponse> last = weights.list(owner).stream().filter(w -> !w.getDate().isAfter(date))
            .max(Comparator.comparing(WeightLogResponse::getDate));
        return ActionPayload.of(
            "weightKg", kg.doubleValue(),
            "date", date.toString(),
            "lastKg", last.map(w -> w.getValue().doubleValue()).orElse(null),
            "lastDate", last.map(w -> w.getDate().toString()).orElse(null));
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        var saved = weights.log(owner, LogWeightRequest.builder().date(p.date("date", null))
            .weightKg(p.requireDecimal("weightKg", "30", "300")).build());
        return ActionPayload.of("id", saved.getId().toString());
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        UUID id = new ActionPayload(undo).requireUuid("id");
        if (weights.exists(owner, id)) {
            weights.delete(owner, id);
            goals.recomputeActiveGoal(owner); // the goal's trend moves back with the weigh-in
        }
    }

    @Override
    public String line(Map<String, Object> payload) {
        return "testsúly, " + payload.get("weightKg") + " kg (" + payload.get("date") + ")";
    }

    /** One weigh-in a day in a conversation: a second number is always a correction. */
    @Override
    public String slot(Map<String, Object> payload) {
        return String.valueOf(payload.get("date"));
    }
}
