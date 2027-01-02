package io.mrkuhne.mezo.feature.companion.tools;

import io.mrkuhne.mezo.feature.companion.service.DayFigures;
import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.feature.lifelog.context.ContextProfile;
import io.mrkuhne.mezo.feature.lifelog.context.Detail;
import io.mrkuhne.mezo.feature.lifelog.context.Window;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.service.LifeContext;
import io.mrkuhne.mezo.feature.wearable.entity.CalendarEventEntity;
import io.mrkuhne.mezo.feature.wearable.entity.DailyMetricEntity;
import io.mrkuhne.mezo.feature.wearable.repository.CalendarEventRepository;
import io.mrkuhne.mezo.feature.wearable.repository.DailyMetricRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.time.Duration;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * Boop B3 (mezo-r36n9.13, spec §7.6): the two day reads the conversation planner can call — the watch's
 * day metrics and today's calendar. "Today" is the owner's day ({@link OwnerToday}); the calendar is
 * with titles (owner decision #69), which the sensitivity gate closes like every other word.
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class DayTools {

    private static final int WEEK = 7;
    private static final Locale HU = Locale.of("hu");
    /** About a month of short days; what does not fit is named by the shared context. */
    private static final int MAX_CHARS = 24_000;

    private final DailyMetricRepository dailyMetrics;
    private final CalendarEventRepository calendarEvents;
    private final OwnerToday ownerToday;
    private final LifeContext lifeContext;
    private final SensitivityGate gate;

    @Tool(name = "get_wearable", description = "Az óra (Apple Health) napi adatai: lépés, nyugalmi pulzus, "
            + "HRV, aktív kalória, a 14 napos szokott értékhez mérve. scope=today (alapértelmezés): a mai nap "
            + "eddig; week: az utolsó 7 nap naponként. Használd, amikor a mai/heti mozgás, pulzus vagy HRV kell.")
    public String wearable(@ToolParam(required = false, description = "today (alapértelmezés) vagy week")
            String scope, ToolContext ctx) {
        UUID user = ToolContexts.userId(ctx);
        LocalDate today = ownerToday.today();
        Map<LocalDate, DailyMetricEntity> byDate = dailyMetrics
            .findByCreatedByAndDeletedFalseAndDateBetweenOrderByDate(user, today.minusDays(DayFigures.BASELINE_DAYS), today).stream()
            .collect(Collectors.toMap(DailyMetricEntity::getDate, Function.identity(), (a, b) -> b));
        if ("week".equals(scope)) {
            List<String> lines = new ArrayList<>();
            for (int i = WEEK - 1; i >= 0; i--) {
                LocalDate d = today.minusDays(i);
                lines.add(d + ": " + dayLine(byDate.get(d)));
            }
            return "Óra, utolsó 7 nap:\n" + String.join("\n", lines);
        }
        if (scope != null && !"today".equals(scope)) {
            return "Ismeretlen scope. Használható: today, week.";
        }
        DailyMetricEntity m = byDate.get(today);
        if (m == null) {
            return "Óra, ma (" + today + "): " + ToolText.NO_DATA;
        }
        Double restingUsual = DayFigures.usual(today, byDate, DailyMetricEntity::getRestingHr);
        Double hrvUsual = DayFigures.usual(today, byDate, DayFigures::hrv);
        List<String> parts = new ArrayList<>();
        parts.add(m.getSteps() == null ? "lépés: " + ToolText.NO_DATA : m.getSteps() + " lépés eddig");
        if (m.getRestingHr() != null) {
            parts.add("nyugalmi pulzus " + m.getRestingHr() + DayFigures.usualSuffix(restingUsual));
        }
        if (m.getHrvMs() != null) {
            parts.add("HRV " + DayFigures.hrv(m) + " ms" + DayFigures.usualSuffix(hrvUsual));
        }
        if (m.getActiveKcal() != null) {
            parts.add("aktív " + m.getActiveKcal() + " kcal");
        }
        return "Óra, ma (" + today + "): " + String.join(", ", parts);
    }

    @Tool(name = "get_calendar", description = "A mai naptár: események címe, kezdete, vége és hossza, "
            + "jelölve, ami már elmúlt. scope=today. Használd, amikor a nap beosztása, szabad idő vagy a "
            + "hátralévő elfoglaltság számít.")
    public String calendar(@ToolParam(required = false, description = "today (alapértelmezés)") String scope,
            ToolContext ctx) {
        if (scope != null && !"today".equals(scope)) {
            return "Ismeretlen scope. Használható: today.";
        }
        UUID user = ToolContexts.userId(ctx);
        LocalDate today = ownerToday.today();
        ZoneId zone = ownerToday.zone();
        var now = ownerToday.now();
        List<CalendarEventEntity> events = calendarEvents.findByCreatedByAndDeletedFalseAndDateOrderByStartAt(user, today);
        if (events.isEmpty()) {
            return "Naptár, ma (" + today + "): nincs esemény.";
        }
        OpenAreas areas = gate.forMeasurements(ctx);
        List<String> lines = new ArrayList<>();
        for (CalendarEventEntity e : events) {
            String title = e.getTitle() == null || e.getTitle().isBlank() ? ""
                : " " + HuText.quoted(SensitivityGate.note(areas, e.getTitle()));
            if (e.isAllDay() || e.getStartAt() == null || e.getEndAt() == null) {
                lines.add("egész napos esemény" + title);
                continue;
            }
            LocalTime start = LocalTime.ofInstant(e.getStartAt(), zone);
            LocalTime end = LocalTime.ofInstant(e.getEndAt(), zone);
            lines.add(DayFigures.hhmm(start) + "–" + DayFigures.hhmm(end) + " (" + Duration.between(e.getStartAt(), e.getEndAt()).toMinutes()
                + " perc)" + title + (e.getEndAt().isAfter(now) ? "" : " — elmúlt"));
        }
        return "Naptár, ma (" + today + "):\n" + String.join("\n", lines);
    }

    /** More days than this do not fit into one answer: the summaries and the comparing tool are for those. */
    static final int MAX_DAYS = 31;

    @Tool(name = "get_days", description = "Bármelyik nap vagy időszak minden naplózott adata, időrendben: étkezés, víz, "
            + "étrend-kiegészítő, súly, alvás, bejelentkezés, mozgás, edzés, óraadat, naptár, napló, szokás, kihagyás és "
            + "minden más. from és to: ÉÉÉÉ-HH-NN (egy naphoz elég a from; legfeljebb 31 nap). kinds: csak ezek a fajták, "
            + "például [\"víz\", \"étkezés\"]. Használd, ha egy régebbi nap vagy egy olyan adat kell, amire nincs külön "
            + "eszköz.")
    public String days(@ToolParam(required = false, description = "első nap, YYYY-MM-DD") LocalDate from,
            @ToolParam(required = false, description = "utolsó nap, YYYY-MM-DD") LocalDate to,
            @ToolParam(required = false, description = "a kért adatfajták neve, üresen minden") List<String> kinds,
            ToolContext ctx) {
        LocalDate start = from != null ? from : to != null ? to : ownerToday.today();
        LocalDate end = to != null ? to : start;
        LocalDate last = end.isBefore(start) ? start : end;
        LocalDate asked = end.isBefore(start) ? end : start;
        LocalDate first = asked.isBefore(last.minusDays(MAX_DAYS - 1L)) ? last.minusDays(MAX_DAYS - 1L) : asked;
        List<String> wanted = kinds == null ? List.of() : kinds.stream().filter(Objects::nonNull)
            .map(k -> k.strip().toLowerCase(HU)).filter(k -> !k.isEmpty()).toList();
        List<String> known = Arrays.stream(FactType.values()).map(FactType::label).toList();
        List<String> unknown = wanted.stream().filter(k -> !known.contains(k)).toList();
        if (!unknown.isEmpty()) {
            return "Ismeretlen adatfajta: " + String.join(", ", unknown) + ". Használható: " + String.join(", ", known) + ".";
        }
        ContextProfile profile = ContextProfile.of("get_days")
            .window(Window.lastDays((int) ChronoUnit.DAYS.between(first, last) + 1), Detail.FULL).budgetChars(MAX_CHARS);
        for (StandingType type : StandingType.values()) {
            profile = profile.exclude(type, "az eszköz napokat mond el, nem állapotokat");
        }
        if (!wanted.isEmpty()) {
            for (FactType type : FactType.values()) {
                profile = wanted.contains(type.label()) ? profile : profile.exclude(type, "nem ezt kérdezte");
            }
        }
        OpenAreas areas = gate.forMeasurements(ctx);
        UUID user = ToolContexts.userId(ctx);
        return "Napok, " + (first.equals(last) ? first : first + " – " + last)
            + (first.equals(asked) ? "" : " (egyszerre legfeljebb " + MAX_DAYS + " nap)") + ":\n"
            + lifeContext.assemble(user, profile, last, facts -> gate.shown(user, areas, SensitivityGate.CLOSED_PART, facts))
                .text();
    }

    private static String dayLine(DailyMetricEntity m) {
        if (m == null) {
            return ToolText.NO_DATA;
        }
        List<String> parts = new ArrayList<>();
        if (m.getSteps() != null) {
            parts.add(m.getSteps() + " lépés");
        }
        if (m.getRestingHr() != null) {
            parts.add("nyugalmi pulzus " + m.getRestingHr());
        }
        if (m.getHrvMs() != null) {
            parts.add("HRV " + DayFigures.hrv(m) + " ms");
        }
        if (m.getActiveKcal() != null) {
            parts.add("aktív " + m.getActiveKcal() + " kcal");
        }
        return parts.isEmpty() ? ToolText.NO_DATA : String.join(", ", parts);
    }
}
