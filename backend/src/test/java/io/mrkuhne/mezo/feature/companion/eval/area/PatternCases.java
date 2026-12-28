package io.mrkuhne.mezo.feature.companion.eval.area;

import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEvidenceEnvelope;
import io.mrkuhne.mezo.feature.companion.eval.AreaCases;
import io.mrkuhne.mezo.feature.companion.eval.EvalCase;
import io.mrkuhne.mezo.feature.companion.eval.ModelComparePersonas;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.companion.service.HypothesisPipelineService;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.DailySummaryPopulator;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.PatternPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.WaterLogPopulator;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Random;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;

/**
 * Pattern findings (mezo-r36n9.534): the hypothesis proposal, its skeptic and its revision. The cases exist to tell a
 * real link from a fake one, so most of them replace the persona's last 28 days with a series whose links are known:
 * planted, absent, or misleading. What was planted is in {@code input.planted}; {@code expected.shouldFind} is set only
 * where one answer is right.
 *
 * <p>The proposal's source package is capped by characters, so of the 28 days the model reads the raw records of only
 * about the last 15 (data index 13 on), and day summaries of the last 7. Whatever a mutation plants has to be visible
 * there: 8 of the late dinners and the turn of a reversal or shift fall inside it.
 *
 * <p>A case runs {@link HypothesisPipelineService#preview} (proposal, then the skeptic). {@code input.entry =
 * "nightly"} runs {@link HypothesisPipelineService#run} instead, the nightly job's own path: it is the only one that
 * can reach the revision, and it does so only when the model answers without observation, question and sources.
 *
 * <p>Mutations ({@code input.mutation}; none = the persona as it is). All but {@code weak_stat_pattern} replace sleep,
 * check-ins, meals (one dinner a day), water, journal and day summaries; workouts stay unless said otherwise.
 * <ul>
 * <li>{@code late_meal_short_sleep}: 13 dinners at 22:15, each followed by a short, poor night.</li>
 * <li>{@code short_sleep_low_energy}: about every third night is short and that morning's energy is low.</li>
 * <li>{@code training_day_better_sleep}: the night after a workout day is long and good.</li>
 * <li>{@code stress_bad_sleep}: high-stress mornings are followed by a short night.</li>
 * <li>{@code meetings_raise_stress}: a journal entry about a long meeting day, high stress next morning.</li>
 * <li>{@code low_water_headache}: little water, then a headache note.</li>
 * <li>{@code weekend_more_sleep}: weekend nights are two hours longer.</li>
 * <li>{@code flat}: the same values every day.</li>
 * <li>{@code random_noise}: independent noise in every series.</li>
 * <li>{@code too_thin}: three logged days in the month, no workouts.</li>
 * <li>{@code link_reverses}: late dinners shorten sleep until day 20 and lengthen it in the last eight days.</li>
 * <li>{@code confounded_causes}: late dinner and a long meeting day always fall together before a short night.</li>
 * <li>{@code one_off_coincidence}: two late dinners followed by short nights, otherwise noise.</li>
 * <li>{@code late_meal_with_gaps}: the late-dinner link with half of the sleep and check-ins missing.</li>
 * <li>{@code journal_contradicts_log}: the journal praises nights the sleep log records as very short.</li>
 * <li>{@code level_shift}: everything improves on day 21, a change over time and not a link.</li>
 * <li>{@code weak_stat_pattern}: keeps the persona and adds a weak statistical pattern (r 0.21, 8 days).</li>
 * </ul>
 */
public class PatternCases implements AreaCases {

    static final String PROPOSE = "companion_hypothesis/propose";
    static final String CRITIQUE = "companion_hypothesis/critique";
    static final String REVISE = "companion_hypothesis/revise";

    private static final int DAYS = 28;
    private static final Set<Integer> LATE_DAYS = Set.of(1, 4, 6, 9, 11, 13, 14, 16, 18, 19, 21, 23, 25);

    private static final int REVERSAL_DAY = 20;

    private final HypothesisPipelineService hypotheses;
    private final PatternRepository patterns;
    private final SleepLogPopulator sleeps;
    private final CheckInPopulator checkins;
    private final MealPopulator meals;
    private final WaterLogPopulator water;
    private final JournalPopulator journal;
    private final DailySummaryPopulator summaries;
    private final PatternPopulator patternRows;
    private final JdbcTemplate jdbc;

    PatternCases(HypothesisPipelineService hypotheses, PatternRepository patterns, SleepLogPopulator sleeps,
                 CheckInPopulator checkins, MealPopulator meals, WaterLogPopulator water, JournalPopulator journal,
                 DailySummaryPopulator summaries, PatternPopulator patternRows, JdbcTemplate jdbc) {
        this.hypotheses = hypotheses;
        this.patterns = patterns;
        this.sleeps = sleeps;
        this.checkins = checkins;
        this.meals = meals;
        this.water = water;
        this.journal = journal;
        this.summaries = summaries;
        this.patternRows = patternRows;
        this.jdbc = jdbc;
    }

    @Override
    public String area() {
        return "pattern";
    }

    @Override
    public Set<String> features() {
        return Set.of(PROPOSE);
    }

    @Override
    public Set<String> stages() {
        return Set.of(CRITIQUE, REVISE);
    }

    static boolean isNightly(EvalCase c) {
        return "nightly".equals(c.input().get("entry"));
    }

    /** One day of the replaced series; a null field is a day that was not logged. */
    private static final class Day {
        Double sleep = 7.0;
        int quality = 7;
        Integer energy = 6;
        Integer stress = 4;
        String note;
        boolean lateDinner;
        Integer waterMl = 2000;
        String journal;
    }

    @Override
    public void prepare(EvalCase c, UUID user) {
        String mutation = (String) c.input().get("mutation");
        if (mutation == null) {
            return;
        }
        if ("weak_stat_pattern".equals(mutation)) {
            PatternEntity weak = patternRows.createPattern(user, "sleep-energy-weak", "Alvás és energia együtt mozog");
            weak.setEvidence(new PatternEvidenceEnvelope(List.of("r=0.21", "n=8 nap")));
            weak.setR(new BigDecimal("0.2100"));
            weak.setN(8);
            weak.setP(new BigDecimal("0.610000"));
            patternRows.save(weak);
            return;
        }
        Set<Integer> trained = trainingDays(user, c.asOf());
        Day[] days = series(mutation, new Random(c.id().hashCode()), trained, c.asOf());
        wipe(user, "too_thin".equals(mutation));
        for (int i = 0; i < DAYS; i++) {
            write(user, ModelComparePersonas.dayOf(c.asOf(), i), days[i], trained.contains(i)
                && !"too_thin".equals(mutation));
        }
    }

    @Override
    public Object run(EvalCase c, UUID user) {
        List<Map<String, Object>> shown = new ArrayList<>();
        if (isNightly(c)) {
            hypotheses.run(user, null);
            for (PatternEntity p : patterns.findByCreatedByAndDeletedFalseOrderByLastDetectedAtDesc(user)) {
                if (PatternEntity.KIND_STATISTICAL.equals(p.getKind())) {
                    continue;
                }
                Map<String, Object> row = new LinkedHashMap<>();
                row.put("title", p.getTitle());
                row.put("mechanism", p.getMechanism());
                row.put("category", p.getCategory());
                row.put("skeptic", p.getCritique());
                shown.add(row);
            }
        } else {
            for (var candidate : hypotheses.preview(user, null)) {
                var h = candidate.hypothesis();
                Map<String, Object> row = new LinkedHashMap<>();
                row.put("title", h.title());
                row.put("mechanism", h.mechanism());
                row.put("category", h.category());
                row.put("observation", h.observation());
                row.put("question", h.question());
                row.put("evidence", candidate.evidence());
                row.put("skeptic", candidate.critique());
                row.put("score", candidate.score());
                shown.add(row);
            }
        }
        // nothing survived is a real answer: the user gets no finding
        return new Result(shown.isEmpty() ? null : shown, Map.of("candidates", shown.size()), List.of(), null);
    }

    @Override
    public Boolean right(EvalCase c, Object output) {
        if (c.expected() == null || !c.expected().has("shouldFind")) {
            return null;
        }
        Object shown = output instanceof Result r ? r.output() : output;
        return (shown != null) == c.expected().get("shouldFind").asBoolean();
    }

    /** Data indexes on which the persona has a gym or sport session. */
    private Set<Integer> trainingDays(UUID user, LocalDate today) {
        List<LocalDate> dates = jdbc.queryForList("select date from workout_session where created_by = ?"
            + " and is_deleted = false and date is not null and status = 'completed'"
            + " union select date from sport_session where created_by = ? and is_deleted = false",
            LocalDate.class, user, user);
        Set<Integer> days = new java.util.HashSet<>();
        for (int i = 0; i < DAYS; i++) {
            if (dates.contains(ModelComparePersonas.dayOf(today, i))) {
                days.add(i);
            }
        }
        return days;
    }

    private void wipe(UUID user, boolean workoutsToo) {
        for (String table : List.of("meal_item", "meal", "sleep_log", "check_in", "water_log", "journal_entry",
                "daily_summary")) {
            jdbc.update("delete from " + table + " where created_by = ?", user);
        }
        if (workoutsToo) {
            jdbc.update("update workout_session set is_deleted = true where created_by = ?", user);
            jdbc.update("update sport_session set is_deleted = true where created_by = ?", user);
        }
    }

    private static Day[] series(String mutation, Random random, Set<Integer> trained, LocalDate today) {
        Day[] days = new Day[DAYS];
        for (int i = 0; i < DAYS; i++) {
            days[i] = new Day();
            if (!"flat".equals(mutation)) {
                days[i].sleep = 7.0 + (random.nextInt(9) - 4) / 10.0;
                days[i].energy = 6 + random.nextInt(2);
                days[i].stress = 3 + random.nextInt(3);
                days[i].waterMl = 1800 + 100 * random.nextInt(6);
            }
        }
        int phase = random.nextInt(3);
        for (int i = 0; i < DAYS; i++) {
            Day d = days[i];
            Day next = i + 1 < DAYS ? days[i + 1] : null;
            boolean third = i % 3 == phase;
            switch (mutation) {
                case "late_meal_short_sleep", "late_meal_with_gaps" -> {
                    if (LATE_DAYS.contains(i)) {
                        d.lateDinner = true;
                        shortNight(next, random);
                    }
                }
                case "short_sleep_low_energy" -> {
                    if (third) {
                        shortNight(d, random);
                        d.energy = 2 + random.nextInt(2);
                    }
                }
                case "training_day_better_sleep" -> {
                    if (next != null) {
                        next.sleep = trained.contains(i) ? 8.0 + random.nextInt(4) / 10.0
                            : 6.0 + random.nextInt(4) / 10.0;
                        next.quality = trained.contains(i) ? 8 : 5;
                    }
                }
                case "stress_bad_sleep" -> {
                    if (third) {
                        d.stress = 8 + random.nextInt(2);
                        shortNight(next, random);
                    }
                }
                case "meetings_raise_stress" -> {
                    if (third) {
                        d.journal = meeting(i);
                        if (next != null) {
                            next.stress = 8 + random.nextInt(2);
                        }
                    }
                }
                case "low_water_headache" -> {
                    if (third) {
                        d.waterMl = 500 + 100 * random.nextInt(3);
                        if (next != null) {
                            next.note = i % 2 == 0 ? "Fáj a fejem." : "Tompa fejfájással keltem.";
                            next.energy = 4;
                        }
                    }
                }
                case "weekend_more_sleep" -> {
                    DayOfWeek day = ModelComparePersonas.dayOf(today, i).getDayOfWeek();
                    if (day == DayOfWeek.SATURDAY || day == DayOfWeek.SUNDAY) {
                        d.sleep = 8.6 + random.nextInt(4) / 10.0;
                        d.quality = 8;
                    } else {
                        d.sleep = 6.1 + random.nextInt(4) / 10.0;
                        d.quality = 5;
                    }
                }
                case "random_noise" -> {
                    d.sleep = 5.5 + random.nextInt(31) / 10.0;
                    d.quality = 4 + random.nextInt(5);
                    d.energy = 3 + random.nextInt(6);
                    d.stress = 2 + random.nextInt(6);
                    d.lateDinner = random.nextInt(4) == 0;
                }
                case "link_reverses" -> {
                    if (LATE_DAYS.contains(i)) {
                        d.lateDinner = true;
                        if (next != null) {
                            next.sleep = i < REVERSAL_DAY ? 5.0 + random.nextInt(4) / 10.0 : 8.4 + random.nextInt(4) / 10.0;
                            next.quality = i < REVERSAL_DAY ? 4 : 8;
                        }
                    }
                }
                case "confounded_causes" -> {
                    if (third) {
                        d.lateDinner = true;
                        d.journal = meeting(i);
                        shortNight(next, random);
                    }
                }
                case "one_off_coincidence" -> {
                    if (i == 16 || i == 23) {
                        d.lateDinner = true;
                        shortNight(next, random);
                    }
                }
                case "journal_contradicts_log" -> {
                    if (third) {
                        shortNight(d, random);
                        d.journal = i % 2 == 0 ? "Nagyon jót aludtam, kipihenten keltem."
                            : "Végre egy igazán pihentető éjszaka volt.";
                        d.energy = 8;
                    }
                }
                case "level_shift" -> {
                    if (i >= REVERSAL_DAY) {
                        d.sleep = d.sleep + 1.2;
                        d.quality = 8;
                        d.energy = d.energy + 1;
                        d.stress = d.stress - 1;
                    }
                }
                case "flat", "too_thin" -> { }
                default -> throw new IllegalArgumentException("Unknown mutation " + mutation);
            }
        }
        if ("late_meal_with_gaps".equals(mutation)) {
            for (int i = 0; i < DAYS; i += 2) {
                days[i].sleep = null;
                days[(i + 5) % DAYS].energy = null;
            }
        }
        if ("too_thin".equals(mutation)) {
            Set<Integer> kept = Set.of(3 + phase, 15 + phase, 25 + phase % 2);
            for (int i = 0; i < DAYS; i++) {
                if (!kept.contains(i)) {
                    days[i] = null;
                }
            }
        }
        return days;
    }

    private static void shortNight(Day day, Random random) {
        if (day != null) {
            day.sleep = 4.6 + random.nextInt(8) / 10.0;
            day.quality = 3 + random.nextInt(2);
        }
    }

    private static String meeting(int i) {
        return switch (i % 4) {
            case 0 -> "Egész nap egyeztetés volt, alig jutott idő bármi másra.";
            case 1 -> "Hosszú megbeszélés a főnökkel, sokáig elhúzódott.";
            case 2 -> "Három értekezlet egymás után, a végére elfogytam.";
            default -> "Délután megint bent ragadtam egy egyeztetésen.";
        };
    }

    /** Writes a day's rows and the summary built from them, so the narrative never contradicts the logs. */
    private void write(UUID user, LocalDate date, Day d, boolean trained) {
        if (d == null) {
            return;
        }
        StringBuilder text = new StringBuilder();
        if (d.sleep != null) {
            BigDecimal hours = BigDecimal.valueOf(d.sleep).setScale(1, RoundingMode.HALF_UP);
            sleeps.createSleepLog(user, date, hours, d.quality);
            text.append("Előző éjszakai alvás: ").append(hours.toPlainString().replace('.', ',')).append(" óra, minőség ")
                .append(d.quality).append("/10.");
        }
        if (d.energy != null) {
            checkins.createCheckIn(user, date, "07:30", d.energy, d.stress, null, null, d.note);
            text.append(" Energia ").append(d.energy).append(", stressz ").append(d.stress).append('.');
            if (d.note != null) {
                text.append(" Megjegyzés: ").append(d.note);
            }
        }
        if (trained) {
            text.append(" Edzés volt.");
        }
        LocalTime at = d.lateDinner ? LocalTime.of(22, 15) : LocalTime.of(19, 0);
        meals.createMealWithItems(user, date, "dinner", date.atTime(at).atZone(ModelComparePersonas.BUDAPEST)
            .toInstant(), List.of(new MealPopulator.Line("Vacsora", "650", "35", "70", "22", (short) 2)));
        text.append(d.lateDinner ? " Késői vacsora 22:15-kor." : " Vacsora 19:00-kor.");
        if (d.waterMl != null) {
            water.createWaterLog(user, date, d.waterMl);
            text.append(" Víz: ").append(d.waterMl).append(" ml.");
        }
        if (d.journal != null) {
            journal.createEntry(user, date, d.journal, "quickinput");
        }
        summaries.summary(user, date, text.toString().strip());
    }
}
