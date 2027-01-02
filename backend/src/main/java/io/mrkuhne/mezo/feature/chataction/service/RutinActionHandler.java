package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.SeasonDraft;
import io.mrkuhne.mezo.api.dto.SeasonNumbers;
import io.mrkuhne.mezo.api.dto.SeasonPreview;
import io.mrkuhne.mezo.api.dto.SeasonResponse;
import io.mrkuhne.mezo.api.dto.SeasonRutin;
import io.mrkuhne.mezo.api.dto.SeasonRutinGymTime;
import io.mrkuhne.mezo.api.dto.SeasonSleepAnchor;
import io.mrkuhne.mezo.api.dto.WeightLogResponse;
import io.mrkuhne.mezo.feature.biometrics.weight.service.WeightLogService;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.season.service.SeasonApiService;
import io.mrkuhne.mezo.feature.train.service.Rounds;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.DayOfWeek;
import java.time.Duration;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.temporal.TemporalAdjusters;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;

/**
 * A Rutin talked through (mezo-r36n9.414): {@code {editing?, seasonId?, goalKind, startKg, targetWeightKg?, weeks,
 * startDate, gymDays, sportDays, kcal, sleepMinutes?, guess?, draft}}. {@code draft} is the season contract's own shape.
 * The card only hands it over: the phone puts it into the guided flow, where he goes through and accepts it. Nothing is
 * ever written from here.
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class RutinActionHandler implements ChatActionHandler {

    private static final int MIN_WEEKS = 4;
    private static final int MAX_WEEKS = 8;
    private static final String DEFAULT_GYM_TIME = "17:00";
    /** Above this weekly loss (% of body weight) a cut also costs muscle: no card, whatever he asks for. */
    private static final double MAX_CUT_PCT = 1.0;
    /** The guided flow's middle pace per goal, % of body weight a week. */
    private static final Map<String, Double> PACE = Map.of("cut", -0.5, "lean_bulk", 0.15, "bulk", 0.4);
    private static final Map<String, String> TRAJECTORY = Map.of("cut", "cut", "maintain", "maintain",
        "lean_bulk", "bulk", "bulk", "bulk");
    private static final TypeReference<LinkedHashMap<String, Object>> MAP = new TypeReference<>() {
    };

    private final SeasonApiService seasons;
    private final WeightLogService weights;
    private final OwnerToday today;
    private final ObjectMapper objectMapper;

    @Override
    public String type() {
        return "rutin";
    }

    @Override
    public Duration validFor() {
        return PlanDraft.VALID_FOR;
    }

    @Override
    public boolean keepsPrevious() {
        return true;
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = PlanDraft.merged(input);
        Optional<SeasonResponse> running = seasons.list(owner).stream()
            .filter(s -> s.getStatus() == SeasonResponse.StatusEnum.ACTIVE).findFirst();
        Map<String, Object> previous = PlanDraft.previous(input);
        SeasonDraft d = previous.get("draft") != null
            && java.util.Objects.equals(previous.get("seasonId"), running.map(s -> s.getId().toString()).orElse(null))
            ? objectMapper.convertValue(previous.get("draft"), SeasonDraft.class) // a correction: the rest stays
            : running.map(s -> objectMapper.convertValue(s.getDraft(), SeasonDraft.class)) // his own draft stays to compare with
                .orElseGet(() -> seasons.firstDraft(owner));
        SeasonRutin r = d.getRutin() == null ? new SeasonRutin() : d.getRutin();
        d.setRutin(r);

        SeasonDraft origin = running.map(SeasonResponse::getDraft).orElse(null);
        String before = goalKind(origin != null ? origin : d);
        String goal = in.has("goalKind") ? in.text("goalKind") : before;
        if (!TRAJECTORY.containsKey(goal)) {
            throw ChatActionErrors.field("goalKind");
        }
        Integer weeks = weeks(new ActionPayload(input),
            running.map(s -> Boolean.TRUE.equals(s.getBlockAlternates())).orElse(false));
        if (weeks != null || origin == null && previous.isEmpty()) {
            d.setWeeks(weeks != null ? weeks : MAX_WEEKS);
        }
        double start = latestKg(owner);
        boolean saidNow = input.get("targetWeightKg") != null;
        boolean own = saidNow || Boolean.TRUE.equals(previous.get("ownTarget"));
        BigDecimal asked = own ? in.decimal("targetWeightKg") : null;
        // Changing only the days of a running Rutin leaves its goal alone, however far along he is with it.
        boolean sameGoal = origin != null && goal.equals(before) && d.getWeeks().equals(origin.getWeeks())
            && (asked == null || origin.getTargetWeightKg() != null && asked.compareTo(origin.getTargetWeightKg()) == 0);
        int left = origin == null ? d.getWeeks() : weeksLeft(d);
        Double target;
        boolean ownPace = origin != null && goal.equals(before) && asked == null && origin.getTargetWeightKg() == null;
        if (sameGoal || ownPace) { // a Rutin with a pace instead of a target keeps that pace, however long it gets
            target = origin.getTargetWeightKg() != null ? origin.getTargetWeightKg().doubleValue() : byPace(origin, goal, start, left);
            d.setTargetWeightKg(origin.getTargetWeightKg());
            d.setRatePctPerWeek(origin.getRatePctPerWeek());
            d.setKgPerWeek(origin.getKgPerWeek());
        } else {
            target = target(asked != null ? asked
                : origin != null && goal.equals(before) ? origin.getTargetWeightKg() : null, saidNow, goal, start, left);
            d.setTargetWeightKg(target == null ? null : BigDecimal.valueOf(target));
            d.setRatePctPerWeek(null);
            d.setKgPerWeek(null);
        }
        r.setGoalKind(SeasonRutin.GoalKindEnum.fromValue(goal));
        d.setTrajectory(SeasonDraft.TrajectoryEnum.fromValue(TRAJECTORY.get(goal)));
        if (!sameGoal && "cut".equals(goal) && target != null && (start - target) / start * 100 / left > MAX_CUT_PCT) {
            throw ChatActionErrors.stale("CHAT_ACTION_PACE_UNSAFE");
        }
        if (running.isEmpty()) {
            d.setTitle("Rutin");
            if (in.has("startToday") || previous.isEmpty() || d.getStartDate().isBefore(today.today())) {
                d.setStartDate(Boolean.parseBoolean(in.text("startToday")) ? today.today()
                    : today.today().with(TemporalAdjusters.next(DayOfWeek.MONDAY)));
            }
        }
        days(in, d, r);
        sleep(in, d, r);

        SeasonPreview preview = running.isPresent() ? seasons.preview(owner, running.get().getId(), d)
            : seasons.previewDraft(owner, d);
        if (!sameGoal && "cut".equals(goal) && preview.getWarnings().stream().anyMatch(w -> "rate".equals(w.getKey()))) {
            throw ChatActionErrors.stale("CHAT_ACTION_PACE_UNSAFE");
        }
        SeasonNumbers n = preview.getAfter();
        return PlanDraft.marked(input, ActionPayload.of(
            "editing", running.isPresent() ? Boolean.TRUE : null,
            "seasonId", running.map(s -> s.getId().toString()).orElse(null),
            "goalKind", goal,
            "startKg", start,
            "targetWeightKg", target,
            "ownTarget", own && !sameGoal ? Boolean.TRUE : null,
            "weeks", d.getWeeks(),
            "startDate", d.getStartDate().toString(),
            "gymDays", d.getGymDays().stream().sorted().toList(),
            "sportDays", d.getSport().stream().map(s -> s.getDayOfWeek()).distinct().sorted().toList(),
            "kcal", n == null ? null : n.getWeekKcal() != null ? Math.round(n.getWeekKcal() / 7f) : n.getTrainDayKcal(),
            "sleepMinutes", r.getSleepMinutes() != null ? r.getSleepMinutes() : n == null ? null : n.getSleepNeedMin(),
            "ownSleep", in.has("ownSleep") || in.has("sleepHours") ? Boolean.TRUE : null,
            "guess", HabitActionHandler.cut(in.text("guess"), 200),
            "draft", objectMapper.convertValue(d, MAP)),
            "goalKind", "targetWeightKg", "weeks", "startDate", "gymDays", "kcal", "sleepMinutes");
    }

    /** The length he asked for; a running block that alternates two weeks takes full rounds only (mezo-r36n9.593). */
    private static Integer weeks(ActionPayload asked, boolean alternates) {
        if (!alternates) {
            return asked.integer("weeks", MIN_WEEKS, MAX_WEEKS);
        }
        Integer weeks = asked.integer("weeks", 1, 52);
        if (weeks != null && !Rounds.allowed(weeks)) {
            throw ChatActionErrors.stale("CHAT_ACTION_WEEKS_ROUNDS");
        }
        return weeks;
    }

    private static String goalKind(SeasonDraft d) {
        if (d.getRutin() != null && d.getRutin().getGoalKind() != null) {
            return d.getRutin().getGoalKind().getValue();
        }
        return switch (d.getTrajectory()) {
            case CUT -> "cut";
            case BULK -> "lean_bulk";
            case MAINTAIN -> "maintain";
        };
    }

    private double latestKg(UUID owner) {
        return weights.list(owner).stream().max(Comparator.comparing(WeightLogResponse::getDate))
            .map(w -> w.getValue().doubleValue())
            .orElseThrow(() -> ChatActionErrors.stale("CHAT_ACTION_NEEDS_WEIGHT"));
    }

    /** The asked target when it lies in the goal's direction, else the guided flow's middle pace; none when he maintains. */
    private static Double target(BigDecimal asked, boolean saidNow, String goal, double start, int weeks) {
        if ("maintain".equals(goal)) {
            return null;
        }
        if (asked != null && ("cut".equals(goal) ? asked.doubleValue() < start : asked.doubleValue() > start)) {
            return rounded(asked.doubleValue());
        }
        if (saidNow) {
            throw ChatActionErrors.field("targetWeightKg");
        }
        return rounded(start * (1 + PACE.get(goal) * weeks / 100));
    }

    /** Where a Rutin's own pace leads by its end; only shown, the draft keeps the pace. */
    private static Double byPace(SeasonDraft d, String goal, double start, int weeks) {
        double week = d.getKgPerWeek() != null ? Math.abs(d.getKgPerWeek().doubleValue())
            : d.getRatePctPerWeek() != null ? start * Math.abs(d.getRatePctPerWeek().doubleValue()) / 100 : 0;
        return week == 0 || "maintain".equals(goal) ? null : rounded(start + ("cut".equals(goal) ? -week : week) * weeks);
    }

    /** The whole weeks a running Rutin still has, at least one. */
    private int weeksLeft(SeasonDraft d) {
        long gone = Math.max(0, java.time.temporal.ChronoUnit.WEEKS.between(d.getStartDate(), today.today()));
        return (int) Math.max(1, d.getWeeks() - gone);
    }

    private static double rounded(double kg) {
        return BigDecimal.valueOf(kg).setScale(1, RoundingMode.HALF_UP).doubleValue();
    }

    private static void days(ActionPayload in, SeasonDraft d, SeasonRutin r) {
        Set<Integer> asked = MenuActionHandler.weekdays(in.raw().get("gymWeekdays"));
        LocalTime time = in.time("gymTime");
        if (!asked.isEmpty()) {
            d.setGymDays(new ArrayList<>(asked.stream().map(x -> x - 1).toList()));
        }
        if (asked.isEmpty() && time == null) {
            return;
        }
        String clock = time != null ? time.toString().substring(0, 5) : d.getGymTime() != null ? d.getGymTime() : DEFAULT_GYM_TIME;
        Map<Integer, String> own = new LinkedHashMap<>();
        if (time == null && r.getGymTimes() != null) {
            r.getGymTimes().forEach(g -> own.put(g.getDayOfWeek(), g.getTime()));
        }
        d.setGymTime(clock);
        r.setGymTimes(new ArrayList<>(d.getGymDays().stream().map(day -> {
            SeasonRutinGymTime g = new SeasonRutinGymTime();
            g.setDayOfWeek(day);
            g.setTime(own.getOrDefault(day, clock));
            return g;
        }).toList()));
    }

    private static void sleep(ActionPayload in, SeasonDraft d, SeasonRutin r) {
        BigDecimal hours = in.decimal("sleepHours");
        if (hours != null) {
            int minutes = hours.multiply(BigDecimal.valueOf(60)).setScale(0, RoundingMode.HALF_UP).intValue();
            if (minutes < 300 || minutes > 600) {
                throw ChatActionErrors.field("sleepHours");
            }
            r.setSleepMinutes(minutes);
        }
        LocalTime wake = in.time("wakeTime");
        if (wake != null) {
            SeasonSleepAnchor a = new SeasonSleepAnchor();
            a.setAnchor(SeasonSleepAnchor.AnchorEnum.WAKE);
            a.setTime(wake.toString().substring(0, 5));
            d.setSleepAnchor(a);
        }
    }

    /** The guided flow writes the Rutin, not the card. */
    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        return Map.of();
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        // nothing was written
    }

    @Override
    public String line(Map<String, Object> payload) {
        return (payload.get("editing") == null ? "új Rutin vázlata" : "a futó Rutin módosítása") + " (a végigvezetőbe kerül, "
            + "ott fogadja el): cél " + payload.get("goalKind") + ", " + payload.get("startKg") + " kg"
            + (payload.get("targetWeightKg") == null ? "" : " → " + payload.get("targetWeightKg") + " kg") + ", "
            + payload.get("weeks") + " hét " + payload.get("startDate") + " naptól, heti "
            + ((List<?>) payload.get("gymDays")).size() + " edzés, napi kb. " + payload.get("kcal") + " kcal"
            + (payload.get("guess") == null ? "" : "; feltételezés: " + payload.get("guess"));
    }

    @Override
    public String slot(Map<String, Object> payload) {
        return "rutin";
    }
}
