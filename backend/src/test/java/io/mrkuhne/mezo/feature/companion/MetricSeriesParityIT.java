package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.feature.companion.service.MetricSeriesService;
import io.mrkuhne.mezo.feature.habit.entity.HabitDayEntity;
import io.mrkuhne.mezo.feature.habit.repository.HabitDayRepository;
import io.mrkuhne.mezo.feature.meal.entity.MealEntity;
import io.mrkuhne.mezo.feature.meal.repository.MealRepository;
import io.mrkuhne.mezo.feature.medication.entity.MedicationEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseSetEntity;
import io.mrkuhne.mezo.feature.train.entity.SportSessionEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseSetRepository;
import io.mrkuhne.mezo.feature.train.repository.SportSessionRepository;
import io.mrkuhne.mezo.feature.wearable.entity.DailyMetricEntity;
import io.mrkuhne.mezo.feature.wearable.repository.DailyMetricRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.DailyMetricPopulator;
import io.mrkuhne.mezo.support.populator.HabitPopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.MedicationDosePopulator;
import io.mrkuhne.mezo.support.populator.MedicationPopulator;
import io.mrkuhne.mezo.support.populator.MentionPopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import io.mrkuhne.mezo.support.populator.RitualPopulator;
import io.mrkuhne.mezo.support.populator.RunningPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.support.populator.WaterLogPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.io.IOException;
import java.io.InputStream;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.TreeMap;
import java.util.UUID;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

/**
 * The pattern engine, the flags and the life goals all stand on these series, so moving where they read from must not
 * move a number (mezo-r36n9.585). Sixty seeded days, every series, compared with the written-down values; after a
 * wanted change the new values are in {@code target/metric-series-60-days.txt}: read the difference before copying it.
 */
@Transactional
@ActiveProfiles("companion-fake")
class MetricSeriesParityIT extends AbstractIntegrationTest {

    private static final String WRITTEN_DOWN = "/companion/metric-series-60-days.txt";
    private static final LocalDate START = LocalDate.of(2026, 3, 1);
    private static final int DAYS = 60;

    @Autowired private MetricSeriesService series;
    @Autowired private UserPopulator users;
    @Autowired private SleepLogPopulator sleeps;
    @Autowired private WeightLogPopulator weights;
    @Autowired private CheckInPopulator checkIns;
    @Autowired private TrainPopulator train;
    @Autowired private SportSessionRepository sports;
    @Autowired private ExerciseSetRepository sets;
    @Autowired private RunningPopulator runs;
    @Autowired private MealPopulator meals;
    @Autowired private MealRepository mealRepository;
    @Autowired private WaterLogPopulator waters;
    @Autowired private MedicationPopulator medications;
    @Autowired private MedicationDosePopulator doses;
    @Autowired private HabitPopulator habits;
    @Autowired private HabitDayRepository habitDays;
    @Autowired private RitualPopulator rituals;
    @Autowired private PersonPopulator people;
    @Autowired private MentionPopulator mentions;
    @Autowired private DailyMetricPopulator watch;
    @Autowired private DailyMetricRepository watchDays;

    @Test
    void sixtyDaysGiveTheSameSeriesAsBefore() throws IOException {
        UUID owner = users.createUser().getId();
        seed(owner);

        String now = java.util.Arrays.stream(MetricKey.values()).map(metric -> line(owner, metric))
            .collect(Collectors.joining("\n", "", "\n"));

        Files.writeString(Path.of("target", "metric-series-60-days.txt"), now);
        assertThat(now).isEqualTo(writtenDown());
    }

    private String line(UUID owner, MetricKey metric) {
        Map<LocalDate, Double> days = new TreeMap<>(series.series(owner, metric, START.plusDays(5), START.plusDays(DAYS)));
        return metric.name() + ": " + days.entrySet().stream()
            .map(e -> e.getKey().toString().substring(5) + "=" + String.format(Locale.ROOT, "%.4f", e.getValue()))
            .collect(Collectors.joining(" "));
    }

    private static String writtenDown() throws IOException {
        try (InputStream in = MetricSeriesParityIT.class.getResourceAsStream(WRITTEN_DOWN)) {
            return in == null ? "" : new String(in.readAllBytes(), StandardCharsets.UTF_8);
        }
    }

    private void seed(UUID owner) {
        WorkoutSessionEntity template = train.createWorkoutSession(owner,
            train.createMesocycle(owner, "Sorozatok", "active").getId(), "H", "Pull Day", 0, "planned");
        ExerciseEntity row = train.createExercise(owner, template.getId(), "Row", 0);
        ExerciseEntity curl = train.createExercise(owner, template.getId(), "Curl", 1);
        UUID block = runs.createBlock(owner, "Blokk", "active").getId();
        MedicationEntity medication = medications.createMedication(owner);
        UUID anna = people.createPerson(owner, "Anna").getId();
        String habit = habits.pendingDay(owner, START.minusDays(1)).getFirst().getHabitKey();
        String other = habits.pendingDay(owner, START.minusDays(2)).get(1).getHabitKey();
        for (int i = 0; i < DAYS; i++) {
            LocalDate day = START.plusDays(i);
            night(owner, day, i);
            body(owner, day, i);
            checkIn(owner, day, i);
            sport(owner, day, i);
            gym(owner, day, i, template, row, curl);
            food(owner, day, i);
            watch(owner, day, i);
            if (i % 5 == 0) {
                runs.createRunLog(owner, block, 1, "tue-sprint", day, 6, i % 10 == 0 ? null : 5 + i % 4,
                    i % 15 == 0 ? null : 40 + i, null, i % 20 == 5 ? null : 25 + i % 7);
            }
            if (i % 7 == 2) {
                doses.createDose(owner, medication.getId(), day, new BigDecimal(i < 30 ? "2.5" : "5"));
            }
            if (i % 2 == 0) {
                habitRow(owner, day, habit, i % 4 == 0 ? HabitDayEntity.STATUS_DONE : "missed", i % 4 == 0 ? 10 : 0);
                habitRow(owner, day, other, i % 6 == 0 ? HabitDayEntity.STATUS_DONE : HabitDayEntity.STATUS_PENDING,
                    i % 6 == 0 ? 5 : 0);
            }
            if (i % 3 == 1) {
                rituals.closedDay(owner, day);
            }
            for (int m = 0; m < i % 4; m++) {
                mentions.createMention(owner, anna, day.atTime(0, 30 + m).atZone(ZoneId.systemDefault()).toInstant(),
                    "neutral");
            }
        }
    }

    private void night(UUID owner, LocalDate day, int i) {
        if (i % 7 == 3) {
            return;
        }
        String bedtime = switch (i % 4) {
            case 0 -> "23:%02d".formatted(i % 60);
            case 1 -> "0:%02d".formatted(i % 60);
            case 2 -> "22:45";
            default -> i % 11 == 0 ? null : "01:05";
        };
        sleeps.createSleepLog(owner, day, bedtime, i % 9 == 4 ? null : "07:%02d".formatted(i % 60),
            i % 13 == 5 ? null : new BigDecimal("6.25").add(new BigDecimal(i % 5).movePointLeft(1)),
            i % 6 == 1 ? null : 4 + i % 6, i % 4 == 0 ? null : i % 4, null);
    }

    private void body(UUID owner, LocalDate day, int i) {
        if (i % 4 != 2) {
            weights.createWeightLog(owner, day, new BigDecimal("80.00").subtract(new BigDecimal(i).movePointLeft(2)));
        }
        if (i % 10 == 5) {
            weights.createWeightLog(owner, day, new BigDecimal("79.35"));
        }
        if (i % 6 != 4) {
            waters.createWaterLog(owner, day, 400 + 10 * i);
            waters.createWaterLog(owner, day, 250);
        }
    }

    private void checkIn(UUID owner, LocalDate day, int i) {
        checkIns.createCheckIn(owner, day, "08:00", c -> {
            c.setEnergy(1 + i % 10);
            c.setRested(1 + i % 9);
            c.setSoreness(1 + i % 7);
            c.setPain(i % 3 == 0 ? null : i % 3 == 1);
            c.setPainIntensity(i % 3 == 1 ? 1 + i % 8 : null);
            c.setMotivation(i % 5 == 0 ? null : 1 + i % 6);
            c.setHunger(1 + i % 5);
            c.setBody(1 + i % 8);
        });
        if (i % 3 != 2) {
            checkIns.createCheckIn(owner, day, "20:00", c -> {
                c.setEnergy(10 - i % 10);
                c.setStress(1 + i % 10);
                c.setMood(2 + i % 8);
                c.setMental(1 + i % 7);
                c.setCraving(1 + i % 4);
                c.setDigestion(5);
                c.setConnection(1 + i % 10);
                c.setDayRating(1 + i % 5);
                c.setPain(i % 2 == 0 ? Boolean.FALSE : null);
            });
        }
    }

    private void sport(UUID owner, LocalDate day, int i) {
        if (i % 4 == 1) {
            train.createSportSessionWithShoulderStrain(owner, day, 60 + i, i % 8 == 1 ? null : 1 + i % 9);
            train.createSportSessionWithShoulderStrain(owner, day, 20, 3);
        }
        if (i % 6 == 2) {
            train.createSportSession(owner, day, "walking", null, null, "2");
        }
        if (i % 9 == 4) {
            train.createSportSession(owner, day, "cross", null, 5, "7.5");
        }
        if (i % 10 == 0) {
            SportSessionEntity run = train.createSportSession(owner, day, "running", null, null, "6");
            run.setDurationMin(i % 20 == 0 ? 50 : 10);
            sports.saveAndFlush(run);
        }
    }

    private void gym(UUID owner, LocalDate day, int i, WorkoutSessionEntity template, ExerciseEntity row,
        ExerciseEntity curl) {
        if (i % 3 != 0) {
            return;
        }
        WorkoutSessionEntity done = train.createWorkoutInstance(owner, template, day, "completed",
            i % 6 == 0 ? Integer.valueOf(2400 + i) : null);
        if (i % 12 != 3) {
            train.createLoggedSet(owner, row.getId(), done.getId(), 0, "60", 8 + i % 3, 2);
            train.createLoggedSet(owner, row.getId(), done.getId(), 1, "62.5", 8, 1);
            ExerciseSetEntity skipped = train.createLoggedSet(owner, curl.getId(), done.getId(), 0, "20", 12, 1);
            skipped.setSkipped(true);
            sets.saveAndFlush(skipped);
            ExerciseSetEntity warmup = train.createLoggedSet(owner, curl.getId(), done.getId(), 1, "10", 10, 5);
            warmup.setKind("warmup");
            sets.saveAndFlush(warmup);
        }
        train.createFeedback(owner, done.getId(), row.getId(), 3, 1 + i % 4 % 3, 1 + i % 3);
        train.createFeedback(owner, done.getId(), curl.getId(), 2, 1, 3);
    }

    /** Eaten amounts differ from the label's „per”, and one line has no NOVA class and no label values. */
    private void food(UUID owner, LocalDate day, int i) {
        if (i % 8 == 7) {
            return;
        }
        MealEntity lunch = meals.createMealWithItems(owner, day, "lunch",
            day.atTime(LocalTime.of(12, i % 60)).atZone(ZoneId.systemDefault()).toInstant(),
            List.of(new MealPopulator.Line("Rizs", "350", "7", "78", "1", (short) 1),
                new MealPopulator.Line("Keksz", "480", "6", "65", "21", (short) 4)));
        lunch.getItems().get(0).setSnapshotFiberG(new BigDecimal("1.3"));
        lunch.getItems().get(1).setSnapshotFiberG(new BigDecimal("2.0"));
        lunch.getItems().get(1).setSnapshotSugarG(new BigDecimal("30"));
        lunch.getItems().get(1).setSnapshotSaltG(new BigDecimal("0.8"));
        lunch.getItems().get(1).setAmount(new BigDecimal(i % 3 == 0 ? "0.5" : "1"));
        if (i % 5 != 0) {
            lunch.setScore(new BigDecimal(40 + i % 50));
        }
        mealRepository.saveAndFlush(lunch);
        // the day score asks whether a meal was written down in time: a row stamped by this run's clock would move it
        meals.writtenDownAt(lunch, lunch.getLoggedAt());
        if (i % 2 == 0) {
            MealEntity dinner = meals.createMealWithItems(owner, day, "dinner",
                day.atTime(LocalTime.of(19 + i % 4, 15)).atZone(ZoneId.systemDefault()).toInstant(),
                List.of(new MealPopulator.Line("Leves", "120", "8", "10", "4", (short) 2)));
            if (i % 4 == 0) {
                dinner.getItems().getFirst().setSnapshotNova(null);
            }
            dinner.setScore(new BigDecimal(60 + i % 30));
            mealRepository.saveAndFlush(dinner);
            meals.writtenDownAt(dinner, dinner.getLoggedAt());
        }
    }

    private void watch(UUID owner, LocalDate day, int i) {
        if (i % 9 == 8) {
            return;
        }
        DailyMetricEntity worn = watch.createDay(owner, day, i % 11 == 6 ? 0 : 4000 + 100 * i, 50 + i % 9);
        worn.setActiveKcal(i % 7 == 0 ? null : 300 + i);
        worn.setExerciseMin(i % 5 == 0 ? 0 : 20 + i);
        worn.setHrvMs(i % 6 == 0 ? null : new BigDecimal(30 + i % 25));
        watchDays.saveAndFlush(worn);
    }

    private void habitRow(UUID owner, LocalDate day, String key, String status, int xp) {
        HabitDayEntity habit = habits.row(owner, day, key, status);
        habit.setXpAwarded(xp);
        habitDays.saveAndFlush(habit);
    }
}
