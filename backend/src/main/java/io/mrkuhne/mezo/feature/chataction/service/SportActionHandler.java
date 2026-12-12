package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.SportSessionCreateRequest;
import io.mrkuhne.mezo.api.dto.SportSessionResponse;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.train.service.SportService;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService.Window;
import java.math.BigDecimal;
import java.time.Duration;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.temporal.ChronoUnit;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * A sport he did: {@code {sport, date, time, durationMin, rpe?, kcal?, already?}}. What he did not say comes from his own
 * plan of that day; {@code kcal} is the app's estimate and only shown, {@code already} warns of one logged the same day.
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class SportActionHandler implements ChatActionHandler {

    private static final LocalTime USUAL = LocalTime.of(18, 0);

    private final SportService sports;
    private final PlannedWorkouts planned;
    private final OwnerToday today;

    @Override
    public String type() {
        return "sport";
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        String sport = SportNames.require(in);
        LocalDate date = ActionDays.recent(in.date("date", today.today()), today.today());
        Optional<Window> plan = planned.sport(owner, date).stream().filter(w -> sport.equals(w.label())).findFirst();
        Integer minutes = in.integer("durationMin", 1, 600);
        if (minutes == null) {
            minutes = plan.filter(w -> w.end() != null).map(w -> (int) Math.floorMod(Duration.between(w.start(), w.end()).toMinutes(), 1440L))
                .filter(m -> m > 0 && m <= 600).orElseThrow(() -> ChatActionErrors.field("durationMin"));
        }
        LocalTime time = in.time("time");
        boolean isToday = date.equals(today.today());
        LocalTime now = LocalTime.ofInstant(today.now(), today.zone()).truncatedTo(ChronoUnit.MINUTES);
        if (time != null && isToday && time.isAfter(now)) {
            throw ChatActionErrors.field("time"); // not played yet
        }
        if (time == null) {
            LocalTime justNow = now.getHour() * 60 + now.getMinute() > minutes ? now.minusMinutes(minutes) : LocalTime.MIDNIGHT;
            time = plan.map(Window::start).filter(t -> !isToday || !t.isAfter(now)).orElse(isToday ? justNow : USUAL);
        }
        BigDecimal rpe = in.has("rpe") ? in.requireDecimal("rpe", "1", "10") : null;
        return ActionPayload.of("sport", sport, "date", date.toString(),
            "time", time.truncatedTo(ChronoUnit.MINUTES).toString(), "durationMin", minutes,
            "rpe", rpe == null ? null : rpe.doubleValue(),
            "kcal", sports.estimateKcal(owner, sport, date, minutes, rpe).orElse(null),
            "already", sports.onDay(owner, date).stream().filter(s -> sport.equals(s.getSport()))
                .map(s -> s.getTime() == null ? "aznap" : s.getTime()).findFirst().orElse(null));
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        var saved = sports.logSportSession(owner, SportSessionCreateRequest.builder().clientRef(ref)
            .sport(p.requireText("sport")).date(p.date("date", null)).time(p.requireText("time"))
            .duration(p.requireInteger("durationMin", 1, 600)).rpe(p.decimal("rpe")).build());
        return ActionPayload.of("id", saved.getId().toString(), "state", fingerprint(saved));
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        UUID id = new ActionPayload(undo).requireUuid("id");
        sports.find(owner, id).ifPresent(now -> {
            if (!fingerprint(now).equals(undo.get("state"))) {
                throw ChatActionErrors.changed();
            }
            sports.deleteSportSession(owner, id);
        });
    }

    /** Everything he can edit on a session; the estimated calories follow from these. */
    static String fingerprint(SportSessionResponse s) {
        return Stream.of(s.getSport(), s.getDate(), s.getTime(), s.getDuration(), s.getSetsPlayed(), s.getRounds(),
                s.getRpe() == null ? null : s.getRpe().stripTrailingZeros().toPlainString(), s.getShoulderStrain(), s.getNotes(),
                Boolean.FALSE.equals(s.getKcalIsEstimate()) ? s.getKcal() : null)
            .map(String::valueOf).collect(Collectors.joining("|"));
    }

    @Override
    public boolean sameThing(Map<String, Object> a, Map<String, Object> b) {
        return Objects.equals(a.get("sport"), b.get("sport")) && Objects.equals(a.get("date"), b.get("date"));
    }

    @Override
    public String line(Map<String, Object> p) {
        return SportNames.of(String.valueOf(p.get("sport"))) + ", " + p.get("durationMin") + " perc (" + p.get("date") + " " + p.get("time") + ")"
            + (p.get("rpe") == null ? "" : ", nehézség " + p.get("rpe") + "/10")
            + (p.get("kcal") == null ? "" : ", kb. " + p.get("kcal") + " kcal")
            + (p.get("already") == null ? "" : "; FIGYELEM, erre a napra már van ilyen beírva: " + p.get("already"));
    }
}
