package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.SportEventCreateRequest;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.train.service.SportService;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.temporal.ChronoUnit;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/** A one-off sport ahead of him: {@code {sport, date, time, durationMin, kind?, location?}}. */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class SportEventActionHandler implements ChatActionHandler {

    private static final int USUAL_MINUTES = 90;
    private static final int MAX_DAYS_AHEAD = 365;

    private final SportService sports;
    private final OwnerToday today;

    @Override
    public String type() {
        return "sport_event";
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        String sport = SportNames.require(in);
        LocalDate date = in.date("date", null);
        if (date == null || date.isBefore(today.today()) || date.isAfter(today.today().plusDays(MAX_DAYS_AHEAD))) {
            throw ChatActionErrors.field("date");
        }
        LocalTime time = in.time("time");
        if (time == null || date.atTime(time).atZone(today.zone()).toInstant().isBefore(today.now())) {
            throw ChatActionErrors.field("time");
        }
        Integer minutes = in.integer("durationMin", 15, 360);
        String kind = in.has("kind") ? in.text("kind") : "training";
        if (!"training".equals(kind) && !"match".equals(kind)) {
            throw ChatActionErrors.field("kind");
        }
        String at = time.truncatedTo(ChronoUnit.MINUTES).toString();
        if (sports.listEvents(owner, date, date).stream().anyMatch(e -> sport.equals(e.getSport()) && at.equals(e.getTime()))) {
            throw ChatActionErrors.stale("CHAT_ACTION_EVENT_EXISTS");
        }
        return ActionPayload.of("sport", sport, "date", date.toString(), "time", at,
            "durationMin", minutes == null ? USUAL_MINUTES : minutes, "kind", kind,
            "location", HabitActionHandler.cut(in.text("location"), 120));
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        return ActionPayload.of("id", sports.createEvent(owner, SportEventCreateRequest.builder().sport(p.requireText("sport"))
            .date(p.date("date", null)).time(p.requireText("time")).durationMin(p.requireInteger("durationMin", 15, 360))
            .kind(p.text("kind")).location(p.text("location")).build()).getId().toString());
    }

    /** An event cannot be edited in the app, only deleted; one already gone is fine. */
    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        UUID id = new ActionPayload(undo).requireUuid("id");
        LocalDate date = new ActionPayload(payload).date("date", null);
        if (sports.listEvents(owner, date, date).stream().anyMatch(e -> e.getId().equals(id))) {
            sports.deleteEvent(owner, id);
        }
    }

    @Override
    public boolean sameThing(Map<String, Object> a, Map<String, Object> b) {
        return Objects.equals(a.get("sport"), b.get("sport"));
    }

    @Override
    public String line(Map<String, Object> p) {
        return "sportesemény a naptárba: " + SportNames.of(String.valueOf(p.get("sport")))
            + ("match".equals(p.get("kind")) ? " meccs" : "") + ", " + p.get("date") + " " + p.get("time") + ", " + p.get("durationMin")
            + " perc" + (p.get("location") == null ? "" : ", " + p.get("location"));
    }
}
