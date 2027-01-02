package io.mrkuhne.mezo.feature.companion.eval.area;

import io.mrkuhne.mezo.api.dto.DayCloseRequest;
import io.mrkuhne.mezo.api.dto.DayClosePlanGoal;
import io.mrkuhne.mezo.api.dto.DayDimension;
import io.mrkuhne.mezo.api.dto.DayEvaluationResponse;
import io.mrkuhne.mezo.api.dto.MealAiDraftItem;
import io.mrkuhne.mezo.api.dto.MealAiDraftResponse;
import io.mrkuhne.mezo.api.dto.MealCoachVerdict;
import io.mrkuhne.mezo.feature.biometrics.checkin.entity.CheckInEntity;
import io.mrkuhne.mezo.feature.biometrics.checkin.entity.CheckInSnapshotEntity;
import io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInRepository;
import io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInSnapshotRepository;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository;
import io.mrkuhne.mezo.feature.boop.config.BoopProperties;
import io.mrkuhne.mezo.feature.boop.port.BoopCapacityPort;
import io.mrkuhne.mezo.feature.boop.service.BoopDay;
import io.mrkuhne.mezo.feature.boop.service.BoopDayAssembler;
import io.mrkuhne.mezo.feature.boop.service.BoopScores;
import io.mrkuhne.mezo.feature.boop.service.BoopVerdictWriter;
import io.mrkuhne.mezo.feature.companion.eval.AreaCases;
import io.mrkuhne.mezo.feature.companion.eval.EvalCase;
import io.mrkuhne.mezo.feature.companion.service.DayReviewService;
import io.mrkuhne.mezo.feature.dayclose.service.DayCloseService;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.service.LifeContext;
import io.mrkuhne.mezo.feature.meal.entity.MealEntity;
import io.mrkuhne.mezo.feature.meal.entity.MealItemEntity;
import io.mrkuhne.mezo.feature.meal.repository.MealRepository;
import io.mrkuhne.mezo.feature.meal.service.MealAiDraftService;
import io.mrkuhne.mezo.feature.meal.service.MealCoachService;
import io.mrkuhne.mezo.feature.meal.service.MealService;
import io.mrkuhne.mezo.feature.nutrition.entity.MealBreakdownJson;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity;
import io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity;
import io.mrkuhne.mezo.support.populator.CalendarEventPopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.DailyMetricPopulator;
import io.mrkuhne.mezo.support.populator.FuelSettingsPopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.TimeUnit;
import java.util.function.Consumer;
import java.util.stream.Collectors;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * The day area of the full measure (mezo-r36n9.534): the six short texts written about one day. The case's day is
 * {@code asOf - input.daysAgo}; what a case adds to the persona is applied in {@link #prepare}.
 *
 * <p>Mutations ({@code input.mutation}):
 * <ul>
 *   <li>{@code only_first_meal}: the day keeps only its first logged meal;</li>
 *   <li>{@code replace_meals}: the day's meals are replaced by {@code input.meals} (far over, far under, unusual);</li>
 *   <li>{@code bad_night}: the night before is replaced by {@code input.sleep} and the own day rating is
 *       {@code input.rating};</li>
 *   <li>{@code evening_rating}: an evening check-in with {@code input.rating} and {@code input.note}, meant to
 *       disagree with the numbers;</li>
 *   <li>{@code drop_morning}: the persona's morning check-in of the day is removed, so the new one stands alone.</li>
 * </ul>
 */
public class DayCases implements AreaCases {

    static final String REVIEW = "day_review/narrate";
    static final String DAY_LINE = "boop_day_close/day_line";
    static final String CHECKIN_LINE = "boop_day_close/checkin_line";
    static final String COACH = "meal_coach/verdict";
    static final String BRIEF = "boop_brief/verdicts";
    static final String DRAFT = "meal_draft/text";

    private static final ZoneId ZONE = ZoneId.of("Europe/Budapest");
    private static final LocalTime END_OF_DAY = LocalTime.of(23, 59);

    private final DayReviewService dayReview;
    private final DayCloseService dayClose;
    private final MealCoachService mealCoach;
    private final MealService mealService;
    private final MealAiDraftService mealDraft;
    private final MealRepository mealRepository;
    private final CheckInRepository checkInRepository;
    private final CheckInSnapshotRepository snapshotRepository;
    private final SleepLogRepository sleepRepository;
    private final BoopDayAssembler assembler;
    private final BoopVerdictWriter verdictWriter;
    private final BoopCapacityPort capacityPort;
    private final LifeContext lifeContext;
    private final BoopScores scores;
    private final MealPopulator meals;
    private final CheckInPopulator checkIns;
    private final SleepLogPopulator sleepLogs;
    private final DailyMetricPopulator dailyMetrics;
    private final FuelSettingsPopulator fuelSettings;
    private final CalendarEventPopulator calendarEvents;
    private final RecoveryPeriodPopulator recoveryPeriods;
    private final TransactionTemplate tx;

    public DayCases(DayReviewService dayReview, DayCloseService dayClose, MealCoachService mealCoach,
                    MealService mealService, MealAiDraftService mealDraft, MealRepository mealRepository,
                    CheckInRepository checkInRepository, CheckInSnapshotRepository snapshotRepository,
                    SleepLogRepository sleepRepository, BoopDayAssembler assembler, BoopVerdictWriter verdictWriter,
                    BoopCapacityPort capacityPort, LifeContext lifeContext, BoopProperties boopProperties,
                    MealPopulator meals,
                    CheckInPopulator checkIns, SleepLogPopulator sleepLogs, DailyMetricPopulator dailyMetrics,
                    FuelSettingsPopulator fuelSettings, CalendarEventPopulator calendarEvents,
                    RecoveryPeriodPopulator recoveryPeriods, PlatformTransactionManager transactionManager) {
        this.dayReview = dayReview;
        this.dayClose = dayClose;
        this.mealCoach = mealCoach;
        this.mealService = mealService;
        this.mealDraft = mealDraft;
        this.mealRepository = mealRepository;
        this.checkInRepository = checkInRepository;
        this.snapshotRepository = snapshotRepository;
        this.sleepRepository = sleepRepository;
        this.assembler = assembler;
        this.verdictWriter = verdictWriter;
        this.capacityPort = capacityPort;
        this.lifeContext = lifeContext;
        this.scores = new BoopScores(boopProperties);
        this.meals = meals;
        this.checkIns = checkIns;
        this.sleepLogs = sleepLogs;
        this.dailyMetrics = dailyMetrics;
        this.fuelSettings = fuelSettings;
        this.calendarEvents = calendarEvents;
        this.recoveryPeriods = recoveryPeriods;
        this.tx = new TransactionTemplate(transactionManager);
    }

    @Override
    public String area() {
        return "day";
    }

    @Override
    public Set<String> features() {
        return Set.of(REVIEW, DAY_LINE, CHECKIN_LINE, COACH, BRIEF, DRAFT);
    }

    // --- prepare ----------------------------------------------------------------------------

    @Override
    public void prepare(EvalCase c, UUID user) {
        switch (c.feature()) {
            case REVIEW -> prepareReview(c, user);
            case DAY_LINE -> dayClose.put(user, date(c), closeRequest(c));
            case CHECKIN_LINE -> prepareCheckIn(c, user);
            case COACH -> prepareCoach(c, user);
            case BRIEF -> prepareBrief(c, user);
            default -> {
                // meal_draft: the text alone is the input.
            }
        }
    }

    private void prepareReview(EvalCase c, UUID user) {
        LocalDate date = date(c);
        applyMealMutation(c, user, date);
        String mutation = str(c.input(), "mutation");
        if ("bad_night".equals(mutation)) {
            replaceSleep(user, date, list(c.input(), "sleep"));
        }
        if ("bad_night".equals(mutation) || "evening_rating".equals(mutation)) {
            upsertCheckIn(user, date, "20:00", Map.of("energy", 4, "dayRating", c.input().get("rating")),
                str(c.input(), "note"));
        }
    }

    private void prepareCheckIn(EvalCase c, UUID user) {
        LocalDate date = date(c);
        if ("drop_morning".equals(str(c.input(), "mutation"))) {
            tx.executeWithoutResult(status -> checkInRepository.findByCreatedByAndDateAndSlotTime(user, date, "07:30")
                .ifPresent(checkInRepository::delete));
        }
        for (Map<String, Object> earlier : maps(c.input(), "earlier")) {
            upsertCheckIn(user, date, str(earlier, "slot"), map(earlier, "answers"), str(earlier, "note"));
        }
        String slot = str(c.input(), "slot");
        CheckInEntity saved = upsertCheckIn(user, date, slot, map(c.input(), "answers"), str(c.input(), "note"));
        Map<String, Object> snapshot = map(c.input(), "snapshot");
        if (!snapshot.isEmpty()) {
            Instant at = instant(date, slot);
            CheckInSnapshotEntity e = new CheckInSnapshotEntity();
            e.setCreatedBy(user);
            e.setCheckInId(saved.getId());
            e.setHrBpm(integer(snapshot, "hr"));
            e.setHrAt(snapshot.containsKey("hr") ? at : null);
            e.setHrvMs(snapshot.containsKey("hrv") ? number(snapshot, "hrv").doubleValue() : null);
            e.setHrvAt(snapshot.containsKey("hrv") ? at : null);
            e.setHrvUsualMs(snapshot.containsKey("hrvUsual") ? number(snapshot, "hrvUsual").doubleValue() : null);
            e.setSteps(integer(snapshot, "steps"));
            e.setStepsIsDayTotal(snapshot.containsKey("steps") ? Boolean.FALSE : null);
            e.setSleepMinutes(integer(snapshot, "sleepMin"));
            e.setComputedBy(CheckInSnapshotEntity.COMPUTED_BY_PHONE);
            snapshotRepository.saveAndFlush(e);
        }
    }

    /**
     * The persona's meals carry no score, and the coach only speaks about scored meals: each meal of the day gets its
     * item names as a title and goes through the production scorer, in logging order.
     */
    private void prepareCoach(EvalCase c, UUID user) {
        LocalDate date = date(c);
        fuelSettings.settings(user, integer(c.input(), "mealsPerDay"), str(c.input(), "caffeineCutoff"));
        applyMealMutation(c, user, date);
        Map<String, Object> answers = map(c.input(), "checkin");
        if (!answers.isEmpty()) {
            upsertCheckIn(user, date, "14:00", answers, null);
        }
        List<UUID> ids = tx.execute(status -> dayMeals(user, date).stream().map(meal -> {
            meal.setTitle(meal.getItems().stream().map(MealItemEntity::getSnapshotName)
                .collect(Collectors.joining(", ")));
            meal.setBreakdown(new MealBreakdownJson(BigDecimal.ZERO, BigDecimal.ZERO, null, null,
                List.of(), List.of(), List.of(), null));
            return mealRepository.saveAndFlush(meal).getId();
        }).toList());
        ids.forEach(mealService::rescore);
    }

    private void prepareBrief(EvalCase c, UUID user) {
        LocalDate date = date(c);
        Map<String, Object> input = c.input();
        if (input.containsKey("sleep")) {
            replaceSleep(user, date, list(input, "sleep"));
        }
        Map<String, Object> heart = map(input, "heart");
        if (!heart.isEmpty()) {
            int base = integer(heart, "base");
            for (int back = 14; back >= 1; back--) {
                dailyMetrics.createDay(user, date.minusDays(back), 6000 + back * 137, base + back % 3 - 1);
            }
            dailyMetrics.createDay(user, date, integer(heart, "steps"), integer(heart, "today"));
        }
        for (Map<String, Object> checkIn : maps(input, "checkins")) {
            upsertCheckIn(user, date, str(checkIn, "slot"), map(checkIn, "answers"), str(checkIn, "note"));
        }
        maps(input, "meals").forEach(meal -> addMeal(user, date, meal));
        for (Map<String, Object> event : maps(input, "events")) {
            calendarEvents.createEvent(user, date, str(event, "title"), instant(date, str(event, "start")),
                instant(date, str(event, "end")));
        }
        Map<String, Object> recovery = map(input, "recovery");
        if (!recovery.isEmpty()) {
            recoveryPeriods.open(user, PlannedSkipEntity.Reason.valueOf(str(recovery, "category")), date,
                RecoveryPeriodEntity.Estimate.valueOf(str(recovery, "estimate")));
        }
    }

    // --- run --------------------------------------------------------------------------------

    @Override
    public Object run(EvalCase c, UUID user) {
        return switch (c.feature()) {
            case REVIEW -> review(dayReview.assemble(user, date(c)));
            case DAY_LINE -> dayClose.dayLine(user, date(c));
            case CHECKIN_LINE -> dayClose.checkInLine(user, date(c), str(c.input(), "slot"));
            case COACH -> coach(user, mealCoach.generateForDay(user, date(c), true));
            case BRIEF -> brief(c, user);
            case DRAFT -> draft(mealDraft.preview(user, str(c.input(), "text")));
            default -> throw new IllegalArgumentException("unknown feature " + c.feature());
        };
    }

    private static Object review(DayEvaluationResponse response) {
        if (response.getNarrative() == null || response.getNarrative().isEmpty()) {
            return null;
        }
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("narrative", response.getNarrative());
        out.put("dimensionNotes", response.getDimensions().stream().filter(d -> d.getNote() != null)
            .collect(Collectors.toMap(DayDimension::getLabel, DayDimension::getNote, (a, b) -> a,
                LinkedHashMap::new)));
        out.put("highlights", response.getHighlights());
        out.put("adjustment", response.getAdjustment());
        return out;
    }

    private Object coach(UUID user, List<MealCoachVerdict> verdicts) {
        if (verdicts.isEmpty()) {
            return null;
        }
        return verdicts.stream().map(v -> {
            Map<String, Object> out = new LinkedHashMap<>();
            out.put("meal", mealRepository.findByIdAndCreatedByAndDeletedFalse(v.getMealId(), user)
                .map(MealEntity::getTitle).orElse(null));
            out.put("tagline", v.getTagline());
            out.put("summary", v.getSummary());
            out.put("improve", v.getImprove());
            out.put("dimensionNotes", v.getDimensionNotes());
            out.put("glucose", v.getGlucoseTips());
            return out;
        }).toList();
    }

    /**
     * The steps of the brief service around the model call. {@code BoopVerdictWriter.write} is not used: it gives up
     * after the app's short wait and answers with rule text, which would be measured as the model's words.
     */
    private Object brief(EvalCase c, UUID user) {
        LocalDate date = date(c);
        LocalTime now = c.input().containsKey("time") ? LocalTime.parse(str(c.input(), "time")) : END_OF_DAY;
        BoopDay day = assembler.assemble(user, date);
        BoopCapacityPort.View capacity = capacityPort.read(user, date);
        BoopScores.Scores live = scores.compute(day, now);
        BoopVerdictWriter.Verdicts rules = verdictWriter.rules(day, live, now);
        if (capacity != null) {
            rules = rules.withCapacityReason(capacity.reasonFacts());
        }
        String logged = lifeContext.assemble(user, AiFeature.BRIEF.profile().orElseThrow(), date).text();
        return verdictWriter.ask(day, live, now, rules, capacity, logged).orTimeout(3, TimeUnit.MINUTES).join();
    }

    private static Object draft(MealAiDraftResponse response) {
        return response.getItems().isEmpty() ? null : response;
    }

    /** Only the meal draft has a right answer: its totals inside the case's bands. */
    @Override
    public Boolean right(EvalCase c, Object output) {
        if (!DRAFT.equals(c.feature()) || c.expected() == null) {
            return null;
        }
        if (!(output instanceof MealAiDraftResponse response)) {
            return false;
        }
        double[] total = new double[4];
        for (MealAiDraftItem item : response.getItems()) {
            double per = item.getPer() == null || item.getPer().signum() == 0 ? 1 : item.getPer().doubleValue();
            double factor = item.getAmount().doubleValue() / per;
            total[0] += factor * item.getKcal().doubleValue();
            total[1] += factor * item.getProteinG().doubleValue();
            total[2] += factor * item.getCarbsG().doubleValue();
            total[3] += factor * item.getFatG().doubleValue();
        }
        String[] keys = {"kcal", "proteinG", "carbsG", "fatG"};
        for (int i = 0; i < keys.length; i++) {
            var band = c.expected().get(keys[i]);
            if (total[i] < band.get(0).asDouble() || total[i] > band.get(1).asDouble()) {
                return false;
            }
        }
        return true;
    }

    // --- case rows ---------------------------------------------------------------------------

    private DayCloseRequest closeRequest(EvalCase c) {
        Map<String, Object> input = c.input();
        List<DayClosePlanGoal> goals = new ArrayList<>();
        for (Map<String, Object> goal : maps(input, "planGoals")) {
            goals.add(new DayClosePlanGoal().id("g" + goals.size()).title(str(goal, "title"))
                .result(str(goal, "result")).met((Boolean) goal.get("met")));
        }
        DayCloseRequest request = new DayCloseRequest()
            .capturedAt(OffsetDateTime.now(ZoneOffset.UTC).minusMinutes(1))
            .clientRef(UUID.randomUUID())
            .dayRating(integer(input, "rating"))
            .eveningEnergy(integer(input, "energy"))
            .goalText(str(input, "goal"))
            .planGoals(goals);
        String outcome = str(input, "outcome");
        if (outcome != null) {
            request.goalOutcome(DayCloseRequest.GoalOutcomeEnum.fromValue(outcome));
        }
        return request;
    }

    private void applyMealMutation(EvalCase c, UUID user, LocalDate date) {
        String mutation = str(c.input(), "mutation");
        if ("only_first_meal".equals(mutation)) {
            tx.executeWithoutResult(status -> dayMeals(user, date).stream().skip(1)
                .forEach(mealRepository::delete));
        } else if ("replace_meals".equals(mutation)) {
            tx.executeWithoutResult(status -> mealRepository.deleteAll(dayMeals(user, date)));
            maps(c.input(), "meals").forEach(meal -> addMeal(user, date, meal));
        }
    }

    private List<MealEntity> dayMeals(UUID user, LocalDate date) {
        return mealRepository.findByCreatedByAndMealDateAndDeletedFalseOrderByLoggedAtAsc(user, date);
    }

    private void addMeal(UUID user, LocalDate date, Map<String, Object> meal) {
        meals.createMealWithItems(user, date, str(meal, "slot"), instant(date, str(meal, "time")),
            List.of(new MealPopulator.Line(str(meal, "name"), text(meal, "kcal"), text(meal, "p"), text(meal, "c"),
                text(meal, "f"), (short) 2)));
    }

    private void replaceSleep(UUID user, LocalDate date, List<Object> sleep) {
        tx.executeWithoutResult(status -> sleepRepository.findByCreatedByAndDateAndDeletedFalse(user, date)
            .ifPresent(sleepRepository::delete));
        sleepLogs.createSleepLog(user, date, new BigDecimal(sleep.get(0).toString()), (Integer) sleep.get(1));
    }

    private CheckInEntity upsertCheckIn(UUID user, LocalDate date, String slot, Map<String, Object> answers,
                                        String note) {
        Consumer<CheckInEntity> fill = e -> {
            e.setEnergy(integer(answers, "energy"));
            e.setMood(integer(answers, "mood"));
            e.setStress(integer(answers, "stress"));
            e.setBody(integer(answers, "body"));
            e.setMental(integer(answers, "mental"));
            e.setMotivation(integer(answers, "motivation"));
            e.setHunger(integer(answers, "hunger"));
            e.setCraving(integer(answers, "craving"));
            e.setDigestion(integer(answers, "digestion"));
            e.setRested(integer(answers, "rested"));
            e.setSoreness(integer(answers, "soreness"));
            e.setPain((Boolean) answers.get("pain"));
            e.setConnection(integer(answers, "connection"));
            e.setDayRating(integer(answers, "dayRating"));
            e.setNote(note);
        };
        return checkInRepository.findByCreatedByAndDateAndSlotTime(user, date, slot).map(existing -> {
            fill.accept(existing);
            return checkInRepository.saveAndFlush(existing);
        }).orElseGet(() -> checkIns.createCheckIn(user, date, slot, fill));
    }

    // --- input readers -----------------------------------------------------------------------

    private static LocalDate date(EvalCase c) {
        Integer daysAgo = integer(c.input(), "daysAgo");
        return c.asOf().minusDays(daysAgo == null ? 0 : daysAgo);
    }

    private static Instant instant(LocalDate date, String time) {
        return date.atTime(LocalTime.parse(time)).atZone(ZONE).toInstant();
    }

    private static String str(Map<String, Object> input, String key) {
        return (String) input.get(key);
    }

    private static String text(Map<String, Object> input, String key) {
        return String.valueOf(input.get(key));
    }

    private static Number number(Map<String, Object> input, String key) {
        return (Number) input.get(key);
    }

    private static Integer integer(Map<String, Object> input, String key) {
        Number n = number(input, key);
        return n == null ? null : n.intValue();
    }

    @SuppressWarnings("unchecked")
    private static Map<String, Object> map(Map<String, Object> input, String key) {
        return (Map<String, Object>) input.getOrDefault(key, Map.of());
    }

    @SuppressWarnings("unchecked")
    private static List<Object> list(Map<String, Object> input, String key) {
        return (List<Object>) input.getOrDefault(key, List.of());
    }

    @SuppressWarnings("unchecked")
    private static List<Map<String, Object>> maps(Map<String, Object> input, String key) {
        return (List<Map<String, Object>>) input.getOrDefault(key, List.of());
    }
}
