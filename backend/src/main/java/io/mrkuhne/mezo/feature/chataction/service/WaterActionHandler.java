package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.WaterLogRequest;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.meal.service.WaterLogService;
import java.time.LocalDate;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/** Water: {@code {amountMl, date, dayTotalMl}} ({@code dayTotalMl} = before this glass, for the card's level). */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class WaterActionHandler implements ChatActionHandler {

    public static final String TYPE = "water";

    private final WaterLogService water;
    private final OwnerToday today;

    @Override
    public String type() {
        return TYPE;
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        LocalDate date = ActionDays.recent(in.date("date", today.today()), today.today());
        return ActionPayload.of(
            "amountMl", in.requireInteger("amountMl", 10, 5000),
            "date", date.toString(),
            "dayTotalMl", water.sumForDay(owner, date));
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        var saved = water.logWater(owner, WaterLogRequest.builder()
            .amountMl(p.requireInteger("amountMl", 10, 5000)).date(p.date("date", null)).clientRef(ref).build());
        return ActionPayload.of("id", saved.getId().toString());
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        UUID id = new ActionPayload(undo).requireUuid("id");
        if (water.exists(owner, id)) {
            water.deleteWaterLog(owner, id);
        }
    }

    @Override
    public String line(Map<String, Object> payload) {
        return "víz, " + payload.get("amountMl") + " ml (" + payload.get("date") + ")";
    }
}
