package io.mrkuhne.mezo.feature.lifelog;

import io.mrkuhne.mezo.feature.biometrics.checkin.entity.PainRegion;
import io.mrkuhne.mezo.feature.habit.repository.HabitDefRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.season.SeasonFixture;
import io.mrkuhne.mezo.feature.season.service.SeasonService;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity;
import io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity;
import io.mrkuhne.mezo.feature.train.entity.ReadinessChoiceEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.support.populator.BiometricProfilePopulator;
import io.mrkuhne.mezo.support.populator.CalendarEventPopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.DailyMetricPopulator;
import io.mrkuhne.mezo.support.populator.DayClosePopulator;
import io.mrkuhne.mezo.support.populator.DayMarkerPopulator;
import io.mrkuhne.mezo.support.populator.ExperimentDayPopulator;
import io.mrkuhne.mezo.support.populator.ExperimentPopulator;
import io.mrkuhne.mezo.support.populator.HabitPopulator;
import io.mrkuhne.mezo.support.populator.IntakeDayMarkPopulator;
import io.mrkuhne.mezo.support.populator.IntentionPopulator;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.LifeGoalPopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.MedicationDosePopulator;
import io.mrkuhne.mezo.support.populator.MedicationPopulator;
import io.mrkuhne.mezo.support.populator.MentionPopulator;
import io.mrkuhne.mezo.support.populator.NeedsPopulator;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import io.mrkuhne.mezo.support.populator.PlannedSkipPopulator;
import io.mrkuhne.mezo.support.populator.ProtocolPopulator;
import io.mrkuhne.mezo.support.populator.ReadinessChoicePopulator;
import io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator;
import io.mrkuhne.mezo.support.populator.RitualPopulator;
import io.mrkuhne.mezo.support.populator.RunningPopulator;
import io.mrkuhne.mezo.support.populator.SleepGoalPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.DaytimeSleepPopulator;
import io.mrkuhne.mezo.support.populator.SupplementIntakePopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.support.populator.WaterLogPopulator;
import io.mrkuhne.mezo.support.populator.WearableWorkoutPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.Collections;
import java.util.EnumMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Consumer;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.test.context.TestComponent;
import org.springframework.context.annotation.Import;

/**
 * One saved example of every kind of fact and of every state the owner can have (mezo-r36n9.585, spec §6, G4). A new
 * {@link FactType} or {@link StandingType} needs its example here; {@code SkiTest} fails until it has one.
 *
 * <p>All of them are on the owner's real today: a timetable does not exist on the days before it was made.
 */
@TestComponent
@Import({DayClosePopulator.class, DayMarkerPopulator.class, ExperimentDayPopulator.class, IntakeDayMarkPopulator.class})
@RequiredArgsConstructor
public class FactSamples {

    public static final ZoneId ZONE = ZoneId.of("Europe/Budapest");

    private final UserPopulator users;
    private final BiometricProfilePopulator profiles;
    private final SeasonService seasons;
    private final TrainPopulator train;
    private final RunningPopulator running;
    private final MealPopulator meals;
    private final WaterLogPopulator water;
    private final IntakeDayMarkPopulator intakeMarks;
    private final PantryItemPopulator pantry;
    private final SupplementIntakePopulator supplements;
    private final ProtocolPopulator protocols;
    private final MedicationPopulator medications;
    private final MedicationDosePopulator doses;
    private final WeightLogPopulator weights;
    private final SleepLogPopulator sleeps;
    private final DaytimeSleepPopulator daytimeSleeps;
    private final SleepGoalPopulator sleepGoals;
    private final CheckInPopulator checkIns;
    private final WearableWorkoutPopulator watchWorkouts;
    private final DailyMetricPopulator dailyMetrics;
    private final CalendarEventPopulator calendar;
    private final PlannedSkipPopulator plannedSkips;
    private final RecoveryPeriodPopulator recoveries;
    private final ReadinessChoicePopulator readiness;
    private final JournalPopulator journal;
    private final IntentionPopulator intentions;
    private final HabitPopulator habits;
    private final HabitDefRepository habitDefs;
    private final RitualPopulator rituals;
    private final DayClosePopulator dayCloses;
    private final DayMarkerPopulator dayMarkers;
    private final NeedsPopulator needs;
    private final PersonPopulator people;
    private final MentionPopulator mentions;
    private final ExperimentPopulator experiments;
    private final ExperimentDayPopulator experimentDays;
    private final LifeGoalPopulator lifeGoals;

    /** How each kind is logged; the day is the owner's today. */
    public Map<FactType, Consumer<UUID>> facts(LocalDate today) {
        Map<FactType, Consumer<UUID>> samples = new EnumMap<>(FactType.class);
        samples.put(FactType.MEAL, o -> meals.createMealWithItems(o, today, "lunch", at(today, 12, 40), List.of(
            new MealPopulator.Line("Csirkemell", "320", "40", "0", "8", (short) 1))));
        samples.put(FactType.INTAKE_MARK, o -> intakeMarks.mark(o, today, "INCOMPLETE"));
        samples.put(FactType.WATER, o -> water.createWaterLog(o, today, 700));
        samples.put(FactType.SUPPLEMENT, o -> supplements.createIntake(o,
            pantry.createSupplement(o, "Cink").getId(), today, "evening"));
        samples.put(FactType.MEDICATION, o -> doses.createDoseAt(o, medications.createMedication(o).getId(), today,
            at(today, 8, 5), new BigDecimal("6.0")));
        samples.put(FactType.WEIGHT, o -> weights.createWeightLog(o, today, new BigDecimal("81.2"), null));
        samples.put(FactType.SLEEP, o -> sleeps.createSleepLog(o, today, new BigDecimal("7.0"), 8));
        samples.put(FactType.DAYTIME_SLEEP, o -> daytimeSleeps.createDaytimeSleep(o, today, "15:20", "17:05", 95));
        samples.put(FactType.CHECK_IN, o -> checkIns.createCheckIn(o, today, "08:00", c -> {
            c.setEnergy(6);
            c.setPain(true);
            c.setPainRegions(List.of(PainRegion.values()[0]));
            c.setPainIntensity(4);
        }));
        // the skiing nobody planned, which the evening text did not know about (mezo-r36n9.581)
        samples.put(FactType.SPORT, o -> train.createSportSession(o, today, "skiing", null, null, "6.0"));
        samples.put(FactType.GYM, o -> gym(o, today));
        samples.put(FactType.RUN, o -> running.createRunLog(o, running.createBlock(o, "Régi blokk", "archived").getId(),
            1, "w1-sprint", today, 6, 8, 60, null, 30));
        samples.put(FactType.WATCH_WORKOUT, o -> watchWorkouts.createWorkout(o, "hk-" + o, today, "Cycling",
            at(today, 6, 0), at(today, 6, 32)));
        samples.put(FactType.DAILY_METRIC, o -> dailyMetrics.createDay(o, today, 8432, 58));
        samples.put(FactType.CALENDAR_EVENT, o -> calendar.createEvent(o, today, "Megbeszélés", at(today, 10, 0),
            at(today, 11, 30)));
        samples.put(FactType.SPORT_EVENT, o -> train.createSportEvent(o, today, "21:00", 45));
        samples.put(FactType.PLANNED_SESSION, o -> train.createScheduleSlot(o, dow(today), "19:30", 90, "training"));
        samples.put(FactType.SKIP, o -> plannedSkips.create(o, today, PlannedSkipEntity.Kind.GYM, null, null, null,
            PlannedSkipEntity.Reason.TIRED));
        samples.put(FactType.RECOVERY, o -> recoveries.release(recoveries.open(o, PlannedSkipEntity.Reason.ILLNESS,
            today.minusDays(1), RecoveryPeriodEntity.Estimate.FEW_DAYS), today, true));
        samples.put(FactType.JOURNAL, o -> journal.createEntry(o, today, "Ma nehezen indult.", "quickinput"));
        samples.put(FactType.GRATITUDE, o -> journal.createGratitude(o, today, "A reggeli csend.", "recovery"));
        samples.put(FactType.DECISION, o -> journal.createReviewedDecision(o, today.minusDays(40), "Korábban fekszem", 4,
            "bevált", at(today, 9, 30)));
        samples.put(FactType.INTENTION, o -> intentions.focus(o, today, "Türelem"));
        samples.put(FactType.HABIT, o -> {
            habits.row(o, today.minusDays(60), "x", "pending"); // the catalogue comes with the first row
            habits.row(o, today, habitDefs.findByCreatedByAndDeletedFalseOrderByPositionAsc(o).getFirst().getHabitKey(),
                "done");
        });
        samples.put(FactType.RITUAL, o -> rituals.closedDay(o, today));
        samples.put(FactType.DAY_CLOSE, o -> dayCloses.close(o, today, 4, 6, "Korán lefeküdni", "partial"));
        samples.put(FactType.DAY_MARKER, o -> dayMarkers.marker(o, today, "ALCOHOL", 2));
        samples.put(FactType.NEEDS, o -> needs.needsDay(o, today, new int[] {70, 50, 80, 40, 60, 90}, 3, false, 0, 0));
        samples.put(FactType.MENTION, o -> mentions.createMention(o, people.createPerson(o, "Anna").getId(),
            at(today, 18, 0), "positive"));
        samples.put(FactType.EXPERIMENT_DAY, o -> experimentDays.day(o,
            experiments.active(o, "sleep_quality", "up", today.minusDays(2), 14).getId(), today, true));
        samples.put(FactType.DAY_ADJUSTMENT, o -> readiness.createChoice(o, today, ReadinessChoiceEntity.Choice.LIGHTEN));
        return Collections.unmodifiableMap(samples);
    }

    /** What holds for longer than a day. */
    public Map<StandingType, Consumer<UUID>> standing(LocalDate today) {
        Map<StandingType, Consumer<UUID>> samples = new EnumMap<>(StandingType.class);
        samples.put(StandingType.PROFILE, profiles::create);
        samples.put(StandingType.GOAL, o -> { }); // the season below brings its own goal
        samples.put(StandingType.TARGETS, o -> { }); // everybody has a daily target
        samples.put(StandingType.SEASON, o -> {
            weights.createWeightLog(o, today.minusDays(1), new BigDecimal("84.0"));
            seasons.activate(o, seasons.create(o, SeasonFixture.draft()).getId());
        });
        samples.put(StandingType.MESOCYCLE, train::createActiveMeso);
        samples.put(StandingType.RUNNING_BLOCK, o -> running.createBlockAnchored(o, today, 4, 1, 1, dow(today), "07:00"));
        samples.put(StandingType.TRAINING_TIMES, o -> train.createGymSlot(o, dow(today), "18:15"));
        samples.put(StandingType.PROTOCOL, o -> protocols.createProtocolItem(o, protocols.createActiveProtocol(o).getId(),
            pantry.createSupplement(o, "Magnézium").getId(), "bedtime", null));
        samples.put(StandingType.MEDICATION, medications::createMedication);
        samples.put(StandingType.SLEEP_GOAL, o -> { }); // the season sets it
        samples.put(StandingType.LIFE_GOALS, o -> lifeGoals.sleepPillar(lifeGoals.goal(o, "active")));
        samples.put(StandingType.CREED, o -> intentions.creed(o, "Lassan, de minden nap."));
        samples.put(StandingType.WEIGHT_TREND, o -> weights.createWeightLog(o, today.minusDays(20),
            new BigDecimal("83.1")));
        samples.put(StandingType.RECOVERY, o -> recoveries.open(o, PlannedSkipEntity.Reason.STOMACH, today,
            RecoveryPeriodEntity.Estimate.FEW_DAYS));
        samples.put(StandingType.CAPACITY, o -> { }); // worked out for every day
        return Collections.unmodifiableMap(samples);
    }

    public UUID owner() {
        return users.createUser("facts-" + UUID.randomUUID() + "@mezo.local").getId();
    }

    private void gym(UUID owner, LocalDate today) {
        WorkoutSessionEntity template = train.createTemplateDay(owner,
            train.createMesocycle(owner, "Régi blokk", "archived").getId(), "Push A");
        UUID bench = train.createExercise(owner, template.getId(), "Fekvenyomás", 0).getId();
        UUID done = train.createWorkoutInstance(owner, template, today, "completed").getId();
        train.createExerciseSetFull(owner, bench, done, 0, new BigDecimal("80"), 8, false);
    }

    private static int dow(LocalDate day) {
        return day.getDayOfWeek().getValue() - 1;
    }

    private static Instant at(LocalDate day, int hour, int minute) {
        return day.atTime(LocalTime.of(hour, minute)).atZone(ZONE).toInstant();
    }
}
