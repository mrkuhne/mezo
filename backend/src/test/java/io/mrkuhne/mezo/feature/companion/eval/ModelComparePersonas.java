package io.mrkuhne.mezo.feature.companion.eval;

import io.mrkuhne.mezo.api.dto.SportSessionCreateRequest;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphNodeEntity;
import io.mrkuhne.mezo.feature.goal.entity.GoalEntity;
import io.mrkuhne.mezo.feature.goal.repository.GoalRepository;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.service.SportService;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.DailySummaryPopulator;
import io.mrkuhne.mezo.support.populator.GoalPopulator;
import io.mrkuhne.mezo.support.populator.GraphPopulator;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.support.populator.WaterLogPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.io.IOException;
import java.io.InputStream;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.test.context.TestComponent;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.json.JsonMapper;

/**
 * The INVENTED personas of the model comparison (mezo-r36n9.466) and their datasets: the four of the published
 * comparison ({@link #original()}) plus one who logs sparsely and one whose facts contradict each other
 * (mezo-r36n9.534). Nothing here comes from a real account: {@code personas.json} is written by hand, {@code chat-deep.json}'s {@code mustMention} facts are
 * computed from it, {@code meals.json} references are approximate standard-table values.
 *
 * <p>Every date is relative to the {@code today} handed to {@link #seed}: day index 0 is 28 days before it and index
 * 27 is yesterday (the midnight-fragile-fixture trap: an absolute or now-minus-hours stamp falls out of the queried
 * day after midnight). {@code today} itself carries no data, so the run can never straddle a half-logged day. A run
 * that pins the day ({@link EvalClock}) hands {@link EvalClock#pinnedDay()} in; unpinned, today is the real day.
 * A {@code null} entry in a day list means nothing of that kind was logged.
 */
@TestComponent
@RequiredArgsConstructor
public class ModelComparePersonas {

    public static final ZoneId BUDAPEST = ZoneId.of("Europe/Budapest");
    public static final int DAYS = 28;
    private static final int ORIGINALS = 4;
    private static final String DIR = "/eval/model-compare/";
    private static final JsonMapper JSON = JsonMapper.builder().build();

    public record Goal(String title, String trajectory, String startKg, String targetKg, String ratePctPerWeek,
                       int weeks) { }

    public record Checkin(Integer e, Integer s, String note) { }

    public record Workout(int day, String kind, String label, String exercise, String muscle, String weightKg,
                          Integer reps, Integer rir, Integer min) { }

    public record PersonaMeal(int day, String slot, String name, int kcal, int p, int c, int f, Boolean late) { }

    public record FactSeed(String text, String category) { }

    public record JournalSeed(int day, String text) { }

    public record DecisionSeed(int day, String text, int rating, String outcome) { }

    public record Persona(String id, String name, int age, String summary, Goal goal, List<List<BigDecimal>> sleep,
                          List<BigDecimal> weight, List<Checkin> checkins, List<Integer> water,
                          List<Workout> workouts, List<PersonaMeal> meals, List<FactSeed> facts,
                          List<JournalSeed> journal, List<DecisionSeed> decisions) { }

    public record DeepQuestion(String personaId, String id, String text, List<String> mustMention) { }

    public record Meal(String id, String text, double kcal, double proteinG, double carbsG, double fatG,
                       String note) { }

    public record FactPair(String id, String a, String b, boolean merge, String category) { }

    private final UserPopulator users;
    private final SleepLogPopulator sleeps;
    private final WeightLogPopulator weights;
    private final CheckInPopulator checkins;
    private final WaterLogPopulator water;
    private final GoalPopulator goals;
    private final GoalRepository goalRepository;
    private final TrainPopulator train;
    private final SportService sports;
    private final JournalPopulator journal;
    private final KnowledgeFactPopulator facts;
    private final MealPopulator meals;
    private final DailySummaryPopulator summaries;
    private final GraphPopulator graph;

    public static List<Persona> all() {
        return read("personas.json", new TypeReference<List<Persona>>() { });
    }

    /** The four of the published comparison: every day filled, and the only ones with deep-chat questions. */
    public static List<Persona> original() {
        return all().subList(0, ORIGINALS);
    }

    /** Whether the persona logged anything at all on data index {@code i}. */
    public static boolean hasData(Persona p, int i) {
        return p.sleep().get(i) != null || p.weight().get(i) != null || p.checkins().get(i) != null
            || p.water().get(i) != null || p.meals().stream().anyMatch(m -> m.day() == i)
            || p.workouts().stream().anyMatch(w -> w.day() == i) || p.journal().stream().anyMatch(j -> j.day() == i);
    }

    public static List<DeepQuestion> deepQuestions() {
        return read("chat-deep.json", new TypeReference<List<DeepQuestion>>() { });
    }

    public static List<Meal> mealCases() {
        return read("meals.json", new TypeReference<List<Meal>>() { });
    }

    public static List<FactPair> factPairs() {
        return read("fact-pairs.json", new TypeReference<List<FactPair>>() { });
    }

    public static Persona persona(String id) {
        return all().stream().filter(p -> p.id().equals(id)).findFirst()
            .orElseThrow(() -> new IllegalArgumentException("Unknown persona " + id));
    }

    private static <T> T read(String file, TypeReference<T> type) {
        try (InputStream in = ModelComparePersonas.class.getResourceAsStream(DIR + file)) {
            if (in == null) {
                throw new IllegalStateException("Missing test resource " + DIR + file);
            }
            return JSON.readValue(in, type);
        } catch (IOException e) {
            throw new IllegalStateException("Cannot read " + DIR + file, e);
        }
    }

    /** The calendar day of data index {@code i}: 0 = 28 days before {@code today}, 27 = yesterday. */
    public static LocalDate dayOf(LocalDate today, int i) {
        return today.minusDays(DAYS - i);
    }

    /** Persists one persona as a fresh user and returns its id. Nothing here calls a model. */
    public UUID seed(String personaId, LocalDate today) {
        Persona p = persona(personaId);
        // a fresh address per seeding: the full measurement seeds the same persona once per case
        var user = users.createUser("model-compare-" + p.id() + "-" + UUID.randomUUID().toString().substring(0, 8)
            + "@test.local");
        user.setName(p.name());
        users.save(user);
        UUID owner = user.getId();

        for (int i = 0; i < DAYS; i++) {
            LocalDate d = dayOf(today, i);
            List<BigDecimal> sleep = p.sleep().get(i);
            if (sleep != null) {
                sleeps.createSleepLog(owner, d, sleep.get(0), sleep.get(1).intValue());
            }
            if (p.weight().get(i) != null) {
                weights.createWeightLog(owner, d, p.weight().get(i));
            }
            Checkin c = p.checkins().get(i);
            if (c != null) {
                checkins.createCheckIn(owner, d, "07:30", c.e(), c.s(), null, null, c.note());
            }
            if (p.water().get(i) != null) {
                water.createWaterLog(owner, d, p.water().get(i));
            }
        }
        seedGoal(owner, p, today);
        seedWorkouts(owner, p, today);
        seedMeals(owner, p, today);
        seedMemory(owner, p, today);
        seedSummaries(owner, p, today);
        return owner;
    }

    private void seedGoal(UUID owner, Persona p, LocalDate today) {
        Goal g = p.goal();
        GoalEntity e = goals.createGoalFull(owner, today.minusDays(DAYS), today.plusWeeks(g.weeks()), null, 3, "06:30", "23:00");
        e.setTitle(g.title());
        e.setTrajectory(g.trajectory());
        e.setStartWeightKg(new BigDecimal(g.startKg()));
        e.setTargetWeightKg(g.targetKg() == null ? null : new BigDecimal(g.targetKg()));
        e.setRateTargetPctPerWeek(new BigDecimal(g.ratePctPerWeek()));
        e.setIdentityFrame(null);
        goalRepository.saveAndFlush(e);
    }

    private void seedWorkouts(UUID owner, Persona p, LocalDate today) {
        UUID meso = train.createActiveMeso(owner).getId();
        Map<String, WorkoutSessionEntity> templates = new HashMap<>();
        Map<String, UUID> exercises = new HashMap<>();
        for (Workout w : p.workouts()) {
            LocalDate d = dayOf(today, w.day());
            if ("run".equals(w.kind())) {
                sports.logSportSession(owner, SportSessionCreateRequest.builder().sport("running").date(d)
                    .time("06:45").duration(w.min()).build());
                continue;
            }
            WorkoutSessionEntity template = templates.computeIfAbsent(w.label(),
                label -> train.createTemplateDay(owner, meso, label));
            UUID exercise = exercises.computeIfAbsent(w.label(),
                label -> train.createExercise(owner, template.getId(), w.exercise(), w.muscle(), "compound").getId());
            WorkoutSessionEntity instance = train.createWorkoutInstance(owner, template, d, "completed");
            for (int set = 0; set < 3; set++) {
                train.createLoggedSet(owner, exercise, instance.getId(), set, w.weightKg(), w.reps(), w.rir());
            }
        }
    }

    private void seedMeals(UUID owner, Persona p, LocalDate today) {
        for (PersonaMeal m : p.meals()) {
            LocalDate d = dayOf(today, m.day());
            LocalTime at = Boolean.TRUE.equals(m.late()) ? LocalTime.of(22, 15) : switch (m.slot()) {
                case "breakfast" -> LocalTime.of(7, 30);
                case "lunch" -> LocalTime.of(12, 30);
                case "snack" -> LocalTime.of(16, 0);
                default -> LocalTime.of(19, 30);
            };
            meals.createMealWithItems(owner, d, m.slot(), d.atTime(at).atZone(BUDAPEST).toInstant(),
                List.of(new MealPopulator.Line(m.name(), Integer.toString(m.kcal()), Integer.toString(m.p()),
                    Integer.toString(m.c()), Integer.toString(m.f()), (short) 2)));
        }
    }

    private void seedMemory(UUID owner, Persona p, LocalDate today) {
        for (FactSeed f : p.facts()) {
            facts.fact(owner, f.text(), f.category(), 1);
        }
        for (JournalSeed j : p.journal()) {
            journal.createEntry(owner, dayOf(today, j.day()), j.text(), "quickinput");
        }
        // yesterday's note: the character observation needs a signal (JournalNoteDetector) to have anything to say
        journal.createEntry(owner, today.minusDays(1), p.journal().getFirst().text(), "quickinput");
        for (DecisionSeed d : p.decisions()) {
            // he looked back on it a week later: a review stamped "now" would be today's news in every case
            LocalDate decided = dayOf(today, d.day());
            journal.createReviewedDecision(owner, decided, d.text(), d.rating(), d.outcome(),
                decided.plusDays(7).atTime(9, 0).atZone(BUDAPEST).toInstant());
        }
        // the profile reads habit/preference nodes: the fuel facts double as two of them
        p.facts().stream().filter(f -> "fuel".equals(f.category())).limit(2)
            .forEach(f -> graph.createNode(owner, GraphNodeEntity.KIND_PREFERENCE, f.text()));
    }

    /** One short Hungarian narrative per day, built from that day's own data (the memoir and hypothesis read them). */
    private void seedSummaries(UUID owner, Persona p, LocalDate today) {
        for (int i = 0; i < DAYS; i++) {
            if (!hasData(p, i)) {
                continue;
            }
            StringBuilder s = new StringBuilder();
            List<BigDecimal> sleep = p.sleep().get(i);
            if (sleep != null) {
                s.append("Alvás: ").append(hu(sleep.get(0))).append(" óra, minőség ").append(sleep.get(1).intValue())
                    .append("/10.");
            }
            Checkin c = p.checkins().get(i);
            if (c != null) {
                s.append(" Energia ").append(c.e()).append(", stressz ").append(c.s()).append('.');
                if (c.note() != null) {
                    s.append(" Megjegyzés: ").append(c.note());
                }
            }
            int day = i;
            p.workouts().stream().filter(w -> w.day() == day).forEach(w -> s.append(" Edzés: ")
                .append("run".equals(w.kind()) ? "futás " + w.min() + " perc" : w.label()).append('.'));
            int kcal = p.meals().stream().filter(m -> m.day() == day).mapToInt(PersonaMeal::kcal).sum();
            if (kcal > 0) {
                s.append(" Étkezés összesen kb. ").append(kcal).append(" kcal.");
            }
            summaries.summary(owner, dayOf(today, i), s.toString().strip());
        }
    }

    private static String hu(BigDecimal v) {
        return v.setScale(1, java.math.RoundingMode.HALF_UP).toPlainString().replace('.', ',');
    }

    /** Used by the IT to create the two facts of one merge pair under a persona's account. */
    public KnowledgeFactEntity fact(UUID owner, String text, String category) {
        return facts.fact(owner, text, category, 1);
    }
}
