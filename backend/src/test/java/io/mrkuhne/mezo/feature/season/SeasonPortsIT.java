package io.mrkuhne.mezo.feature.season;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.goal.engine.service.GoalEngineService;
import io.mrkuhne.mezo.feature.goal.entity.GoalEntity;
import io.mrkuhne.mezo.feature.goal.entity.GoalPrescriptionJson;
import io.mrkuhne.mezo.feature.goal.repository.GoalRepository;
import io.mrkuhne.mezo.feature.season.entity.SeasonDraftJson;
import io.mrkuhne.mezo.feature.season.port.SeasonGoalPort;
import io.mrkuhne.mezo.feature.season.port.SeasonSleepPort;
import io.mrkuhne.mezo.feature.season.port.SeasonTrainPort;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.BiometricProfilePopulator;
import io.mrkuhne.mezo.support.populator.GoalPopulator;
import io.mrkuhne.mezo.support.populator.SleepGoalPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.transaction.annotation.Transactional;

/** Boop B6 Évad (mezo-r36n9.16): the season's ports into goal, train and sleep write through the owning services. */
@Transactional
class SeasonPortsIT extends AbstractIntegrationTest {

    @Autowired private SeasonTrainPort trainPort;
    @Autowired private SeasonSleepPort sleepPort;
    @Autowired private SeasonGoalPort goalPort;
    @Autowired private GoalRepository goalRepository;
    @Autowired private GoalEngineService engine;
    @Autowired private GoalPopulator goalPopulator;
    @Autowired private TrainPopulator trainPopulator;
    @Autowired private WeightLogPopulator weightLogPopulator;
    @Autowired private BiometricProfilePopulator profilePopulator;
    @Autowired private SleepGoalPopulator sleepGoalPopulator;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private io.mrkuhne.mezo.feature.train.repository.GymScheduleSlotRepository gymRepo;
    @Autowired private io.mrkuhne.mezo.feature.train.repository.SportScheduleSlotRepository sportRepo;

    @Test
    void replaceSlotsRecomputesGoal() {
        UUID owner = databasePopulator.populateUser("season-ports@test.local");
        profilePopulator.create(owner);
        LocalDate today = LocalDate.now();
        weightLogPopulator.createWeightLog(owner, today.minusDays(1), new BigDecimal("84.0"));
        GoalEntity goal = goalPopulator.createGoalFull(owner, today.minusWeeks(1), today.plusWeeks(7), null, null, null, null);
        for (int d : new int[] {0, 1, 3, 4}) {
            trainPopulator.createGymSlot(owner, d, "17:30");
        }
        engine.evaluate(owner, goal.getId());
        goalRepository.flush();
        int before = GoalPrescriptionJson.currentSegment(
            goalRepository.findById(goal.getId()).orElseThrow().getPrescription(), 2).kcal();

        trainPort.replaceSlots(owner, draft(List.of(0, 1, 2, 3, 4)));
        goalRepository.flush();

        int after = GoalPrescriptionJson.currentSegment(
            goalRepository.findById(goal.getId()).orElseThrow().getPrescription(), 2).kcal();
        assertThat(after).isGreaterThan(before);
        assertThat(trainPort.currentSchedule(owner).gymDays()).containsExactly(0, 1, 2, 3, 4);
        assertThat(trainPort.currentSchedule(owner).gymTime()).isEqualTo("17:30");
        assertThat(goalPort.liveActive(owner)).map(SeasonGoalPort.GoalView::id).contains(goal.getId());
    }

    @Test
    void setTargetMinutesKeepsAnchor() {
        UUID owner = databasePopulator.populateUser("season-ports-sleep@test.local");
        sleepGoalPopulator.goal(owner, 450, "WAKE", "06:30", 15);

        sleepPort.setTargetMinutes(owner, 486);

        SeasonSleepPort.SleepGoal g = sleepPort.get(owner);
        assertThat(g.targetMinutes()).isEqualTo(486);
        assertThat(g.anchor()).isEqualTo("WAKE");
        assertThat(g.anchorTime()).isEqualTo("06:30");
        assertThat(g.isSet()).isTrue();
    }


    @Test
    void replaceSlotsKeepsEachDaysOwnTimeUnlessTheTimeIsChanged() {
        UUID owner = databasePopulator.populateUser("season-ports-times@test.local");
        trainPopulator.createGymSlot(owner, 0, "17:30");
        trainPopulator.createGymSlot(owner, 5, "10:00");
        assertThat(trainPort.currentSchedule(owner).gymTime()).isNull(); // mixed times → no single time

        trainPort.replaceSlots(owner, draftAt(List.of(0, 2, 5), null));
        assertThat(times(owner)).containsExactly("0@17:30", "2@17:30", "5@10:00");

        trainPort.replaceSlots(owner, draftAt(List.of(0, 2, 5), "07:00")); // an explicit new time moves them all
        assertThat(times(owner)).containsExactly("0@07:00", "2@07:00", "5@07:00");
        assertThat(trainPort.currentSchedule(owner).gymTime()).isEqualTo("07:00");
    }

    /** A Rutin approve writes back what the draft holds: two sports, each with its own hour, kind and place. */
    @Test
    void replaceSlotsKeepsTwoSportsWithTheirOwnHoursKindAndPlace() {
        UUID owner = databasePopulator.populateUser("season-ports-sport@test.local");

        trainPort.replaceSlots(owner, sportDraft(
            new SeasonDraftJson.SportSlot(0, "18:00", 120, "volleyball", "match", "Sportcsarnok", "hard"),
            new SeasonDraftJson.SportSlot(2, "06:30", 45, "running", "training", null, null)));

        assertThat(sport(owner)).containsExactly("0@18:00 120 volleyball match Sportcsarnok hard",
            "2@06:30 45 running training null null");
        assertThat(trainPort.currentSchedule(owner).sport()).first()
            .isEqualTo(new SeasonDraftJson.SportSlot(0, "18:00", 120, "volleyball", "match", "Sportcsarnok", "hard"));
    }

    @Test
    void replaceSlotsKeepsBothSlotsOfOneSportOnOneDay() {
        UUID owner = databasePopulator.populateUser("season-ports-twice@test.local");

        trainPort.replaceSlots(owner, sportDraft(
            new SeasonDraftJson.SportSlot(5, "10:00", 90, "volleyball", "training", "A terem", null),
            new SeasonDraftJson.SportSlot(5, "18:00", 120, "volleyball", "match", "B terem", null)));

        assertThat(sport(owner)).containsExactly("5@10:00 90 volleyball training A terem null",
            "5@18:00 120 volleyball match B terem null");

        // an older app sends the two without their kind and place: each takes its own back, by its hour
        trainPort.replaceSlots(owner, sportDraft(new SeasonDraftJson.SportSlot(5, "10:00", 90, "volleyball"),
            new SeasonDraftJson.SportSlot(5, "18:00", 120, "volleyball")));

        assertThat(sport(owner)).containsExactly("5@10:00 90 volleyball training A terem null",
            "5@18:00 120 volleyball match B terem null");
    }

    @Test
    void replaceSlotsFallsBackToTodaysKindAndPlaceWhenTheDraftHasNone() {
        UUID owner = databasePopulator.populateUser("season-ports-old@test.local");
        trainPopulator.createScheduleSlot(owner, 1, "18:00", 120, "match");

        trainPort.replaceSlots(owner, sportDraft(new SeasonDraftJson.SportSlot(1, "19:00", 120, "volleyball"),
            new SeasonDraftJson.SportSlot(3, "19:00", 60, "volleyball")));

        assertThat(sport(owner)).containsExactly("1@19:00 120 volleyball match BVSC csarnok közepes",
            "3@19:00 60 volleyball training null null");
    }

    /** A draft that names the kind knows the whole slot: a place he cleared stays cleared. */
    @Test
    void replaceSlotsClearsThePlaceWhenTheDraftNamesTheKindWithoutOne() {
        UUID owner = databasePopulator.populateUser("season-ports-clear@test.local");
        trainPopulator.createScheduleSlot(owner, 1, "18:00", 120, "match");

        trainPort.replaceSlots(owner,
            sportDraft(new SeasonDraftJson.SportSlot(1, "18:00", 120, "volleyball", "match", null, null)));

        assertThat(sport(owner)).containsExactly("1@18:00 120 volleyball match null null");
    }

    private List<String> sport(UUID owner) {
        return sportRepo.findByCreatedByAndDeletedFalseOrderByDayOfWeekAscTimeAsc(owner).stream()
            .map(s -> "%d@%s %d %s %s %s %s".formatted(s.getDayOfWeek(), s.getTime(), s.getDurationMin(), s.getSport(),
                s.getKind(), s.getLocation(), s.getIntensityLabel())).toList();
    }

    private static SeasonDraftJson sportDraft(SeasonDraftJson.SportSlot... slots) {
        return new SeasonDraftJson("Évad", "cut", null, null, null, LocalDate.now(), 8, List.of(), null, List.of(slots),
            null, List.of(), null);
    }

    private List<String> times(UUID owner) {
        return gymRepo.findByCreatedByAndDeletedFalseOrderByDayOfWeekAscTimeAsc(owner).stream()
            .map(g -> g.getDayOfWeek() + "@" + g.getTime()).toList();
    }

    private static SeasonDraftJson draftAt(List<Integer> gymDays, String gymTime) {
        return new SeasonDraftJson("Évad", "cut", null, null, null, LocalDate.now(), 8, gymDays, gymTime, List.of(),
            null, List.of(), null);
    }

    private static SeasonDraftJson draft(List<Integer> gymDays) {
        return new SeasonDraftJson("Évad", "cut", null, null, null, LocalDate.now(), 8, gymDays, null, List.of(),
            null, List.of(), null);
    }
}
