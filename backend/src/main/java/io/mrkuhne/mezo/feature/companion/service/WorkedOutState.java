package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.api.dto.FuelDayResponse;
import io.mrkuhne.mezo.api.dto.GymScheduleSlotResponse;
import io.mrkuhne.mezo.api.dto.HabitSummaryResponse;
import io.mrkuhne.mezo.api.dto.MacroSet;
import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.tools.FuelModeText;
import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import io.mrkuhne.mezo.feature.companion.tools.TrainTools;
import io.mrkuhne.mezo.feature.habit.service.HabitService;
import io.mrkuhne.mezo.feature.lifelog.context.ContextProfile;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.service.LifeContext;
import io.mrkuhne.mezo.feature.meal.service.FuelDayService;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.RunningBlockRepository;
import io.mrkuhne.mezo.feature.train.service.BlockDays;
import io.mrkuhne.mezo.feature.train.service.BlockDaysReader;
import io.mrkuhne.mezo.feature.train.service.EffectivePlanService;
import io.mrkuhne.mezo.feature.train.service.GymScheduleService;
import io.mrkuhne.mezo.feature.train.service.PlannedSkipService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.ArrayList;
import java.util.Collections;
import java.util.EnumSet;
import java.util.List;
import java.util.Objects;
import java.util.Optional;
import java.util.TreeMap;
import java.util.UUID;
import java.util.function.Predicate;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * What no single log says: how the day stands against its plan and its targets, how the days behind add up, and what is
 * not there yet. The logs themselves come from {@link LifeContext}; a line here is only for something the model would
 * have to work out, and got wrong when it had to. A line of a kind the profile leaves out is left out too.
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
class WorkedOutState {

    /** dayOfWeek 0=Hétfő..6=Vasárnap (GymScheduleSlotEntity convention). */
    private static final List<String> HU_DAYS = List.of("H", "K", "Sze", "Cs", "P", "Szo", "V");
    private static final Pattern SPLIT_PER_WEEK = Pattern.compile("(?<![\\d–-])(\\d+)×/hét");
    private static final String PLAN = "Terv: ";
    private static final String UNKNOWN_NIGHT =
        "[Regeneráció] a ma reggel véget ért éjszaka alvása nem ismert (a korábbi napoknál álló alvás nem az)";
    private static final Predicate<LifeFact> IS_GYM = f -> f.type() == FactType.GYM;
    /** A run logged on the phone is a sport session: it counts as a run, not as sport (mezo-r36n9.493). */
    private static final Predicate<LifeFact> IS_RUN = f -> f.type() == FactType.RUN
        || f.type() == FactType.SPORT && TrainTools.SPORT_RUNNING.equals(f.kind());
    private static final Predicate<LifeFact> IS_SPORT = IS_GYM.or(IS_RUN).negate();

    private final LifeContext lifeContext;
    private final MesocycleRepository mesocycles;
    private final BlockDaysReader blockDays;
    private final GymScheduleService gymSchedule;
    private final EffectivePlanService effectivePlan;
    private final RunningBlockRepository runningBlocks;
    private final FuelDayService fuelDays;
    private final PlannedSkipService plannedSkips;
    private final ObjectProvider<HabitService> habits;
    private final PeopleSnapshotBlock people;
    private final CompanionProperties properties;

    /** One line per area, each ending its own line. */
    String lines(UUID user, ContextProfile profile, LocalDate day, OpenAreas areas) {
        List<String> lines = new ArrayList<>();
        if (profile.shows(FactType.GYM)) {
            lines.add(training(user, day));
        }
        if (profile.shows(FactType.HABIT)) {
            practice(user).ifPresent(lines::add);
        }
        if (profile.shows(FactType.MENTION) && !OpenAreas.NONE.equals(areas)) {
            lines.add(people.render(user, day, areas));
        }
        if (profile.shows(FactType.MEAL)) {
            lines.add(fuel(user, day));
        }
        if (profile.shows(FactType.CHECK_IN)
            && lifeContext.facts(user, EnumSet.of(FactType.CHECK_IN), day, day).isEmpty()) {
            lines.add("[Regeneráció] check-in: MA MÉG NINCS");
        }
        if (profile.shows(FactType.SLEEP) && onlyEarlierNights(user, day)) {
            lines.add(UNKNOWN_NIGHT);
        }
        return lines.stream().filter(line -> !line.isBlank()).map(line -> line + "\n").collect(Collectors.joining());
    }

    /** The last known night was told as the one just gone. */
    private boolean onlyEarlierNights(UUID user, LocalDate day) {
        List<LifeFact> nights = lifeContext.facts(user, EnumSet.of(FactType.SLEEP),
            day.minusDays(properties.snapshot().digestDays()), day);
        return !nights.isEmpty() && nights.stream().noneMatch(night -> day.equals(night.day()));
    }

    /** „Utoljára: …” for what the shown days have none of; "" when they have all, or there is nothing recent. */
    String lastValues(UUID user, ContextProfile profile, LocalDate day) {
        List<LifeFact> values = LastValues.of(lifeContext.facts(user, EnumSet.copyOf(LastValues.TYPES),
            day.minusDays(LastValues.MAX_DAYS), day), profile, day);
        return values.isEmpty() ? "" : LastValues.line(values) + "\n";
    }

    // ------------------------------------------------------------------ training

    /**
     * Done against planned (mezo-xrhd): the plan alone was read as history. The window behind is said to be rolling
     * (mezo-f1x1), and the plan's number stands beside the CALENDAR week, or it was told as „3 az 5-ből a héten”.
     */
    private String training(UUID user, LocalDate day) {
        LocalDate from = day.minusDays(properties.snapshot().digestDays() - 1L);
        LocalDate monday = day.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        // COUNT is on a finished session only: an exercise that did not feel good is no workout
        List<LifeFact> moved = lifeContext.facts(user, EnumSet.of(FactType.GYM, FactType.SPORT, FactType.RUN),
                monday.isBefore(from) ? monday : from, day).stream()
            .filter(f -> f.measures().containsKey(Measure.COUNT)).toList();
        Predicate<LifeFact> today = f -> day.equals(f.day());
        Predicate<LifeFact> window = f -> !f.day().isBefore(from);

        List<String> parts = new ArrayList<>();
        parts.add("Ma eddig naplózva: gym: "
            + (count(moved, today.and(IS_GYM)) > 0 ? "elvégezve" : "nincs elvégzett edzés"));
        parts.add("sport: " + count(moved, today.and(IS_SPORT)) + " alkalom");
        parts.add("futás: " + count(moved, today.and(IS_RUN)) + " alkalom");
        parts.add("elmúlt " + properties.snapshot().digestDays() + " nap (gördülő ablak, " + from + " – " + day
            + ", nem a naptári hét): " + count(moved, window.and(IS_GYM)) + " gym-edzés, "
            + count(moved, window.and(IS_SPORT)) + " sportalkalom, " + count(moved, window.and(IS_RUN)) + " futás");
        todaysRun(moved, day).ifPresent(parts::add);
        weeklyGymPlan(user, day).ifPresent(planned -> parts.add("gym ezen a naptári héten (hétfőtől): "
            + count(moved, IS_GYM.and(f -> !f.day().isBefore(monday)))
            + " elvégzett edzés (a futás és a sport nem ide számít), a terv heti " + planned + " alkalom"));
        if (!effectivePlan.plannedSessions(user, day, day).containsKey(day)) {
            parts.add("mára nincs gym-edzés a tervben" + usualTime(user, day));
        }
        if (runningBlocks.findByCreatedByAndStatusAndDeletedFalse(user, "active").isEmpty()) {
            parts.add("futásra nincs heti terv");
        }
        restOfWeek(user, day).ifPresent(parts::add);
        return "[Edzés] " + String.join("; ", parts);
    }

    /** A day off the plan with his usual hour on it was told as an easy day while he was on his way to the gym. */
    private String usualTime(UUID user, LocalDate day) {
        String times = gymSchedule.getSchedule(user).stream()
            .filter(s -> s.getDayOfWeek() != null && s.getDayOfWeek() == day.getDayOfWeek().getValue() - 1)
            .map(GymScheduleSlotResponse::getTime).collect(Collectors.joining(", "));
        return times.isEmpty() ? "" : ", a szokásos edzésideje viszont ma is " + times + " (hogy edz-e, azt ő tudja)";
    }

    private static long count(List<LifeFact> facts, Predicate<LifeFact> which) {
        return facts.stream().filter(which).count();
    }

    /** Today's run against the earlier ones, stated: the model compared the minutes the wrong way round. */
    private Optional<String> todaysRun(List<LifeFact> moved, LocalDate day) {
        LocalDate from = day.minusDays(properties.snapshot().digestDays() - 1L);
        List<Integer> todays = runMinutes(moved, day::equals);
        List<Integer> earlier = runMinutes(moved, d -> d.isBefore(day) && !d.isBefore(from));
        if (todays.size() != 1 || earlier.isEmpty()) {
            return Optional.empty();
        }
        int now = todays.getFirst();
        int min = Collections.min(earlier);
        int max = Collections.max(earlier);
        String verdict = now > max ? "a mai mindegyiknél hosszabb"
            : now < min ? "a mai mindegyiknél rövidebb"
            : min == max ? "ugyanolyan hosszú" : "a mai a korábbiak között van";
        return Optional.of("a mai futás " + now + " perc, a korábbiak "
            + (min == max ? String.valueOf(min) : min + "–" + max) + " perc: " + verdict);
    }

    private static List<Integer> runMinutes(List<LifeFact> moved, Predicate<LocalDate> when) {
        return moved.stream().filter(IS_RUN.and(f -> when.test(f.day())))
            .map(f -> f.measures().get(Measure.DURATION_MIN)).filter(Objects::nonNull).map(Double::intValue).toList();
    }

    /**
     * The sessions a week his plan means: this week's own ones in a block that alternates two weeks, else the mesocycle's
     * own "N×/hét", else the gym days of the weekly schedule.
     */
    private Optional<Integer> weeklyGymPlan(UUID user, LocalDate day) {
        BlockDays block = blockDays.active(user);
        if (block.alternates()) {
            return Optional.of(block.trainingDaysOfWeek(day));
        }
        Optional<Integer> split = mesocycles.findByCreatedByAndStatusAndDeletedFalse(user, "active")
            .stream().findFirst().map(MesocycleEntity::getSplit)
            .map(SPLIT_PER_WEEK::matcher).filter(Matcher::find).map(m -> Integer.parseInt(m.group(1)));
        if (split.isPresent()) {
            return split;
        }
        int days = (int) gymSchedule.getSchedule(user).stream().map(GymScheduleSlotResponse::getDayOfWeek).distinct()
            .count();
        return days == 0 ? Optional.empty() : Optional.of(days);
    }

    /** What the plan still holds between tomorrow and Sunday; said when there is nothing, so none is invented. */
    private Optional<String> restOfWeek(UUID user, LocalDate day) {
        LocalDate sunday = day.with(TemporalAdjusters.nextOrSame(DayOfWeek.SUNDAY));
        if (!sunday.isAfter(day)) {
            return Optional.empty();
        }
        String planned = lifeContext.facts(user, EnumSet.of(FactType.PLANNED_SESSION, FactType.SPORT_EVENT),
                day.plusDays(1), sunday).stream()
            .collect(Collectors.groupingBy(LifeFact::day, TreeMap::new, Collectors.toList())).entrySet().stream()
            .map(e -> HU_DAYS.get(e.getKey().getDayOfWeek().getValue() - 1) + " " + e.getValue().stream()
                .map(WorkedOutState::plan).collect(Collectors.joining(" + ")))
            .collect(Collectors.joining("; "));
        return Optional.of("a hét hátralévő terve (holnaptól vasárnapig): "
            + (planned.isEmpty() ? "nincs rögzítve" : planned));
    }

    private static String plan(LifeFact fact) {
        String what = fact.headline().startsWith(PLAN) ? fact.headline().substring(PLAN.length()) : fact.headline();
        return (fact.at() == null ? "" : fact.at() + " ") + what;
    }

    // ------------------------------------------------------------------ habits

    /** {@code HabitService} has its own switch, so it is read through a provider; no line without it. */
    /** How the habit chain held in the last 30 days; empty while the habits are switched off. */
    Optional<String> practice(UUID user) {
        HabitService service = habits.getIfAvailable();
        HabitSummaryResponse chain = service == null ? null : service.summary(user);
        return chain == null ? Optional.empty()
            : Optional.of("[Napi gyakorlat] szokás-lánc: reggeli " + chain.getPerfectMorningDays30() + ", esti "
                + chain.getPerfectEveningDays30() + " tökéletes nap (30 nap)");
    }

    // ------------------------------------------------------------------ food

    private String fuel(UUID user, LocalDate day) {
        FuelDayResponse fuel = fuelDays.getDay(user, day);
        if (fuel.getFuelMode() == FuelDayResponse.FuelModeEnum.GUIDANCE) {
            // Kihagyás S3: a sick day has no calorie target to print, only what was eaten
            return "[Mai üzemanyag] " + FuelModeText.guidanceLine(fuel);
        }
        MacroSet eaten = fuel.getConsumed();
        MacroSet target = fuel.getTargets();
        return "[Mai üzemanyag] " + ToolText.num(eaten.getKcal()) + "/" + ToolText.num(target.getKcal())
            + " kcal, fehérje " + ToolText.num(eaten.getP()) + "/" + ToolText.num(target.getP())
            + " g, szénhidrát " + ToolText.num(eaten.getC()) + "/" + ToolText.num(target.getC())
            + " g, zsír " + ToolText.num(eaten.getF()) + "/" + ToolText.num(target.getF())
            + " g, víz " + ToolText.num(eaten.getWater()) + "/" + ToolText.num(target.getWater()) + " ml"
            + FuelModeText.suffix(fuel) + gap(eaten, target)
            + FuelModeText.skips(plannedSkips.mealSkipsOn(user, day));
    }

    /** The protein gap worked out here: the model called a snack enough with 200 g still missing (mezo-r36n9.573). */
    private static String gap(MacroSet eaten, MacroSet target) {
        if (eaten.getKcal() == null || eaten.getKcal().signum() == 0) {
            return "; ma még nincs étel beírva (ez a naplóról szól)";
        }
        if (eaten.getP() == null || target.getP() == null || target.getP().signum() <= 0
            || eaten.getP().compareTo(target.getP()) >= 0) {
            return "";
        }
        long share = Math.round(eaten.getP().doubleValue() * 100 / target.getP().doubleValue());
        return "; a fehérjecélnak eddig " + share + "%-a van beírva, még hiányzik "
            + ToolText.num(target.getP().subtract(eaten.getP())) + " g";
    }
}
