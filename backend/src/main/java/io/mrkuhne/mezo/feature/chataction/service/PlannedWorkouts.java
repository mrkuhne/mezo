package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.companion.SessionTimeOverrideSource;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.train.service.EffectivePlanService;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService.Window;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.temporal.ChronoUnit;
import java.time.temporal.TemporalAdjusters;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/** The plan as the workout cards need it: the effective one the app shows (moves, shifts and skips applied). */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class PlannedWorkouts {

    static final String NO_SESSION = "BOOP_NO_PLANNED_SESSION";
    public static final String GYM = "gym";

    private final EffectivePlanService effectivePlan;
    private final WorkoutWindowQueryService windows;
    private final SessionTimeOverrideSource timeOverrides;
    private final OwnerToday today;

    /** A planned gym session as a card names it; {@code time} is where it starts today, {@code plannedTime} the plan's own. */
    public record Gym(UUID templateId, String label, LocalDate date, LocalTime time, LocalTime plannedTime, Integer minutes) {
    }

    /** The day's gym session that is still ahead, empty on a rest day, a skipped one or one already trained. */
    public Optional<Gym> gym(UUID owner, LocalDate date) {
        boolean done = windows.windowsFor(owner, date).stream().anyMatch(w -> GYM.equals(w.kind()) && w.done());
        return done ? Optional.empty() : effectivePlan.plannedSession(owner, date)
            .map(p -> new Gym(p.template().getId(), p.label() == null ? p.template().getType() : p.label(), date,
                p.time(timeOverrides.movedTime(owner, date)), p.plannedTime(), p.minutes()));
    }

    /** The asked day's session, or without a day the next one from today to the end of this week. */
    public Gym requireGym(UUID owner, LocalDate date) {
        if (date != null) {
            return gym(owner, date).orElseThrow(() -> ChatActionErrors.stale(NO_SESSION));
        }
        LocalDate sunday = today.today().with(TemporalAdjusters.nextOrSame(DayOfWeek.SUNDAY));
        for (LocalDate d = today.today(); !d.isAfter(sunday); d = d.plusDays(1)) {
            Optional<Gym> g = gym(owner, d);
            if (g.isPresent()) {
                return g.get();
            }
        }
        throw ChatActionErrors.stale(NO_SESSION);
    }

    /** The day's sport still ahead, in clock order. */
    public List<Window> sport(UUID owner, LocalDate date) {
        return windows.windowsFor(owner, date).stream()
            .filter(w -> "sport".equals(w.kind()) && !w.done() && w.start() != null)
            .sorted(java.util.Comparator.comparing(Window::start)).toList();
    }

    /** {@code date}'s week for the card's strip: {@code [{date, gym, label?}]}, Monday first. */
    public List<Map<String, Object>> week(UUID owner, LocalDate date) {
        LocalDate monday = date.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        Map<LocalDate, List<Window>> byDay = windows.windowsFor(owner, monday, monday.plusDays(6));
        return java.util.stream.IntStream.range(0, 7).mapToObj(monday::plusDays).map(d -> {
            List<Window> day = byDay.getOrDefault(d, List.of());
            return ActionPayload.of("date", d.toString(),
                "gym", day.stream().anyMatch(w -> GYM.equals(w.kind())),
                "label", day.stream().map(Window::label).filter(java.util.Objects::nonNull).findFirst().orElse(null));
        }).toList();
    }

    static String hhmm(LocalTime t) {
        return t == null ? null : t.truncatedTo(ChronoUnit.MINUTES).toString();
    }
}
