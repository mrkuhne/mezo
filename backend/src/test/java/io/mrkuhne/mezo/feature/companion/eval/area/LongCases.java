package io.mrkuhne.mezo.feature.companion.eval.area;

import io.mrkuhne.mezo.feature.capacity.service.Effects;
import io.mrkuhne.mezo.feature.capacity.service.ProposalDraft;
import io.mrkuhne.mezo.feature.capacity.service.ProposalWordingWriter;
import io.mrkuhne.mezo.feature.companion.eval.AreaCases;
import io.mrkuhne.mezo.feature.companion.eval.EvalCase;
import io.mrkuhne.mezo.feature.companion.eval.EvalClock;
import io.mrkuhne.mezo.feature.companion.eval.ModelComparePersonas;
import io.mrkuhne.mezo.feature.companion.feedback.config.FeedbackLearningProperties;
import io.mrkuhne.mezo.feature.companion.feedback.entity.FeedbackRollupEntity;
import io.mrkuhne.mezo.feature.companion.feedback.entity.FeedbackRollupStatsEnvelope;
import io.mrkuhne.mezo.feature.companion.feedback.repository.FeedbackRollupRepository;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphNodeEntity;
import io.mrkuhne.mezo.feature.companion.graph.repository.GraphNodeRepository;
import io.mrkuhne.mezo.feature.companion.profile.service.ProfileAssembler;
import io.mrkuhne.mezo.feature.companion.quarterly.service.Quarters;
import io.mrkuhne.mezo.feature.proactive.entity.ChallengeEntity;
import io.mrkuhne.mezo.feature.proactive.entity.MemoirEntity;
import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import io.mrkuhne.mezo.feature.proactive.entity.WeeklyReviewEntity;
import io.mrkuhne.mezo.feature.proactive.entity.WeeklySuggestionEntity;
import io.mrkuhne.mezo.feature.proactive.service.ChallengeGenerator;
import io.mrkuhne.mezo.feature.proactive.service.MemoirGenerator;
import io.mrkuhne.mezo.feature.proactive.service.PredictionGenerator;
import io.mrkuhne.mezo.feature.proactive.service.WeeklyReviewGenerator;
import io.mrkuhne.mezo.feature.proactive.service.WeeklySuggestionGenerator;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.GraphPopulator;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.PatternEventPopulator;
import io.mrkuhne.mezo.support.populator.PatternPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.springframework.jdbc.core.JdbcTemplate;
import tools.jackson.databind.json.JsonMapper;

/**
 * The long texts and the weekly proposals (mezo-r36n9.534): weekly review (long and short), memoir, profile, proposal
 * wording, prediction, challenge and weekly suggestion, each through the generator's public entry point.
 *
 * <p>A persona has four weeks only, so variety comes from which week is read and from what {@link #prepare} changes in
 * it. The pinned day of the case file is a Monday, so the 28 seeded days are exactly four calendar weeks.
 *
 * <p>Which week: {@code input.weeksBack}. For the review and the memoir it is the week's distance from the case's day
 * (1 to 4). For the prediction and the suggestion, which always speak about the week that is just starting, it moves
 * "today" back that many Mondays (0 to 3): everything logged on or after that Monday is deleted and the clock is set to
 * it, so the generator sees the history a user would have had then.
 *
 * <p>{@code input.mutation} names the change; the fields below carry it. {@code dow} is 1 (Monday) to 7 in the week
 * being read (for the challenge: the week before the case's day).
 * <ul>
 *   <li>{@code thin_week}: {@code keepDays}, only those days of the week stay logged.</li>
 *   <li>{@code missing_data}: {@code drop}, kinds removed from the week (sleep, weight, meals, checkins, water,
 *       workouts).</li>
 *   <li>{@code journal_note}: {@code journal} entries added.</li>
 *   <li>{@code injury_note}: {@code journal} and {@code checkins} that report pain or an injury.</li>
 *   <li>{@code contradiction}: {@code checkins}, {@code sleep} or {@code weights} that disagree with the rest of the
 *       week; a replaced day keeps only the new row.</li>
 *   <li>{@code goal_changed}: {@code goal} rewritten, with the note that says so.</li>
 *   <li>{@code life_event}: {@code lifeEvent} in the knowledge graph.</li>
 *   <li>{@code confirmed_pattern} / {@code thin_pattern}: {@code pattern} with an event inside the week.</li>
 *   <li>{@code history}: {@code exercises} and {@code main}, extra logged sessions on the challenge's template.</li>
 *   <li>{@code profile_signals}: {@code rollups}, {@code style}, {@code decisions}, {@code nodes} on top of the
 *       persona; {@code dropSeeded} removes the persona's own decision and preference nodes first.</li>
 * </ul>
 * The daily summaries the persona was seeded with are rewritten together with the rows they were built from, so the
 * memoir and the suggestion never read a day that was deleted.
 */
public class LongCases implements AreaCases {

    public static final String REVIEW = "proactive_weekly_review/generate";
    public static final String MEMOIR = "proactive_memoir/generate";
    public static final String PROFILE = "companion_profile/assemble";
    public static final String WORDS = "capacity_proposal_words/words";
    public static final String PREDICTION = "proactive_prediction/generate";
    public static final String CHALLENGE = "proactive_challenge/generate";
    public static final String SUGGESTION = "proactive_weekly/generate";

    private static final JsonMapper JSON = JsonMapper.builder().build();

    /** Kind of logged row to the table and day column it lives in. */
    private static final Map<String, String[]> TABLES = Map.of(
        "sleep", new String[] {"sleep_log", "date"},
        "weight", new String[] {"weight_log", "date"},
        "checkins", new String[] {"check_in", "date"},
        "water", new String[] {"water_log", "log_date"},
        "meals", new String[] {"meal", "meal_date"},
        "workouts", new String[] {"workout_session", "date"},
        "sport", new String[] {"sport_session", "date"},
        "journal", new String[] {"journal_entry", "occurred_on"},
        "decisions", new String[] {"decision_entry", "decided_on"},
        "summaries", new String[] {"daily_summary", "summary_date"});

    /** The part of a seeded daily summary that each dropped kind wrote. */
    private static final Map<String, Pattern> SUMMARY_PARTS = Map.of(
        "sleep", Pattern.compile("Alvás: [0-9,]+ óra, minőség \\d+/10\\."),
        "checkins", Pattern.compile(" ?Energia \\d+, stressz \\d+\\.( Megjegyzés: .*?(?= Edzés:| Étkezés|$))?"),
        "meals", Pattern.compile(" ?Étkezés összesen kb\\. \\d+ kcal\\."),
        "workouts", Pattern.compile(" ?Edzés: [^.]*\\."));

    private final WeeklyReviewGenerator weeklyReview;
    private final MemoirGenerator memoir;
    private final ProfileAssembler profile;
    private final ProposalWordingWriter wording;
    private final PredictionGenerator prediction;
    private final ChallengeGenerator challenge;
    private final WeeklySuggestionGenerator suggestion;
    private final JdbcTemplate jdbc;
    private final CheckInPopulator checkins;
    private final SleepLogPopulator sleeps;
    private final WeightLogPopulator weights;
    private final JournalPopulator journal;
    private final GraphPopulator graph;
    private final PatternPopulator patterns;
    private final PatternEventPopulator patternEvents;
    private final TrainPopulator train;
    private final WorkoutSessionRepository workouts;
    private final ExerciseRepository exercises;
    private final GraphNodeRepository nodes;
    private final FeedbackRollupRepository rollups;
    private final FeedbackLearningProperties feedback;

    public LongCases(WeeklyReviewGenerator weeklyReview, MemoirGenerator memoir, ProfileAssembler profile,
                     ProposalWordingWriter wording, PredictionGenerator prediction, ChallengeGenerator challenge,
                     WeeklySuggestionGenerator suggestion, JdbcTemplate jdbc, CheckInPopulator checkins,
                     SleepLogPopulator sleeps, WeightLogPopulator weights, JournalPopulator journal,
                     GraphPopulator graph, PatternPopulator patterns, PatternEventPopulator patternEvents,
                     TrainPopulator train, WorkoutSessionRepository workouts, ExerciseRepository exercises,
                     GraphNodeRepository nodes, FeedbackRollupRepository rollups,
                     FeedbackLearningProperties feedback) {
        this.weeklyReview = weeklyReview;
        this.memoir = memoir;
        this.profile = profile;
        this.wording = wording;
        this.prediction = prediction;
        this.challenge = challenge;
        this.suggestion = suggestion;
        this.jdbc = jdbc;
        this.checkins = checkins;
        this.sleeps = sleeps;
        this.weights = weights;
        this.journal = journal;
        this.graph = graph;
        this.patterns = patterns;
        this.patternEvents = patternEvents;
        this.train = train;
        this.workouts = workouts;
        this.exercises = exercises;
        this.nodes = nodes;
        this.rollups = rollups;
        this.feedback = feedback;
    }

    @Override
    public String area() {
        return "long";
    }

    @Override
    public Set<String> features() {
        return Set.of(REVIEW, MEMOIR, PROFILE, WORDS, PREDICTION, CHALLENGE, SUGGESTION);
    }

    @Override
    public void prepare(EvalCase c, UUID user) {
        switch (c.feature()) {
            case REVIEW, MEMOIR -> changeWeek(c, user, reviewedWeek(c));
            case PREDICTION, SUGGESTION -> {
                LocalDate today = startingWeek(c);
                if (!today.equals(c.asOf())) {
                    TABLES.values().forEach(t -> jdbc.update(
                        "delete from " + t[0] + " where created_by = ? and " + t[1] + " >= ?", user, today));
                    EvalClock.at(today);
                }
                changeWeek(c, user, today.minusDays(7));
                list(c.input(), "patterns").forEach(p -> pattern(user, p, today.minusDays(3)));
            }
            case CHALLENGE -> {
                changeWeek(c, user, c.asOf().minusDays(7));
                addHistory(c, user);
                list(c.input(), "patterns").forEach(p -> pattern(user, p, c.asOf().minusDays(3)));
            }
            case PROFILE -> profileSignals(c, user);
            default -> { }
        }
    }

    @Override
    public Object run(EvalCase c, UUID user) {
        return switch (c.feature()) {
            case REVIEW -> review(c, user);
            case MEMOIR -> memoir(c, user);
            case PROFILE -> profile(c, user);
            case WORDS -> words(c);
            case PREDICTION -> predictions(c, user);
            case CHALLENGE -> challenges(c, user);
            case SUGGESTION -> {
                WeeklySuggestionEntity s = suggestion.generate(user, startingWeek(c));
                yield s == null ? null : s.getProse();
            }
            default -> throw new IllegalArgumentException("Unknown feature " + c.feature());
        };
    }

    // ── which week ──────────────────────────────────────────────────────────

    private static int weeksBack(EvalCase c, int fallback) {
        Object v = c.input().get("weeksBack");
        return v == null ? fallback : ((Number) v).intValue();
    }

    private static LocalDate reviewedWeek(EvalCase c) {
        return c.asOf().minusWeeks(weeksBack(c, 1));
    }

    private static LocalDate startingWeek(EvalCase c) {
        return c.asOf().minusWeeks(weeksBack(c, 0));
    }

    // ── the runs ────────────────────────────────────────────────────────────

    private Object review(EvalCase c, UUID user) {
        LocalDate weekStart = reviewedWeek(c);
        boolean shortVariant = "short".equals(c.input().get("variant"));
        WeeklyReviewEntity r = weeklyReview.generate(user, weekStart, shortVariant);
        if (r == null) {
            return null;
        }
        String text = "Összegzés: " + r.getSummary() + "\nJól ment: " + Objects.toString(r.getWentWell(), "-")
            + "\nFigyelj rá: " + Objects.toString(r.getWatchOut(), "-") + "\nNapi jegyzetek: "
            + JSON.writeValueAsString(r.getDayNotes()) + "\nHorgonyok: " + JSON.writeValueAsString(r.getHighlights());
        return new Result(text, Map.of("variant", shortVariant ? "short" : "long", "weekStart", weekStart.toString()),
            null, null);
    }

    private Object memoir(EvalCase c, UUID user) {
        MemoirEntity m = memoir.generate(user, reviewedWeek(c));
        return m == null ? null
            : m.getTitle() + "\n\n" + m.getBody() + "\n\nHorgonyok: " + JSON.writeValueAsString(m.getAnchors());
    }

    private Object profile(EvalCase c, UUID user) {
        return profile.rebuild(user, Quarters.startOf(c.asOf()))
            .flatMap(nodes::findById).map(GraphNodeEntity::getSummary).orElse(null);
    }

    private Object words(EvalCase c) {
        @SuppressWarnings("unchecked")
        Map<String, Object> facts = (Map<String, Object>) c.input().get("facts");
        ProposalDraft draft = new ProposalDraft((String) c.input().get("kind"), List.of(), facts, 0);
        Effects effects = JSON.convertValue(c.input().get("effects"), Effects.class);
        ProposalWordingWriter.Wording out = wording.word(draft, effects);
        return new Result(out, Map.of("template", out.equals(wording.template(draft, effects))), null, null);
    }

    private Object predictions(EvalCase c, UUID user) {
        List<Map<String, Object>> out = prediction.generate(user, startingWeek(c)).stream().map(p -> row(
            "title", p.getTitle(), "basis", p.getBasis(), "metricKey", p.getMetricKey(), "targetOp", p.getTargetOp(),
            "targetValue", p.getTargetValue(), "lastWeek", p.getBaselineValue(), "confidence", p.getConfidence()))
            .toList();
        return out.isEmpty() ? null : out;
    }

    private Object challenges(EvalCase c, UUID user) {
        UUID template = template(user, (String) c.input().get("template")).getId();
        List<ChallengeEntity> saved = challenge.generate(user, template, c.asOf());
        List<Map<String, Object>> out = saved.stream().map(e -> row(
            "title", e.getTitle(), "exercise", e.getExerciseName(), "type", e.getType(), "targetWeightKg",
            e.getTargetWeightKg(), "targetReps", e.getTargetReps(), "targetSets", e.getTargetSets(), "targetRir",
            e.getTargetRir(), "risk", e.getRisk(), "why", e.getWhy(), "glory", e.getGlory())).toList();
        return out.isEmpty() ? null : out;
    }

    private static Map<String, Object> row(Object... pairs) {
        Map<String, Object> row = new LinkedHashMap<>();
        for (int i = 0; i < pairs.length; i += 2) {
            if (pairs[i + 1] != null) {
                row.put((String) pairs[i], pairs[i + 1]);
            }
        }
        return row;
    }

    // ── mutations ───────────────────────────────────────────────────────────

    @SuppressWarnings("unchecked")
    private static List<Map<String, Object>> list(Map<String, Object> input, String key) {
        return (List<Map<String, Object>>) input.getOrDefault(key, List.of());
    }

    @SuppressWarnings("unchecked")
    private static <T> List<T> values(Map<String, Object> input, String key) {
        return (List<T>) input.getOrDefault(key, List.of());
    }

    private static LocalDate day(LocalDate weekStart, Map<String, Object> entry) {
        return weekStart.plusDays(number(entry, "dow", 1) - 1L);
    }

    private static int number(Map<String, Object> entry, String key, int fallback) {
        Object v = entry.get(key);
        return v == null ? fallback : ((Number) v).intValue();
    }

    private void delete(UUID user, String kind, LocalDate day) {
        String[] t = TABLES.get(kind);
        jdbc.update("delete from " + t[0] + " where created_by = ? and " + t[1] + " = ?", user, day);
    }

    private void changeWeek(EvalCase c, UUID user, LocalDate weekStart) {
        Map<String, Object> in = c.input();
        List<Number> keep = values(in, "keepDays");
        if (!keep.isEmpty()) {
            Set<Integer> kept = keep.stream().map(Number::intValue).collect(java.util.stream.Collectors.toSet());
            for (int dow = 1; dow <= 7; dow++) {
                if (!kept.contains(dow)) {
                    LocalDate d = weekStart.plusDays(dow - 1L);
                    TABLES.keySet().forEach(kind -> delete(user, kind, d));
                }
            }
        }
        for (String kind : LongCases.<String>values(in, "drop")) {
            for (int i = 0; i < 7; i++) {
                LocalDate d = weekStart.plusDays(i);
                delete(user, kind, d);
                if ("workouts".equals(kind)) {
                    delete(user, "sport", d);
                }
                Pattern part = SUMMARY_PARTS.get(kind);
                if (part != null) {
                    rewriteSummary(user, d, s -> part.matcher(s).replaceAll("").strip());
                }
            }
        }
        for (Map<String, Object> s : list(in, "sleep")) {
            LocalDate d = day(weekStart, s);
            BigDecimal hours = new BigDecimal(s.get("hours").toString());
            int quality = number(s, "quality", 5);
            delete(user, "sleep", d);
            sleeps.createSleepLog(user, d, hours, quality);
            String text = "Alvás: " + hours.toPlainString().replace('.', ',') + " óra, minőség " + quality + "/10.";
            rewriteSummary(user, d, old -> SUMMARY_PARTS.get("sleep").matcher(old)
                .replaceFirst(Matcher.quoteReplacement(text)));
        }
        for (Map<String, Object> w : list(in, "weights")) {
            LocalDate d = day(weekStart, w);
            delete(user, "weight", d);
            weights.createWeightLog(user, d, new BigDecimal(w.get("kg").toString()));
        }
        for (Map<String, Object> k : list(in, "checkins")) {
            LocalDate d = day(weekStart, k);
            int energy = number(k, "energy", 5);
            int stress = number(k, "stress", 5);
            String note = (String) k.get("note");
            delete(user, "checkins", d);
            checkins.createCheckIn(user, d, "07:30", energy, stress, null, null, note);
            rewriteSummary(user, d, old -> SUMMARY_PARTS.get("checkins").matcher(old).replaceAll("").strip()
                + " Energia " + energy + ", stressz " + stress + "." + (note == null ? "" : " Megjegyzés: " + note));
        }
        for (Map<String, Object> j : list(in, "journal")) {
            LocalDate d = day(weekStart, j);
            String text = (String) j.get("text");
            journal.createEntry(user, d, text, "quickinput");
            rewriteSummary(user, d, old -> old + " Napló: " + text);
        }
        @SuppressWarnings("unchecked")
        Map<String, Object> goal = (Map<String, Object>) in.get("goal");
        if (goal != null) {
            jdbc.update("update goal set title = ?, trajectory = ?, target_weight_kg = ? "
                    + "where created_by = ? and status = 'active'", goal.get("title"), goal.get("trajectory"),
                goal.get("targetKg") == null ? null : new BigDecimal(goal.get("targetKg").toString()), user);
        }
        @SuppressWarnings("unchecked")
        Map<String, Object> event = (Map<String, Object>) in.get("lifeEvent");
        if (event != null) {
            GraphNodeEntity n = graph.createNode(user, GraphNodeEntity.KIND_LIFE_EVENT, (String) event.get("title"));
            n.setOccurredOn(day(weekStart, event));
            nodes.saveAndFlush(n);
        }
        @SuppressWarnings("unchecked")
        Map<String, Object> pattern = (Map<String, Object>) in.get("pattern");
        if (pattern != null) {
            pattern(user, pattern, day(weekStart, pattern));
        }
    }

    /** Rewrites the day's summary; a day left with nothing to say loses its row, a new note creates one. */
    private void rewriteSummary(UUID user, LocalDate d, java.util.function.UnaryOperator<String> change) {
        List<String> old = jdbc.queryForList(
            "select narrative from daily_summary where created_by = ? and summary_date = ?", String.class, user, d);
        String next = change.apply(old.isEmpty() ? "" : old.getFirst()).strip();
        if (next.isEmpty()) {
            delete(user, "summaries", d);
        } else if (!old.isEmpty()) {
            jdbc.update("update daily_summary set narrative = ? where created_by = ? and summary_date = ?",
                next, user, d);
        }
    }

    private void pattern(UUID user, Map<String, Object> p, LocalDate eventDay) {
        var row = patterns.createPattern(user, "eval-" + UUID.randomUUID().toString().substring(0, 8),
            (String) p.get("title"));
        double r = p.get("r") == null ? -0.5 : ((Number) p.get("r")).doubleValue();
        int n = number(p, "n", 14);
        row.setStatus((String) p.getOrDefault("status", "confirmed"));
        row.setR(BigDecimal.valueOf(r));
        row.setN(n);
        row.setConfidence(p.get("confidence") == null ? null : new BigDecimal(p.get("confidence").toString()));
        patterns.save(row);
        Instant at = eventDay.atTime(12, 0).atZone(ModelComparePersonas.BUDAPEST).toInstant()
            .truncatedTo(ChronoUnit.MICROS);
        patternEvents.snapshot(user, row.getId(), r, n, 0.05, at);
    }

    private WorkoutSessionEntity template(UUID user, String label) {
        List<UUID> ids = jdbc.queryForList(
            "select id from workout_session where created_by = ? and day_label = ? and date is null",
            UUID.class, user, label);
        if (ids.isEmpty()) {
            throw new IllegalStateException("No template called " + label);
        }
        return workouts.findById(ids.getFirst()).orElseThrow();
    }

    /** Extra logged sessions: {@code history} is oldest first, the last one lands closest to the case's day. */
    private void addHistory(EvalCase c, UUID user) {
        WorkoutSessionEntity template = null;
        List<ExerciseEntity> own = List.of();
        List<Map<String, Object>> extras = new ArrayList<>(list(c.input(), "exercises"));
        List<Map<String, Object>> main = list(c.input(), "main");
        if (extras.isEmpty() && main.isEmpty()) {
            return;
        }
        template = template(user, (String) c.input().get("template"));
        own = exercises.findByCreatedByAndWorkoutSessionIdInOrderByOrderIndexAsc(user, List.of(template.getId()));
        List<WorkoutSessionEntity> instances = new ArrayList<>();
        int depth = Math.max(main.size(), extras.stream().mapToInt(e -> list(e, "history").size()).max().orElse(0));
        for (int i = depth - 1; i >= 0; i--) {
            instances.add(train.createWorkoutInstance(user, template, c.asOf().minusDays(2 + 3L * i), "completed"));
        }
        if (!main.isEmpty()) {
            sets(user, own.getFirst().getId(), instances, main);
        }
        int order = own.size();
        for (Map<String, Object> extra : extras) {
            ExerciseEntity e = train.createExercise(user, template.getId(), (String) extra.get("name"), order++,
                (String) extra.get("muscle"), "compound", null);
            sets(user, e.getId(), instances, list(extra, "history"));
        }
    }

    private void sets(UUID user, UUID exercise, List<WorkoutSessionEntity> instances,
                      List<Map<String, Object>> history) {
        int offset = instances.size() - history.size();
        for (int i = 0; i < history.size(); i++) {
            Map<String, Object> h = history.get(i);
            for (int set = 0; set < number(h, "sets", 3); set++) {
                train.createLoggedSet(user, exercise, instances.get(offset + i).getId(), set, h.get("kg").toString(),
                    number(h, "reps", 8), number(h, "rir", 2));
            }
        }
    }

    private void profileSignals(EvalCase c, UUID user) {
        Map<String, Object> in = c.input();
        if (Boolean.TRUE.equals(in.get("dropSeeded"))) {
            jdbc.update("delete from decision_entry where created_by = ?", user);
            jdbc.update("delete from knowledge_node where created_by = ?", user);
        }
        for (Map<String, Object> r : list(in, "rollups")) {
            rollup(user, (String) r.get("scope"),
                FeedbackRollupStatsEnvelope.effectiveness(number(r, "up", 0), number(r, "down", 0)));
        }
        @SuppressWarnings("unchecked")
        Map<String, List<Number>> style = (Map<String, List<Number>>) in.get("style");
        if (style != null) {
            Map<String, FeedbackRollupStatsEnvelope.ReasonHistogram> by = new LinkedHashMap<>();
            style.forEach((surface, n) -> by.put(surface, new FeedbackRollupStatsEnvelope.ReasonHistogram(
                n.get(0).intValue(), n.get(1).intValue(), n.get(2).intValue(), n.get(3).intValue())));
            rollup(user, FeedbackRollupEntity.SCOPE_STYLE, FeedbackRollupStatsEnvelope.style(by));
        }
        for (Map<String, Object> d : list(in, "decisions")) {
            int ago = number(d, "daysAgo", 7);
            journal.createReviewedDecision(user, c.asOf().minusDays(ago), (String) d.get("text"),
                number(d, "rating", 3), (String) d.get("outcome"),
                c.asOf().minusDays(Math.max(0, ago - 7)).atTime(9, 0).atZone(ModelComparePersonas.BUDAPEST)
                    .toInstant());
        }
        for (Map<String, Object> n : list(in, "nodes")) {
            graph.createNode(user, (String) n.get("kind"), (String) n.get("title"));
        }
    }

    private void rollup(UUID user, String scope, FeedbackRollupStatsEnvelope stats) {
        FeedbackRollupEntity e = new FeedbackRollupEntity();
        e.setCreatedBy(user);
        e.setScope(scope);
        e.setWindowDays(feedback.windowDays());
        e.setStats(stats);
        e.setComputedAt(Instant.now().truncatedTo(ChronoUnit.MICROS));
        rollups.saveAndFlush(e);
    }
}
