package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.api.dto.FuelDayResponse;
import io.mrkuhne.mezo.api.dto.MacroSet;
import io.mrkuhne.mezo.api.dto.SportEventResponse;
import io.mrkuhne.mezo.api.dto.SportScheduleSlotResponse;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepAnchorPort;
import io.mrkuhne.mezo.feature.companion.SessionTimeOverrideSource;
import io.mrkuhne.mezo.feature.intention.service.IntentionFactReader;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.context.ContextProfile;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.service.LifeContext;
import io.mrkuhne.mezo.feature.meal.service.FuelDayService;
import io.mrkuhne.mezo.feature.train.service.EffectivePlanService;
import io.mrkuhne.mezo.feature.train.service.SportService;
import io.mrkuhne.mezo.feature.train.service.SportSlotSkipService;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.format.TextStyle;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.EnumSet;
import java.util.List;
import java.util.Locale;
import java.util.Objects;
import java.util.Optional;
import java.util.OptionalDouble;
import java.util.Set;
import java.util.UUID;
import java.util.function.UnaryOperator;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * The owner's day as the chat gets it (mezo-r36n9.585): the shared context of {@link AiFeature#CHAT}, with the few lines
 * only the chat needs in front of it — how last night, the watch and the food so far compare, and what is still ahead. The
 * "Boop látja" strip ({@link #chips}) and the ready questions ({@link #questions}) come from the same {@link Day}, so
 * the strip shows what the model sees (Boop B3, mezo-r36n9.13, spec §7.6).
 *
 * <p>Nothing here collects the owner's log: a new kind of fact reaches the chat through its reader. Calendar titles never
 * do (B3). What the conversation did not open of his own words is named as left out (Atlas 4.2).
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class ChatDay {

    public static final String HEADER = "[Ma — Boop látja]";
    static final String RULE = """
            [Boop válaszszabály] Te Boop vagy; soha ne nevezd magad Mezónak. Magyarul, a saját hangodon \
            válaszolj. Ha számot használsz, ugyanabban a tagmondatban nevezd meg a forrását is (pl. „az órád \
            szerint a HRV-d 38, a szokott 50", „a reggeli kitöltésed szerint az energiád 6/10"). Ne kérd, hogy \
            elmondja a napját: a fenti blokk a mai napja; ami nincs benne, azt a lekérdező eszközökkel nézd meg.""";

    static final String Q_TIRED = "Miért vagyok fáradtabb, mint tegnap?";
    static final String Q_FOCUS = "Mire figyeljek ma az edzésen?";
    static final String Q_TOMORROW = "Mikor és mit egyek, hogy holnap jól menjen?";
    static final String Q_DEFAULT = "Hogy alakul a napom?";

    private static final int MAX_QUESTIONS = 3;
    /** HRV counts as "below usual" only this far under the 14-day mean (day-to-day noise is a few %). */
    static final double LOW_HRV_RATIO = 0.95;
    /** A last value older than this is left out: it says nothing about the days now (mezo-r36n9.468). */
    static final int LAST_VALUE_MAX_DAYS = 14;
    private static final int MINUTES_PER_HOUR = 60;
    private static final Locale HU = Locale.of("hu");
    private static final String NO_SESSION = "pihenőnap";
    private static final ContextProfile PROFILE = AiFeature.CHAT.profile().orElseThrow();
    private static final Set<FactType> READ = EnumSet.of(FactType.SLEEP, FactType.DAILY_METRIC, FactType.CHECK_IN,
        FactType.MEAL, FactType.WEIGHT, FactType.INTENTION, FactType.CALENDAR_EVENT);
    private static final List<FactType> LAST_VALUES = List.of(FactType.SLEEP, FactType.WEIGHT, FactType.MEAL,
        FactType.CHECK_IN);

    private final LifeContext lifeContext;
    private final SleepAnchorPort sleepAnchor;
    private final EffectivePlanService effectivePlan;
    private final SportService sportService;
    private final SportSlotSkipService sportSlotSkips;
    private final WorkoutWindowQueryService workoutWindows;
    private final FuelDayService fuelDays;
    private final OwnerToday ownerToday;
    /** Boop's moved session time; absent bean = no override. */
    private final ObjectProvider<SessionTimeOverrideSource> sessionTimeOverrides;

    /** A planned gym or sport session: {@code label} for the chip ("Röpi"), {@code noun} for prose ("röpi"). */
    public record Session(String label, String noun, LocalTime time, Integer minutes, String detail) {}

    /**
     * The day's comparisons, read once. {@code nowTime} is the owner's local time when {@code date} is their today,
     * else null; {@code upcomingToday} are today's sessions not started yet, {@code calendarAhead} the starts of the
     * timed events not over yet, {@code lastValues} what the shared week has none of.
     */
    public record Day(UUID owner, LocalDate date, LocalTime nowTime, Integer sleptMin, Integer sleptBeforeMin,
                      Integer restingHr, Double restingUsual, Integer hrvMs, Double hrvUsual,
                      int checkIns, Integer lastEnergy, List<String> foci,
                      List<Session> today, List<Session> upcomingToday, List<Session> tomorrow,
                      int mealCount, int kcalEaten, int kcalTarget, int proteinEaten, int proteinTarget,
                      List<LocalTime> calendarAhead, LocalTime bedtimeTarget, List<LifeFact> lastValues) {}

    /** One "Boop látja" chip: {@code value} is the headline, {@code sub} the small line (may be null). */
    public record DayChip(String key, String label, String value, String sub) {}

    public Day read(UUID owner, LocalDate date) {
        return read(owner, date, ownerToday.now());
    }

    /** {@code now} decides only what is still ahead on {@code date} (sessions, calendar). */
    public Day read(UUID owner, LocalDate date, Instant now) {
        LocalDateTime localNow = LocalDateTime.ofInstant(now, ownerToday.zone());
        LocalTime nowTime = localNow.toLocalDate().equals(date) ? localNow.toLocalTime() : null;
        boolean past = localNow.toLocalDate().isAfter(date);
        List<LifeFact> facts = lifeContext.facts(owner, READ, date.minusDays(LAST_VALUE_MAX_DAYS), date);

        List<Session> today = sessions(owner, date);
        List<Session> upcoming = past ? List.of() : today.stream()
            .filter(s -> s.time() == null || nowTime == null || s.time().isAfter(nowTime)).toList();
        List<LifeFact> checkIns = on(facts, FactType.CHECK_IN, date).toList();
        FuelDayResponse fuel = fuelDays.getDay(owner, date);
        MacroSet targets = fuel.getTargets();

        return new Day(owner, date, nowTime, slept(facts, date), slept(facts, date.minusDays(1)),
            whole(on(facts, FactType.DAILY_METRIC, date), Measure.RESTING_HR), usual(facts, date, Measure.RESTING_HR),
            whole(on(facts, FactType.DAILY_METRIC, date), Measure.HRV_MS), usual(facts, date, Measure.HRV_MS),
            checkIns.size(), checkIns.isEmpty() ? null : whole(Stream.of(checkIns.getLast()), Measure.ENERGY),
            on(facts, FactType.INTENTION, date).map(LifeFact::headline).filter(h -> h.startsWith(IntentionFactReader.FOCUS))
                .map(h -> h.substring(IntentionFactReader.FOCUS.length())).toList(),
            today, upcoming, sessions(owner, date.plusDays(1)),
            (int) on(facts, FactType.MEAL, date).count(), sum(facts, date, Measure.KCAL),
            DayFigures.roundOrZero(targets == null ? null : targets.getKcal()),
            sum(facts, date, Measure.PROTEIN_G), DayFigures.roundOrZero(targets == null ? null : targets.getP()),
            past ? List.of() : ahead(facts, date, nowTime),
            sleepAnchor.resolve(owner).bed(), lastValues(facts, date));
    }

    /**
     * The block after the conversation's stable prompt: what is worked out for today, then the shared context, then the
     * answer rule. {@code open} says which sensitive parts of his own words this conversation opened.
     */
    public String render(Day d, OpenAreas open) {
        return "\n\n" + workedOut(d) + "\n" + lifeContext.assemble(d.owner(), PROFILE, d.date(),
            ownWords(open)).text() + "\n" + RULE;
    }

    /** His measurements are always his to ask about; the rest only as far as this conversation opened it. */
    static UnaryOperator<String> ownWords(OpenAreas open) {
        return text -> SensitivityGate.note(SensitivityGate.measurements(open), text);
    }

    private static String workedOut(Day d) {
        List<String> lines = new ArrayList<>();
        lines.add(HEADER + " " + d.date() + " (" + d.date().getDayOfWeek().getDisplayName(TextStyle.FULL, HU) + ")"
            + (d.nowTime() == null ? "" : ", most " + DayFigures.hhmm(d.nowTime()))
            + ". Az app mai adatai eddig a percig, friss állapot.");
        if (d.sleptMin() != null) {
            lines.add("Az éjjel: " + hoursMinutes(d.sleptMin())
                + (d.sleptBeforeMin() == null ? "" : "; előző éjjel " + hoursMinutes(d.sleptBeforeMin())));
        }
        String watch = Stream.of(
                d.hrvMs() == null ? null : "HRV " + d.hrvMs() + " ms" + DayFigures.usualSuffix(d.hrvUsual()),
                d.restingHr() == null ? null
                    : "nyugalmi pulzus " + d.restingHr() + DayFigures.usualSuffix(d.restingUsual()))
            .filter(Objects::nonNull).collect(Collectors.joining("; "));
        if (!watch.isEmpty()) {
            lines.add("Az óra szerint ma: " + watch);
        }
        if (d.checkIns() > 0) {
            lines.add("Kitöltések ma: " + d.checkIns() + " kitöltés"
                + (d.lastEnergy() == null ? "" : ", a legutóbbi szerint energia " + d.lastEnergy()));
        }
        if (d.mealCount() > 0) {
            lines.add("Étkezés eddig: " + d.mealCount() + " étkezés, " + DayFigures.grouped(d.kcalEaten()) + " kcal"
                + target(d.kcalTarget(), "kcal") + ", fehérje " + d.proteinEaten() + " g"
                + target(d.proteinTarget(), "g"));
        }
        lines.add("Edzés ma: " + sessions(d.today()) + ". Holnap: " + sessions(d.tomorrow()));
        if (!d.calendarAhead().isEmpty()) {
            lines.add("Naptár: még " + d.calendarAhead().size() + " esemény, következő "
                + DayFigures.hhmm(d.calendarAhead().getFirst()));
        }
        if (d.bedtimeTarget() != null) {
            lines.add("Lefekvési cél: " + DayFigures.hhmm(d.bedtimeTarget()));
        }
        if (!d.lastValues().isEmpty()) {
            lines.add("Utoljára: " + d.lastValues().stream().map(f -> f.day() + ": " + f.headline())
                .collect(Collectors.joining("; ")));
        }
        return String.join("\n", lines);
    }

    private static String target(int value, String unit) {
        return value <= 0 ? "" : " (cél " + DayFigures.grouped(value) + " " + unit + ")";
    }

    private static String sessions(List<Session> sessions) {
        return sessions.isEmpty() ? NO_SESSION : sessions.stream()
            .map(s -> s.label() + (s.detail() == null || s.detail().isBlank() ? "" : " (" + s.detail() + ")")
                + (s.time() == null ? "" : " " + DayFigures.hhmm(s.time()))
                + (s.minutes() == null ? "" : ", " + s.minutes() + " perc"))
            .collect(Collectors.joining("; "));
    }

    /** The strip over the message field: the same values the block tells, in a fixed order; no data, no chip. */
    public List<DayChip> chips(Day d) {
        List<DayChip> out = new ArrayList<>();
        if (d.sleptMin() != null) {
            out.add(new DayChip("sleep", "Alvás", hoursMinutes(d.sleptMin()),
                d.sleptBeforeMin() == null ? null : "előző éjjel " + hoursMinutes(d.sleptBeforeMin())));
        }
        if (d.hrvMs() != null) {
            out.add(new DayChip("hrv", "HRV", Integer.toString(d.hrvMs()),
                d.hrvUsual() == null ? null : "szokott " + Math.round(d.hrvUsual())));
        }
        if (!d.today().isEmpty()) {
            Session s = d.upcomingToday().isEmpty() ? d.today().getFirst() : d.upcomingToday().getFirst();
            out.add(new DayChip("session", s.label(), s.time() == null ? "ma" : DayFigures.hhmm(s.time()),
                s.minutes() == null ? null : s.minutes() + " perc"));
        }
        if (d.checkIns() > 0) {
            out.add(new DayChip("checkins", "Kitöltés", d.checkIns() + " kitöltés",
                d.lastEnergy() == null ? null : "energia " + d.lastEnergy()));
        }
        if (d.mealCount() > 0 || d.kcalTarget() > 0) {
            out.add(new DayChip("fuel", "Étkezés", DayFigures.grouped(d.kcalEaten()) + " kcal",
                d.kcalTarget() > 0 ? "cél " + DayFigures.grouped(d.kcalTarget()) : null));
        }
        if (!d.foci().isEmpty()) {
            out.add(new DayChip("goal", "A nap célja", d.foci().getFirst(), null));
        }
        if (!d.calendarAhead().isEmpty()) {
            out.add(new DayChip("calendar", "Naptár", "még " + d.calendarAhead().size() + " esemény",
                "következő " + DayFigures.hhmm(d.calendarAhead().getFirst())));
        }
        return List.copyOf(out);
    }

    /**
     * Deterministic templates (spec §7.6): HRV at least 5 % below the 14-day usual or a shorter night than the one before → why
     * tired; a session still ahead today → food before it + focus; a session tomorrow → timing for
     * tomorrow; nothing of these → how the day goes. Max {@value #MAX_QUESTIONS}, in that priority.
     */
    public List<String> questions(Day d) {
        List<String> out = new ArrayList<>();
        boolean lowHrv = d.hrvMs() != null && d.hrvUsual() != null && d.hrvMs() <= d.hrvUsual() * LOW_HRV_RATIO;
        boolean shorterNight = d.sleptMin() != null && d.sleptBeforeMin() != null
            && d.sleptMin() < d.sleptBeforeMin();
        if (lowHrv || shorterNight) {
            out.add(Q_TIRED);
        }
        if (!d.upcomingToday().isEmpty()) {
            String noun = d.upcomingToday().getFirst().noun();
            out.add("Mennyit egyek " + article(noun) + " " + noun + " előtt?");
            out.add(Q_FOCUS);
        }
        if (!d.tomorrow().isEmpty()) {
            out.add(Q_TOMORROW);
        }
        if (out.isEmpty()) {
            out.add(Q_DEFAULT);
        }
        return List.copyOf(out.subList(0, Math.min(MAX_QUESTIONS, out.size())));
    }

    // ------------------------------------------------------------------ reads

    private static Stream<LifeFact> on(List<LifeFact> facts, FactType type, LocalDate day) {
        return facts.stream().filter(f -> f.type() == type && f.day().equals(day));
    }

    /** The night before {@code day} in minutes; null when it was not measured. */
    private static Integer slept(List<LifeFact> facts, LocalDate day) {
        return on(facts, FactType.SLEEP, day).map(f -> f.measures().get(Measure.SLEEP_H)).filter(Objects::nonNull)
            .map(h -> (int) Math.round(h * MINUTES_PER_HOUR)).findFirst().orElse(null);
    }

    private static Integer whole(Stream<LifeFact> facts, Measure measure) {
        return facts.map(f -> f.measures().get(measure)).filter(Objects::nonNull)
            .map(v -> (int) Math.round(v)).findFirst()
            .orElse(null);
    }

    /** The mean of the days before {@code date} in the window; null without one. */
    private static Double usual(List<LifeFact> facts, LocalDate date, Measure measure) {
        OptionalDouble mean = facts.stream()
            .filter(f -> f.type() == FactType.DAILY_METRIC && f.day().isBefore(date))
            .map(f -> f.measures().get(measure)).filter(Objects::nonNull).mapToLong(Math::round).average();
        return mean.isPresent() ? mean.getAsDouble() : null;
    }

    private static int sum(List<LifeFact> facts, LocalDate date, Measure measure) {
        return (int) Math.round(on(facts, FactType.MEAL, date).map(f -> f.measures().get(measure))
            .filter(Objects::nonNull).mapToDouble(Double::doubleValue).sum());
    }

    /** The timed events not over at {@code nowTime} (the whole day's when it is not today). */
    private static List<LocalTime> ahead(List<LifeFact> facts, LocalDate date, LocalTime nowTime) {
        return on(facts, FactType.CALENDAR_EVENT, date).filter(f -> f.at() != null)
            .filter(f -> nowTime == null || minuteOfDay(f.at()) + minutes(f) > minuteOfDay(nowTime))
            .map(LifeFact::at).sorted().toList();
    }

    private static int minutes(LifeFact f) {
        return f.measures().getOrDefault(Measure.DURATION_MIN, 0.0).intValue();
    }

    /** Counted in minutes, not as a clock time: an event over midnight must not end „before” it began. */
    private static int minuteOfDay(LocalTime time) {
        return time.getHour() * MINUTES_PER_HOUR + time.getMinute();
    }

    /** The last night, weight, meal and check-in, when the days the shared context shows have none. */
    private static List<LifeFact> lastValues(List<LifeFact> facts, LocalDate date) {
        LocalDate shownFrom = date.plusDays(PROFILE.firstDay().orElse(0));
        return LAST_VALUES.stream()
            .filter(type -> facts.stream().noneMatch(f -> f.type() == type && !f.day().isBefore(shownFrom)))
            .flatMap(type -> facts.stream().filter(f -> f.type() == type).reduce((a, b) -> b).stream()).toList();
    }

    /**
     * The day's sessions by time: the planned gym session (non-empty template day; at the time the owner
     * moved it to in Boop, else the schedule's), the unskipped weekly sport slots and the dated one-off
     * sport events (a match / competition included), and the running block's runs of the day.
     */
    private List<Session> sessions(UUID owner, LocalDate date) {
        int dow = date.getDayOfWeek().getValue() - 1; // 0=Hét..6=Vas (schedule-slot convention)
        List<Session> out = new ArrayList<>();
        // The effective plan (B7 K3): a moved session on its new day at its plan day's slot time; the ledger's time
        // shift wins over the Boop one-day override; minutes follow a shorten — the brief's own helper.
        effectivePlan.plannedSession(owner, date).ifPresent(p -> {
            SessionTimeOverrideSource overrides = sessionTimeOverrides.getIfAvailable();
            LocalTime time = p.time(overrides == null ? Optional.empty() : overrides.movedTime(owner, date));
            out.add(new Session("Edzés", "edzés", time, p.minutes(), p.label()));
        });
        for (SportScheduleSlotResponse s : sportService.getSchedule(owner)) {
            if (s.getDayOfWeek() == null || s.getDayOfWeek() != dow
                || sportSlotSkips.isSkipped(owner, dow, s.getTime(), date)) {
                continue;
            }
            String label = sportLabel(s.getSport(), s.getKind() == null ? null : s.getKind().getValue());
            out.add(new Session(label, noun(label), s.getTime() == null ? null : LocalTime.parse(s.getTime()),
                s.getDurationMin(), null));
        }
        for (SportEventResponse e : sportService.listEvents(owner, date, date)) {
            String label = sportLabel(e.getSport(), e.getKind() == null ? null : e.getKind().getValue());
            out.add(new Session(label, noun(label), e.getTime() == null ? null : LocalTime.parse(e.getTime()),
                e.getDurationMin(), null));
        }
        // the running block's prescribed runs; it gives them no length, so no minutes are told
        workoutWindows.plannedRunsOn(owner, date)
            .forEach(r -> out.add(new Session("Futás", "futás", r.time(), null, r.label())));
        out.sort(Comparator.comparing(Session::time, Comparator.nullsLast(Comparator.naturalOrder())));
        return List.copyOf(out);
    }

    // ------------------------------------------------------------------ words

    /** volleyball → "Röpi" / "Röpimeccs"; cross / trx → "Cross edzés" / "TRX meccs". */
    private static String sportLabel(String sport, String kind) {
        boolean match = "match".equals(kind);
        return switch (sport == null ? "" : sport) {
            case "volleyball" -> match ? "Röpimeccs" : "Röpi";
            case "cross" -> match ? "Cross meccs" : "Cross edzés";
            case "trx" -> match ? "TRX meccs" : "TRX edzés";
            case "skiing" -> match ? "Síverseny" : "Síelés";
            default -> match ? "Meccs" : "Sport";
        };
    }

    /** The label as a noun inside a sentence: "Röpi" → "röpi", an acronym stays ("TRX edzés"). */
    private static String noun(String label) {
        return label.length() > 1 && Character.isLowerCase(label.charAt(1))
            ? Character.toLowerCase(label.charAt(0)) + label.substring(1) : label;
    }

    /** Hungarian definite article: "az" before a vowel, else "a". */
    private static String article(String noun) {
        return !noun.isEmpty() && "aáeéiíoóöőuúüű".indexOf(Character.toLowerCase(noun.charAt(0))) >= 0 ? "az" : "a";
    }

    /** 370 → "6ó 10p"; 420 → "7ó"; 45 → "45p". */
    private static String hoursMinutes(int minutes) {
        int h = minutes / MINUTES_PER_HOUR;
        int m = minutes % MINUTES_PER_HOUR;
        if (h == 0) {
            return m + "p";
        }
        return m == 0 ? h + "ó" : h + "ó " + m + "p";
    }
}
