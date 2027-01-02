package io.mrkuhne.mezo.feature.train;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.GymExerciseInput;
import io.mrkuhne.mezo.api.dto.MesoDay;
import io.mrkuhne.mezo.api.dto.MesoDayInput;
import io.mrkuhne.mezo.api.dto.MesoPlanGenerateRequest;
import io.mrkuhne.mezo.api.dto.MesoTemplateResponse;
import io.mrkuhne.mezo.api.dto.MesoTemplateStartRequest;
import io.mrkuhne.mezo.api.dto.MesoTemplateUpsertRequest;
import io.mrkuhne.mezo.api.dto.WorkoutExerciseChangeRequest.ScopeEnum;
import io.mrkuhne.mezo.api.dto.WorkoutExerciseChangeRequest;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseSetEntity;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseSetRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.feature.train.service.ExerciseHistoryResolver;
import io.mrkuhne.mezo.feature.train.service.MesoPlanGeneratorService;
import io.mrkuhne.mezo.feature.train.service.MesoTemplateService;
import io.mrkuhne.mezo.feature.train.service.SlotHistory.DayBest;
import io.mrkuhne.mezo.api.dto.RecordBaselineDay;
import io.mrkuhne.mezo.feature.train.service.SlotHistory.Instance;
import io.mrkuhne.mezo.feature.train.service.SlotHistory.Scope;
import io.mrkuhne.mezo.feature.train.service.SlotHistory.Source;
import io.mrkuhne.mezo.feature.train.service.SlotHistory;
import io.mrkuhne.mezo.feature.train.service.SlotHistoryResolver.Slot;
import io.mrkuhne.mezo.feature.train.service.SlotHistoryResolver;
import io.mrkuhne.mezo.feature.train.service.TrainService;
import io.mrkuhne.mezo.feature.train.service.WorkoutExerciseChangeService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.MesoTemplatePopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import jakarta.persistence.EntityManager;
import jakarta.persistence.EntityManagerFactory;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.UUID;
import org.hibernate.SessionFactory;
import org.hibernate.stat.Statistics;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/** The per-day history of an exercise trained on several days of a block (mezo-r36n9.235, spec §5.1–§5.4). */
class SlotHistoryResolverIT extends AbstractIntegrationTest {

    private static final int MAX_AGE = 56;
    private static final String PULL = "Húzódzkodás";
    private static final String OTHER = "Bicepsz hajlítás";

    @Autowired private SlotHistoryResolver resolver;
    @Autowired private TrainPopulator train;
    @Autowired private MesoTemplatePopulator mesoTemplates;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private TrainService trainService;
    @Autowired private MesoTemplateService mesoTemplateService;
    @Autowired private MesoPlanGeneratorService generatorService;
    @Autowired private WorkoutExerciseChangeService changeService;
    @Autowired private ExerciseRepository exerciseRepository;
    @Autowired private WorkoutSessionRepository sessionRepository;
    @Autowired private ExerciseSetRepository setRepository;
    @Autowired private ExerciseHistoryResolver historyResolver;
    @Autowired private EntityManager entityManager;
    @Autowired private EntityManagerFactory entityManagerFactory;
    @Autowired private PlatformTransactionManager transactionManager;

    private UUID owner;
    private MesocycleEntity block;
    private WorkoutSessionEntity monday;
    private WorkoutSessionEntity thursday;
    private ExerciseEntity mondayRow;
    private ExerciseEntity thursdayRow;

    @BeforeEach
    void setUp() {
        owner = databasePopulator.populateUser("slot-history@test.local");
        block = train.createActiveMeso(owner);
        monday = day(block, "Hét", 0);
        thursday = day(block, "Csü", 1);
        mondayRow = row(monday, PULL);
        thursdayRow = row(thursday, PULL);
    }

    private WorkoutSessionEntity day(MesocycleEntity meso, String label, int order) {
        return train.createWorkoutSession(owner, meso.getId(), label, "gym", order, "active");
    }

    private ExerciseEntity row(WorkoutSessionEntity day, String name) {
        return train.createExercise(owner, day.getId(), name, 0);
    }

    /** A completed instance of {@code day} with one working set on {@code ex}. */
    private WorkoutSessionEntity done(WorkoutSessionEntity day, ExerciseEntity ex, int daysAgo, String kg, int reps) {
        WorkoutSessionEntity instance =
            train.createWorkoutInstance(owner, day, LocalDate.now().minusDays(daysAgo), "completed");
        train.createLoggedSet(owner, ex.getId(), instance.getId(), 0, kg, reps, 1);
        return instance;
    }

    private SlotHistory load(WorkoutSessionEntity day, ExerciseEntity ex) {
        return resolver.load(owner, List.of(new Slot(day, ex))).get(ex.getId());
    }

    private ExerciseEntity liveRow(UUID dayId, String name) {
        return exerciseRepository.findByCreatedByAndWorkoutSessionIdInOrderByOrderIndexAsc(owner, List.of(dayId))
            .stream().filter(e -> e.getName().equals(name)).findFirst().orElseThrow();
    }

    private void replaceDay(UUID mesoId, UUID dayId, String... names) {
        trainService.replaceDayExercises(owner, mesoId, dayId, Arrays.stream(names)
            .map(n -> GymExerciseInput.builder().name(n).muscle("back").warmupSets(1).workingSets(3)
                .repMin(6).repMax(8).targetRIR(1).type(GymExerciseInput.TypeEnum.COMPOUND).build())
            .toList());
    }

    private static WorkoutExerciseChangeRequest swap(String name, ScopeEnum scope, UUID replaces) {
        return WorkoutExerciseChangeRequest.builder()
            .name(name).muscle("back").type(WorkoutExerciseChangeRequest.TypeEnum.COMPOUND)
            .warmupSets(1).workingSets(3).repMin(6).repMax(8).targetRIR(1)
            .scope(scope).replacesExerciseId(replaces).build();
    }

    private static void assertBest(SlotHistory.Best best, String kg, int reps) {
        assertThat(best).isNotNull();
        assertThat(best.weightKg()).isEqualByComparingTo(kg);
        assertThat(best.reps()).isEqualTo(reps);
    }

    /** The current day's record: its entry in {@code days}. */
    private static SlotHistory.Best dayBest(SlotHistory h) {
        return h.days().stream().filter(DayBest::current).findFirst().orElseThrow().best();
    }

    private static void assertOwnRecord(SlotHistory h, String kg, int reps) {
        assertThat(h.scope()).isEqualTo(Scope.DAY);
        assertThat(h.source()).isEqualTo(Source.DAY);
        assertThat(h.reference()).isEqualTo(h.day()).isNotEmpty();
        assertBest(dayBest(h), kg, reps);
    }

    private static void assertFirstOnDay(SlotHistory h, int sharedInstances) {
        assertThat(h.scope()).isEqualTo(Scope.DAY);
        assertThat(h.source()).isEqualTo(Source.FIRST_ON_DAY);
        assertThat(h.noStepUp()).isTrue();
        assertThat(h.day()).isEmpty();
        assertThat(h.shared()).hasSize(sharedInstances);
        assertThat(h.reference()).isEqualTo(h.shared());
        assertThat(dayBest(h)).isNull();
    }

    // ── §5.1 what identifies the day ────────────────────────────────────────────

    @Test
    void sameRangeDaysStayApart() {
        WorkoutSessionEntity onMonday = done(monday, mondayRow, 4, "80", 8);
        WorkoutSessionEntity onThursday = done(thursday, thursdayRow, 1, "70", 8);

        var all = resolver.load(owner, List.of(new Slot(monday, mondayRow), new Slot(thursday, thursdayRow)));
        SlotHistory mon = all.get(mondayRow.getId());
        SlotHistory thu = all.get(thursdayRow.getId());

        assertOwnRecord(mon, "80", 8);
        assertOwnRecord(thu, "70", 8);
        assertThat(mon.reference()).extracting(Instance::id).containsExactly(onMonday.getId());
        assertThat(thu.reference()).extracting(Instance::id).containsExactly(onThursday.getId());
        assertThat(mon.shared()).extracting(Instance::id).containsExactly(onThursday.getId(), onMonday.getId());
        assertThat(mon.days()).extracting(DayBest::dayLabel).containsExactly("Hét", "Csü");
        assertThat(mon.toBaseline().getDays()).extracting(RecordBaselineDay::getWorkout).containsOnlyNulls();
        assertThat(thu.days()).extracting(DayBest::current).containsExactly(false, true);
        assertBest(thu.allTimeBest(), "80", 8);
    }

    @Test
    void dayEditKeepsTheRecord() {
        done(monday, mondayRow, 4, "80", 8);
        done(thursday, thursdayRow, 1, "70", 8);

        replaceDay(block.getId(), monday.getId(), PULL, OTHER);
        ExerciseEntity edited = liveRow(monday.getId(), PULL);
        assertThat(edited.getId()).isNotEqualTo(mondayRow.getId());
        assertOwnRecord(load(monday, edited), "80", 8);

        replaceDay(block.getId(), monday.getId(), OTHER);
        replaceDay(block.getId(), monday.getId(), OTHER, PULL);
        assertOwnRecord(load(monday, liveRow(monday.getId(), PULL)), "80", 8);
    }

    @Test
    void reorderKeepsTheRecord() {
        row(monday, OTHER);
        done(monday, mondayRow, 4, "80", 8);
        done(thursday, thursdayRow, 1, "70", 8);

        replaceDay(block.getId(), monday.getId(), OTHER, PULL);

        ExerciseEntity moved = liveRow(monday.getId(), PULL);
        assertThat(moved.getOrderIndex()).isEqualTo(1);
        assertOwnRecord(load(monday, moved), "80", 8);
    }

    @Test
    void rearrangedDayKeepsIt() {
        done(monday, mondayRow, 4, "80", 8);
        done(thursday, thursdayRow, 1, "70", 8);

        // The same writes as BlockDayArrangeService: label and order change, the day row stays.
        monday.setDayLabel("Pén");
        monday.setOrderIndex(1);
        train.save(monday);
        thursday.setOrderIndex(0);
        train.save(thursday);

        SlotHistory h = load(monday, mondayRow);
        assertOwnRecord(h, "80", 8);
        assertThat(h.days()).extracting(DayBest::dayLabel).containsExactly("Csü", "Pén");
    }

    @Test
    void copiedDayIsFirstOnDay() {
        done(monday, mondayRow, 4, "80", 8);
        WorkoutSessionEntity copy = day(block, "Szo", 2);

        assertFirstOnDay(load(copy, row(copy, PULL)), 1);
    }

    @Test
    void droppedDayIsSharedHistoryOnly() {
        WorkoutSessionEntity saturday = day(block, "Szo", 2);
        ExerciseEntity saturdayRow = row(saturday, PULL);
        WorkoutSessionEntity dropped = done(saturday, saturdayRow, 3, "90", 5);
        done(monday, mondayRow, 4, "80", 8);
        done(thursday, thursdayRow, 1, "70", 8);
        exerciseRepository.delete(saturdayRow);
        sessionRepository.delete(saturday);

        SlotHistory h = load(monday, mondayRow);

        assertOwnRecord(h, "80", 8);
        assertThat(h.days()).extracting(DayBest::templateSessionId)
            .containsExactly(monday.getId(), thursday.getId());
        assertThat(h.shared()).extracting(Instance::id).contains(dropped.getId());
        assertBest(h.allTimeBest(), "90", 5);
    }

    @Test
    void newBlockIsFirstOnDay() {
        done(monday, mondayRow, 9, "80", 8);
        done(thursday, thursdayRow, 8, "70", 8);
        trainService.closeMesocycle(owner, block.getId(), null);

        UUID templateId = mesoTemplates.template(owner).getId();
        UUID started = start(templateId);
        assertBothDaysAreFirst(started, 2);

        UUID restarted = mesoTemplateService.restart(owner, started, false).getId();
        assertBothDaysAreFirst(restarted, 3);

        UUID rerunTemplate = mesoTemplateService.rerun(owner, restarted).getTemplateId();
        trainService.closeMesocycle(owner, restarted, null);
        assertBothDaysAreFirst(start(rerunTemplate), 4);
    }

    /** The wizard's path: the generated draft, with the exercise on two of its days, is saved and started. */
    @Test
    void generatedBlockIsFirstOnDay() {
        done(monday, mondayRow, 9, "80", 8);
        done(thursday, thursdayRow, 8, "70", 8);
        trainService.closeMesocycle(owner, block.getId(), null);

        MesoTemplateUpsertRequest draft = generatorService.generate(owner, MesoPlanGenerateRequest.builder()
            .daysOfWeek(new LinkedHashSet<>(List.of("Hét", "Csü"))).weeks(6).build()).getTemplate();
        List<MesoDayInput> trainingDays = draft.getDays().stream() // the draft lists the rest days too
            .filter(d -> !d.getExercises().isEmpty()).toList();
        assertThat(trainingDays).hasSize(2);
        trainingDays.forEach(d -> d.getExercises().getFirst().name(PULL).catalogId(null));

        assertStartedDaysAreFirst(mesoTemplateService.create(owner, draft).getId());
    }

    /** There is no server-side duplicate: the client sends a template's own plan back as a new template. */
    @Test
    void duplicatedBlockIsFirstOnDay() {
        done(monday, mondayRow, 9, "80", 8);
        done(thursday, thursdayRow, 8, "70", 8);
        UUID sourceId = mesoTemplateService.rerun(owner, block.getId()).getTemplateId();
        trainService.closeMesocycle(owner, block.getId(), null);

        MesoTemplateResponse source = mesoTemplateService.list(owner).stream()
            .filter(t -> t.getId().equals(sourceId)).findFirst().orElseThrow();
        UUID copyId = mesoTemplateService.create(owner, MesoTemplateUpsertRequest.builder()
            .title(source.getTitle() + " (másolat)").weeks(source.getWeeks())
            .phaseCurve(source.getPhaseCurve().stream()
                .map(c -> MesoTemplateUpsertRequest.PhaseCurveEnum.fromValue(c.getValue())).toList())
            .days(source.getDays().stream().map(SlotHistoryResolverIT::copyOf).toList())
            .build()).getId();

        assertThat(copyId).isNotEqualTo(sourceId);
        assertStartedDaysAreFirst(copyId);
    }

    private static MesoDayInput copyOf(MesoDay day) {
        return MesoDayInput.builder().day(day.getDay()).type(day.getType()).muscle(day.getMuscle())
            .exercises(day.getExercises().stream().map(e -> GymExerciseInput.builder()
                .name(e.getName()).muscle(e.getMuscle()).catalogId(e.getCatalogId())
                .warmupSets(e.getWarmupSets()).workingSets(e.getWorkingSets())
                .repMin(e.getRepMin()).repMax(e.getRepMax()).targetRIR(e.getTargetRIR())
                .type(GymExerciseInput.TypeEnum.fromValue(e.getType().getValue())).build()).toList())
            .build();
    }

    /** The block started from the template plans the exercise on two new days: neither has a record. */
    private void assertStartedDaysAreFirst(UUID templateId) {
        List<WorkoutSessionEntity> days = sessionRepository
            .findByCreatedByAndMesocycleIdInOrderByOrderIndexAsc(owner, List.of(start(templateId))).stream()
            .filter(d -> exerciseRepository.findByCreatedByAndWorkoutSessionIdInOrderByOrderIndexAsc(
                owner, List.of(d.getId())).stream().anyMatch(e -> e.getName().equals(PULL)))
            .toList();
        assertThat(days).hasSize(2).extracting(WorkoutSessionEntity::getId)
            .doesNotContain(monday.getId(), thursday.getId());
        for (WorkoutSessionEntity d : days) {
            SlotHistory h = load(d, liveRow(d.getId(), PULL));
            assertFirstOnDay(h, 2);
            assertBest(h.allTimeBest(), "80", 8);
            assertThat(h.days()).extracting(DayBest::templateSessionId)
                .containsExactly(days.get(0).getId(), days.get(1).getId());
        }
    }

    private UUID start(UUID templateId) {
        return mesoTemplateService.start(owner, templateId, MesoTemplateStartRequest.builder()
            .startDate(LocalDate.now()).status(MesoTemplateStartRequest.StatusEnum.ACTIVE).build()).getId();
    }

    /** Both days of the run repeat the exercise and have no record; afterwards the first day is trained once. */
    private void assertBothDaysAreFirst(UUID runId, int sharedInstances) {
        List<WorkoutSessionEntity> days = sessionRepository
            .findByCreatedByAndMesocycleIdInOrderByOrderIndexAsc(owner, List.of(runId));
        assertThat(days).hasSize(2);
        for (WorkoutSessionEntity d : days) {
            replaceDay(runId, d.getId(), PULL);
        }
        for (WorkoutSessionEntity d : days) {
            SlotHistory h = load(d, liveRow(d.getId(), PULL));
            assertFirstOnDay(h, sharedInstances);
            assertThat(h.days()).extracting(DayBest::templateSessionId)
                .containsExactly(days.get(0).getId(), days.get(1).getId());
        }
        done(days.get(0), liveRow(days.get(0).getId(), PULL), 0, "60", 8);
    }

    @Test
    void movedAndOtherDaySessionsBelongToTheirTemplate() {
        WorkoutSessionEntity moved = done(monday, mondayRow, 0, "80", 8);
        moved.setDayLabel("Csü");
        moved.setOrderIndex(1);
        train.save(moved);
        done(thursday, thursdayRow, 2, "70", 8);

        SlotHistory mon = load(monday, mondayRow);
        assertOwnRecord(mon, "80", 8);
        assertThat(mon.days()).extracting(DayBest::dayLabel).containsExactly("Hét", "Csü");
        assertOwnRecord(load(thursday, thursdayRow), "70", 8);
    }

    @Test
    void customCountsOnlyForAllTime() {
        WorkoutSessionEntity onMonday = done(monday, mondayRow, 5, "80", 8);
        done(thursday, thursdayRow, 4, "70", 8);
        WorkoutSessionEntity custom = train.createCustomTemplateDay(owner, "Saját");
        ExerciseEntity customRow = row(custom, PULL);
        WorkoutSessionEntity extra = done(custom, customRow, 1, "120", 3);
        // Defensive: a custom workout carrying the block's id is still not one of its days.
        WorkoutSessionEntity linked = train.createCustomTemplateDay(owner, "Saját 2");
        linked.setMesocycleId(block.getId());
        train.save(linked);
        done(linked, row(linked, PULL), 2, "110", 3);

        SlotHistory mon = load(monday, mondayRow);
        assertOwnRecord(mon, "80", 8);
        assertThat(mon.reference()).extracting(Instance::id).containsExactly(onMonday.getId());
        assertThat(mon.days()).extracting(DayBest::templateSessionId)
            .containsExactly(monday.getId(), thursday.getId());
        assertThat(mon.shared()).hasSize(4);
        assertThat(mon.shared().get(0).id()).isEqualTo(extra.getId());
        assertBest(mon.allTimeBest(), "120", 3);

        SlotHistory own = load(custom, customRow);
        assertThat(own.scope()).isEqualTo(Scope.SHARED);
        assertThat(own.reference()).hasSize(4);
        assertThat(load(linked, liveRow(linked.getId(), PULL)).scope()).isEqualTo(Scope.SHARED);
    }

    @Test
    void dayWithoutBlockIsShared() {
        WorkoutSessionEntity legacy = train.createWorkoutSession(owner, null, "Hét", "gym", 0, "active");
        WorkoutSessionEntity legacyOther = train.createWorkoutSession(owner, null, "Csü", "gym", 1, "active");
        ExerciseEntity legacyRow = row(legacy, PULL);
        done(legacy, legacyRow, 4, "80", 8);
        done(legacyOther, row(legacyOther, PULL), 1, "70", 8);

        SlotHistory h = load(legacy, legacyRow);

        assertThat(h.scope()).isEqualTo(Scope.SHARED);
        assertThat(h.source()).isEqualTo(Source.SHARED);
        assertThat(h.reference()).hasSize(2);
        assertThat(h.days()).isEmpty();
        assertBest(h.allTimeBest(), "80", 8);
    }

    @Test
    void swapForTodayUsesTheTemplateDay() {
        ExerciseEntity old = row(monday, OTHER);
        exerciseRepository.delete(mondayRow);
        done(monday, old, 7, "30", 10);
        done(thursday, thursdayRow, 4, "70", 8);
        WorkoutSessionEntity running = train.createWorkoutInstance(owner, monday, LocalDate.now(), "active");
        UUID swappedId = changeService.change(owner, running.getId(), swap(PULL, ScopeEnum.TODAY, old.getId()))
            .getExerciseId();
        ExerciseEntity swapped = exerciseRepository.findById(swappedId).orElseThrow();
        assertThat(swapped.getWorkoutSessionId()).isEqualTo(running.getId());

        assertFirstOnDay(load(monday, swapped), 1);

        train.createLoggedSet(owner, swappedId, running.getId(), 0, "85", 6, 1);
        running = sessionRepository.findById(running.getId()).orElseThrow();
        running.setStatus("completed");
        train.save(running);
        SlotHistory h = load(monday, swapped);
        assertOwnRecord(h, "85", 6);
        assertThat(h.days()).extracting(DayBest::templateSessionId)
            .containsExactly(monday.getId(), thursday.getId());
        assertOwnRecord(load(thursday, thursdayRow), "70", 8);
    }

    @Test
    void swapForBlockHasItsOwnSlot() {
        ExerciseEntity old = row(monday, OTHER);
        exerciseRepository.delete(mondayRow);
        done(monday, old, 7, "30", 10);
        done(thursday, thursdayRow, 4, "70", 8);
        WorkoutSessionEntity running = train.createWorkoutInstance(owner, monday, LocalDate.now(), "active");

        changeService.change(owner, running.getId(), swap(PULL, ScopeEnum.MESO, old.getId()));

        SlotHistory h = load(monday, liveRow(monday.getId(), PULL));
        assertFirstOnDay(h, 1);
        assertBest(h.allTimeBest(), "70", 8);
    }

    @Test
    void sameIdentityTwiceSharesTheSlot() {
        ExerciseEntity second = row(monday, PULL);
        WorkoutSessionEntity instance = done(monday, mondayRow, 4, "80", 8);
        train.createLoggedSet(owner, second.getId(), instance.getId(), 1, "85", 5, 1);
        done(thursday, thursdayRow, 1, "70", 8);

        var all = resolver.load(owner, List.of(new Slot(monday, mondayRow), new Slot(monday, second)));

        for (ExerciseEntity ex : List.of(mondayRow, second)) {
            SlotHistory h = all.get(ex.getId());
            assertOwnRecord(h, "85", 5);
            assertThat(h.day()).singleElement().satisfies(i -> assertThat(i.sets()).hasSize(2));
        }
    }

    @Test
    void renameWithoutCatalogIsNew() {
        done(monday, mondayRow, 4, "80", 8);
        done(thursday, thursdayRow, 1, "70", 8);

        replaceDay(block.getId(), monday.getId(), "Széles húzódzkodás");
        replaceDay(block.getId(), thursday.getId(), "Széles húzódzkodás");

        SlotHistory h = load(monday, liveRow(monday.getId(), "Széles húzódzkodás"));
        assertFirstOnDay(h, 0);
        assertThat(h.allTimeBest()).isNull();
    }

    // ── §5.2 when an exercise is split by day ───────────────────────────────────

    @Test
    void oneDayIsShared() {
        exerciseRepository.delete(thursdayRow);
        done(monday, mondayRow, 4, "80", 8);

        SlotHistory h = load(monday, mondayRow);

        assertThat(h.scope()).isEqualTo(Scope.SHARED);
        assertThat(h.source()).isEqualTo(Source.SHARED);
        assertThat(h.noStepUp()).isFalse();
        assertThat(h.reference()).hasSize(1);
        assertThat(h.days()).isEmpty();
        assertBest(h.allTimeBest(), "80", 8);
    }

    @Test
    void staysDayAfterTheOtherRowIsRemoved() {
        done(monday, mondayRow, 4, "80", 8);
        done(thursday, thursdayRow, 5, "70", 8);

        replaceDay(block.getId(), monday.getId(), OTHER);

        SlotHistory h = load(thursday, thursdayRow);
        assertOwnRecord(h, "70", 8);
        assertThat(h.days()).extracting(DayBest::templateSessionId)
            .containsExactly(monday.getId(), thursday.getId());
        assertBest(h.days().get(0).best(), "80", 8);
    }

    @Test
    void staysDayAfterTheOtherDayIsDropped() {
        done(monday, mondayRow, 4, "80", 8);
        done(thursday, thursdayRow, 5, "70", 8);

        exerciseRepository.delete(mondayRow);
        sessionRepository.delete(monday);

        SlotHistory h = load(thursday, thursdayRow);
        assertOwnRecord(h, "70", 8);
        assertThat(h.days()).extracting(DayBest::templateSessionId).containsExactly(thursday.getId());
    }

    @Test
    void splitIsLimitedToItsOwnBlock() {
        done(monday, mondayRow, 9, "80", 8);
        done(thursday, thursdayRow, 8, "70", 8);
        MesocycleEntity next = train.createMesocycle(owner, "Következő", "planned");
        WorkoutSessionEntity only = day(next, "Hét", 0);
        ExerciseEntity onlyRow = row(only, PULL);

        // Both in one request: the two blocks' days must not mix, and the split is not about the active block.
        var all = resolver.load(owner, List.of(new Slot(only, onlyRow), new Slot(monday, mondayRow)));

        assertThat(all.get(onlyRow.getId()).scope()).isEqualTo(Scope.SHARED);
        assertThat(all.get(onlyRow.getId()).reference()).hasSize(2);
        assertOwnRecord(all.get(mondayRow.getId()), "80", 8);
        assertThat(all.get(mondayRow.getId()).days()).hasSize(2);
    }

    // ── §5.3 where last time and the weight come from ───────────────────────────

    @Test
    void firstOnDay() {
        done(thursday, thursdayRow, 2, "70", 8);
        // An open workout on the day does not make it trained.
        WorkoutSessionEntity open = train.startInstance(owner, monday.getId());
        train.createLoggedSet(owner, mondayRow.getId(), open.getId(), 0, "85", 8, 1);

        SlotHistory h = load(monday, mondayRow);

        assertFirstOnDay(h, 1);
        assertBest(h.allTimeBest(), "70", 8);
    }

    @Test
    void lag28IsDay() {
        done(thursday, thursdayRow, 2, "70", 8);
        done(monday, mondayRow, 30, "80", 8);

        assertOwnRecord(load(monday, mondayRow), "80", 8);
    }

    @Test
    void lag29IsStale() {
        WorkoutSessionEntity newest = done(thursday, thursdayRow, 2, "70", 8);
        done(monday, mondayRow, 31, "80", 8);

        SlotHistory h = load(monday, mondayRow);

        assertThat(h.scope()).isEqualTo(Scope.DAY);
        assertThat(h.source()).isEqualTo(Source.DAY_STALE);
        assertThat(h.noStepUp()).isTrue();
        assertThat(h.reference()).isEqualTo(h.shared());
        assertThat(h.reference().get(0).id()).isEqualTo(newest.getId());
        assertThat(h.day()).hasSize(1);
    }

    @Test
    void equallyOldDaysAreNotStale() {
        done(monday, mondayRow, 92, "80", 8);
        done(thursday, thursdayRow, 90, "70", 8);

        assertOwnRecord(load(monday, mondayRow), "80", 8);
        assertOwnRecord(load(thursday, thursdayRow), "70", 8);
    }

    @Test
    void trainedAgainIsDay() {
        done(monday, mondayRow, 60, "80", 8);
        done(thursday, thursdayRow, 2, "70", 8);
        assertThat(load(monday, mondayRow).source()).isEqualTo(Source.DAY_STALE);

        WorkoutSessionEntity again = done(monday, mondayRow, 0, "75", 8);

        SlotHistory h = load(monday, mondayRow);
        assertOwnRecord(h, "80", 8);
        assertThat(h.reference().get(0).id()).isEqualTo(again.getId());
    }

    @Test
    void missingInstanceDateIsNotStale() {
        done(thursday, thursdayRow, 0, "70", 8);
        WorkoutSessionEntity undated = train.createWorkoutInstance(owner, monday, null, "completed");
        train.createLoggedSet(owner, mondayRow.getId(), undated.getId(), 0, "80", 8, 1);
        assertOwnRecord(load(monday, mondayRow), "80", 8);

        // The other way round: the undated workout is the newest shared one, the day's own is old.
        WorkoutSessionEntity friday = day(block, "Pén", 2);
        ExerciseEntity fridayRow = row(friday, PULL);
        done(friday, fridayRow, 60, "65", 8);
        assertThat(load(friday, fridayRow).source()).isEqualTo(Source.DAY);
    }

    @Test
    void referenceReadsOnlyTheSourcesInstances() {
        done(thursday, thursdayRow, 1, "70", 8);
        WorkoutSessionEntity onMonday = done(monday, mondayRow, 4, "50", 12);
        snapshotRange(onMonday, 10, 12);

        // The day wins over another day's instance at the row's own 6–8 range.
        var own = historyResolver.reference(load(monday, mondayRow), mondayRow, LocalDate.now(), MAX_AGE);
        assertThat(own.sets()).singleElement()
            .satisfies(s -> assertThat(s.getWorkoutSessionId()).isEqualTo(onMonday.getId()));
        assertThat(own.refRepMin()).isEqualTo(10);
        assertThat(own.refRepMax()).isEqualTo(12);
        assertThat(own.sameRange()).isFalse();
    }

    @Test
    void sharedReferenceMatchesTheOldOne() {
        exerciseRepository.delete(thursdayRow);
        snapshotRange(done(monday, mondayRow, 1, "50", 12), 10, 12);
        WorkoutSessionEntity sameRange = done(monday, mondayRow, 8, "80", 8);
        ExerciseSetEntity technique = techniqueSet(mondayRow, sameRange, 1, "90", 8);

        SlotHistory h = load(monday, mondayRow);
        for (int maxAge : new int[] {MAX_AGE, 5}) {
            var old = historyResolver.reference(owner, mondayRow, LocalDate.now(), maxAge);
            var fresh = historyResolver.reference(h, mondayRow, LocalDate.now(), maxAge);
            assertThat(fresh.sets()).extracting(ExerciseSetEntity::getId)
                .containsExactlyElementsOf(old.sets().stream().map(ExerciseSetEntity::getId).toList());
            assertThat(fresh.sets()).hasSize(1).noneMatch(s -> s.getTechnique() != null);
            assertThat(List.of(fresh.refRepMin(), fresh.refRepMax(), fresh.sameRange()))
                .isEqualTo(List.of(old.refRepMin(), old.refRepMax(), old.sameRange()));
        }
        // Technique sets leave the progression reference only: the instance keeps them for records and last time.
        assertThat(h.reference().get(1).sets()).extracting(ExerciseSetEntity::getId).contains(technique.getId());
    }

    /** The technique is written at insert only, so it is set before the first save. */
    private ExerciseSetEntity techniqueSet(ExerciseEntity ex, WorkoutSessionEntity instance, int index, String kg,
        int reps) {
        ExerciseSetEntity s = train.set("working", new BigDecimal(kg), reps, 0);
        s.setCreatedBy(owner);
        s.setExerciseId(ex.getId());
        s.setWorkoutSessionId(instance.getId());
        s.setSetIndex(index);
        s.setTechnique("drop");
        return setRepository.saveAndFlush(s);
    }

    private void snapshotRange(WorkoutSessionEntity instance, int min, int max) {
        for (ExerciseSetEntity s : setRepository
                .findByCreatedByAndWorkoutSessionIdOrderByCreatedAtAsc(owner, instance.getId())) {
            s.setTargetRepMin(min);
            s.setTargetRepMax(max);
            setRepository.saveAndFlush(s);
        }
    }

    // ── §5.4 records ────────────────────────────────────────────────────────────

    @Test
    void heaviestThenReps() {
        done(thursday, thursdayRow, 1, "60", 8);
        done(monday, mondayRow, 2, "80", 6);
        done(monday, mondayRow, 9, "80", 8);
        done(monday, mondayRow, 16, "75", 12);

        SlotHistory h = load(monday, mondayRow);

        assertBest(dayBest(h), "80", 8);
        assertBest(h.allTimeBest(), "80", 8);
        assertThat(dayBest(h).date()).isEqualTo(LocalDate.now().minusDays(9));
    }

    @Test
    void equalBestKeepsTheEarlierDate() {
        done(thursday, thursdayRow, 1, "80", 8);
        done(monday, mondayRow, 2, "80", 8);
        done(monday, mondayRow, 9, "80.00", 8);

        SlotHistory h = load(monday, mondayRow);

        assertThat(dayBest(h).date()).isEqualTo(LocalDate.now().minusDays(9));
        assertThat(h.allTimeBest().date()).isEqualTo(LocalDate.now().minusDays(9));
    }

    @Test
    void missingInstanceDateUsesTheSetsOwnDate() {
        WorkoutSessionEntity undated = train.createWorkoutInstance(owner, monday, null, "completed");
        LocalDate doneOn = LocalDate.now().minusDays(5);
        train.createLoggedSet(owner, mondayRow.getId(), undated.getId(), 0, "80", 8, 1,
            doneOn.atTime(12, 0).atZone(ZoneId.systemDefault()).toInstant());

        assertThat(load(monday, mondayRow).allTimeBest().date()).isEqualTo(doneOn);
    }

    @Test
    void zeroKgCountsMissingWeightDoesNot() {
        WorkoutSessionEntity bodyweight =
            train.createWorkoutInstance(owner, monday, LocalDate.now().minusDays(2), "completed");
        train.createExerciseSetFull(owner, mondayRow.getId(), bodyweight.getId(), 0, null, 20, false);
        done(thursday, thursdayRow, 1, "0", 10);

        SlotHistory mon = load(monday, mondayRow);
        assertThat(mon.source()).isEqualTo(Source.DAY); // it is still the day's history
        assertThat(dayBest(mon)).isNull();
        assertBest(mon.allTimeBest(), "0", 10);
        assertBest(dayBest(load(thursday, thursdayRow)), "0", 10);
    }

    @Test
    void techniqueMainPartCounts() {
        done(thursday, thursdayRow, 1, "60", 8);
        techniqueSet(mondayRow, done(monday, mondayRow, 2, "80", 8), 1, "90", 5);

        SlotHistory h = load(monday, mondayRow);

        assertBest(dayBest(h), "90", 5);
        assertBest(h.allTimeBest(), "90", 5);
    }

    @Test
    void staleDayKeepsItsRecord() {
        done(monday, mondayRow, 60, "80", 8);
        done(thursday, thursdayRow, 1, "70", 8);

        SlotHistory h = load(monday, mondayRow);

        assertThat(h.source()).isEqualTo(Source.DAY_STALE);
        assertBest(dayBest(h), "80", 8);
    }

    @Test
    void dayBestNeverExceedsAllTime() {
        done(thursday, thursdayRow, 1, "70", 8);
        done(monday, mondayRow, 40, "80", 8);
        done(monday, mondayRow, 2, "75", 8);

        for (SlotHistory h : resolver.load(owner,
                List.of(new Slot(monday, mondayRow), new Slot(thursday, thursdayRow))).values()) {
            assertBest(h.allTimeBest(), "80", 8);
            assertThat(h.days()).hasSize(2).allSatisfy(d ->
                assertThat(d.best().weightKg()).isLessThanOrEqualTo(h.allTimeBest().weightKg()));
        }
    }

    @Test
    void openDeletedAndForeignDataNeverCount() {
        done(thursday, thursdayRow, 1, "70", 8);
        done(monday, mondayRow, 2, "80", 8);

        // Each one counts until it is reopened or deleted, so the filter is what removes it.
        WorkoutSessionEntity reopened = done(monday, mondayRow, 0, "120", 8);
        assertBest(load(monday, mondayRow).allTimeBest(), "120", 8);
        reopened.setStatus("active");
        train.save(reopened);
        assertOnlyTheTwoCount();

        WorkoutSessionEntity deleted = done(monday, mondayRow, 1, "130", 8);
        assertBest(load(monday, mondayRow).allTimeBest(), "130", 8);
        sessionRepository.delete(sessionRepository.findById(deleted.getId()).orElseThrow());
        assertOnlyTheTwoCount();

        WorkoutSessionEntity emptied = done(monday, mondayRow, 1, "140", 8);
        assertBest(load(monday, mondayRow).allTimeBest(), "140", 8);
        setRepository.deleteAll(setRepository
            .findByCreatedByAndWorkoutSessionIdOrderByCreatedAtAsc(owner, emptied.getId()));
        assertOnlyTheTwoCount();

        // Another user's workout, even when it points at this day and this exercise row.
        UUID stranger = databasePopulator.populateUser("slot-stranger@test.local");
        WorkoutSessionEntity foreign =
            train.createWorkoutInstance(stranger, monday, LocalDate.now(), "completed");
        train.createLoggedSet(stranger, mondayRow.getId(), foreign.getId(), 0, "150", 8, 1);
        assertOnlyTheTwoCount();
    }

    private void assertOnlyTheTwoCount() {
        SlotHistory h = load(monday, mondayRow);
        assertThat(h.shared()).hasSize(2);
        assertOwnRecord(h, "80", 8);
        assertBest(h.allTimeBest(), "80", 8);
    }

    @Test
    void skippedAndWarmupsNeverCount() {
        done(thursday, thursdayRow, 1, "70", 8);
        WorkoutSessionEntity real = done(monday, mondayRow, 2, "80", 8);
        train.createExerciseSetFull(owner, mondayRow.getId(), real.getId(), 1, new BigDecimal("120"), 8, true);
        warmup(real, 2, "130");
        // An instance with nothing but those is no instance at all.
        WorkoutSessionEntity empty = train.createWorkoutInstance(owner, monday, LocalDate.now(), "completed");
        warmup(empty, 0, "140");
        train.createExerciseSetFull(owner, mondayRow.getId(), empty.getId(), 1, new BigDecimal("150"), 8, true);
        train.createExerciseSetFull(owner, mondayRow.getId(), empty.getId(), 2, new BigDecimal("160"), null, false);

        assertOnlyTheTwoCount();
        assertThat(load(monday, mondayRow).day()).extracting(Instance::id).containsExactly(real.getId());
    }

    private void warmup(WorkoutSessionEntity instance, int index, String kg) {
        ExerciseSetEntity s =
            train.createLoggedSet(owner, mondayRow.getId(), instance.getId(), index, kg, 8, 1);
        s.setKind("warmup");
        setRepository.saveAndFlush(s);
    }

    // ── the number of reads ─────────────────────────────────────────────────────

    @Test
    void queryCountDoesNotGrowWithExercises() {
        List<Slot> slots = new ArrayList<>();
        for (int i = 0; i < 8; i++) {
            ExerciseEntity onMonday = row(monday, "Gyakorlat " + i);
            ExerciseEntity onThursday = row(thursday, "Gyakorlat " + i);
            done(monday, onMonday, 4, "80", 8);
            done(thursday, onThursday, 1, "70", 8);
            slots.add(new Slot(monday, onMonday));
        }
        Statistics statistics = entityManagerFactory.unwrap(SessionFactory.class).getStatistics();
        boolean wasEnabled = statistics.isStatisticsEnabled();
        statistics.setStatisticsEnabled(true);
        try {
            long none = statementsFor(statistics, List.of());
            long one = statementsFor(statistics, slots.subList(0, 1));
            long eight = statementsFor(statistics, slots);

            assertThat(none).isZero();
            assertThat(eight).isEqualTo(one);
            assertThat(one).isEqualTo(4);
        } finally {
            statistics.setStatisticsEnabled(wasEnabled);
        }
    }

    /** The statements of one {@code load} on an empty persistence context; every slot must come back day-split. */
    private long statementsFor(Statistics statistics, List<Slot> slots) {
        return new TransactionTemplate(transactionManager).execute(tx -> {
            entityManager.clear();
            statistics.clear();
            var all = resolver.load(owner, slots);
            long statements = statistics.getPrepareStatementCount();
            assertThat(all).hasSize(slots.size());
            assertThat(all.values()).allSatisfy(h -> assertOwnRecord(h, "80", 8));
            return statements;
        });
    }
}
