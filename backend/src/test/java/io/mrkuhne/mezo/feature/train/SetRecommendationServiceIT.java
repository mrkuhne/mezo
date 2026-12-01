package io.mrkuhne.mezo.feature.train;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.PrescribedSet;
import io.mrkuhne.mezo.api.dto.ProgressionSignal;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseSetEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.service.Prescription;
import io.mrkuhne.mezo.feature.train.service.SetRecommendationService;
import io.mrkuhne.mezo.feature.train.service.SetRecommendationService.PrescribeOptions;
import io.mrkuhne.mezo.feature.train.service.SlotHistory;
import io.mrkuhne.mezo.feature.train.service.SlotHistory.Source;
import io.mrkuhne.mezo.feature.train.service.SlotHistoryResolver;
import io.mrkuhne.mezo.feature.train.service.StyleContext;
import io.mrkuhne.mezo.feature.train.service.TrainingStyle;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.NullSource;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;

class SetRecommendationServiceIT extends AbstractIntegrationTest {

    @Autowired SetRecommendationService svc;
    @Autowired TrainPopulator train;

    @Test
    void testPrescribe_shouldSeedFromAnchor_whenNoHistory() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Fekvenyomás", "chest", "compound");
        ex.setAnchorWeightKg(BigDecimal.valueOf(60));
        train.save(ex);

        Prescription p = svc.prescribe(owner, ex, false);

        // 2 warmup + 3 working; working weight = anchor 60
        assertThat(p.sets()).hasSize(5);
        assertThat(p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WARMUP)).hasSize(2);
        var work = p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WORKING).toList();
        assertThat(work).hasSize(3);
        assertThat(work.get(0).getTargetWeightKg()).isEqualByComparingTo(BigDecimal.valueOf(60));
        assertThat(work.get(0).getTargetReps()).isEqualTo(8);        // repMax
        assertThat(work.get(0).getTargetRIR()).isEqualTo(0);
        // warmups ramp off 60: 50% -> 30, 75% -> 45
        var warm = p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WARMUP).toList();
        assertThat(warm.get(0).getTargetWeightKg()).isEqualByComparingTo(BigDecimal.valueOf(30));
        assertThat(warm.get(1).getTargetWeightKg()).isEqualByComparingTo(BigDecimal.valueOf(45));
    }

    @Test
    void testPrescribe_shouldLeaveWeightNull_whenNoHistoryAndNoAnchor() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Fekvenyomás", "chest", "compound");

        Prescription p = svc.prescribe(owner, ex, false);

        // base==null must NOT suppress warmups (mezo-eerq): the FE needs the warmup rows to label
        // B1/B2 and hide RIR — they simply carry a null target weight, like the working sets.
        assertThat(p.sets()).hasSize(5);
        assertThat(p.sets()).allSatisfy(s -> assertThat(s.getTargetWeightKg()).isNull());
        var warm = p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WARMUP).toList();
        assertThat(warm).hasSize(2);
        // count-keyed ladder for n=2: [50%x8, 75%x3] — absolute reps, not repMax-derived
        assertThat(warm.get(0).getTargetReps()).isEqualTo(8);
        assertThat(warm.get(1).getTargetReps()).isEqualTo(3);
        assertThat(warm).allSatisfy(s -> assertThat(s.getTargetRIR()).isNull());
    }

    @Test
    void testPrescribe_shouldRampThreeRungs_whenWarmupSetsIsThree() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Fekvenyomás", "chest", "compound");
        ex.setAnchorWeightKg(BigDecimal.valueOf(100));
        ex.setWarmupSets(3);
        train.save(ex);

        Prescription p = svc.prescribe(owner, ex, false);

        var warm = p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WARMUP).toList();
        assertThat(warm).hasSize(3);
        assertThat(warm.get(0).getTargetWeightKg()).isEqualByComparingTo(BigDecimal.valueOf(50));
        assertThat(warm.get(0).getTargetReps()).isEqualTo(8);
        assertThat(warm.get(1).getTargetWeightKg()).isEqualByComparingTo(BigDecimal.valueOf(70));
        assertThat(warm.get(1).getTargetReps()).isEqualTo(4);
        assertThat(warm.get(2).getTargetWeightKg()).isEqualByComparingTo(BigDecimal.valueOf(90));
        assertThat(warm.get(2).getTargetReps()).isEqualTo(2);
        assertThat(warm).allSatisfy(s -> assertThat(s.getTargetRIR()).isNull());
    }

    @Test
    void testPrescribe_shouldEmitSingleRung_whenWarmupSetsIsOne() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Fekvenyomás", "chest", "compound");
        ex.setAnchorWeightKg(BigDecimal.valueOf(100));
        ex.setWarmupSets(1);
        train.save(ex);

        Prescription p = svc.prescribe(owner, ex, false);

        var warm = p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WARMUP).toList();
        assertThat(warm).hasSize(1);
        assertThat(warm.get(0).getTargetWeightKg()).isEqualByComparingTo(BigDecimal.valueOf(70));
        assertThat(warm.get(0).getTargetReps()).isEqualTo(4);
    }

    @Test
    void testPrescribe_shouldPrependRepeatedFirstRung_whenWarmupSetsExceedsThree() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Fekvenyomás", "chest", "compound");
        ex.setAnchorWeightKg(BigDecimal.valueOf(100));
        ex.setWarmupSets(4);
        train.save(ex);

        Prescription p = svc.prescribe(owner, ex, false);

        var warm = p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WARMUP).toList();
        assertThat(warm).hasSize(4);
        assertThat(warm.get(0).getTargetWeightKg()).isEqualByComparingTo(BigDecimal.valueOf(50));
        assertThat(warm.get(0).getTargetReps()).isEqualTo(8);
        assertThat(warm.get(1).getTargetWeightKg()).isEqualByComparingTo(BigDecimal.valueOf(50));
        assertThat(warm.get(1).getTargetReps()).isEqualTo(8);
        assertThat(warm.get(2).getTargetWeightKg()).isEqualByComparingTo(BigDecimal.valueOf(70));
        assertThat(warm.get(2).getTargetReps()).isEqualTo(4);
        assertThat(warm.get(3).getTargetWeightKg()).isEqualByComparingTo(BigDecimal.valueOf(90));
        assertThat(warm.get(3).getTargetReps()).isEqualTo(2);
    }

    @Test
    void testPrescribe_shouldEmitNullWeightAbsoluteReps_whenBaseNullAndWarmupSetsIsThree() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Fekvenyomás", "chest", "compound");
        ex.setWarmupSets(3);
        train.save(ex);

        Prescription p = svc.prescribe(owner, ex, false);

        var warm = p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WARMUP).toList();
        assertThat(warm).hasSize(3);
        assertThat(warm).allSatisfy(s -> assertThat(s.getTargetWeightKg()).isNull());
        assertThat(warm.get(0).getTargetReps()).isEqualTo(8);
        assertThat(warm.get(1).getTargetReps()).isEqualTo(4);
        assertThat(warm.get(2).getTargetReps()).isEqualTo(2);
        assertThat(warm).allSatisfy(s -> assertThat(s.getTargetRIR()).isNull());
    }

    @Test
    void testPrescribe_shouldExcludeSkippedWorkingSet_fromReference() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Fekvenyomás", "chest", "compound");
        // a heavier SKIPPED working row (100kg) must not become the reference; only the valid 80×8 counts
        train.completedInstanceWithSets(owner, day.getId(), ex.getId(), sets -> {
            var skipped = train.set("working", BigDecimal.valueOf(100), 8, 0);
            skipped.setSkipped(true);
            sets.add(skipped);
            sets.add(train.set("working", BigDecimal.valueOf(80), 8, 0));
        });

        Prescription p = svc.prescribe(owner, ex, false);
        var work = p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WORKING).toList();
        assertThat(work.get(0).getTargetWeightKg()).isEqualByComparingTo(BigDecimal.valueOf(82.5)); // 80 × 1.025 = 82 → nearest real weight 82.5
    }

    @Test
    void testPrescribe_shouldExcludeNullRepsWorkingSet_fromReference() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Fekvenyomás", "chest", "compound");
        // a heavier working row with null reps (unlogged) must not become the reference; only 80×8 counts
        train.completedInstanceWithSets(owner, day.getId(), ex.getId(), sets -> {
            var nullReps = train.set("working", BigDecimal.valueOf(100), 8, 0);
            nullReps.setReps(null);
            sets.add(nullReps);
            sets.add(train.set("working", BigDecimal.valueOf(80), 8, 0));
        });

        Prescription p = svc.prescribe(owner, ex, false);
        var work = p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WORKING).toList();
        assertThat(work.get(0).getTargetWeightKg()).isEqualByComparingTo(BigDecimal.valueOf(82.5)); // 80 × 1.025 = 82 → nearest real weight 82.5
    }

    @Test
    void testPrescribe_shouldAddIncrement_whenLastTopSetHitRepMax() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Fekvenyomás", "chest", "compound");
        // completed instance with a working top set 8 × 77.5 (repMax=8 → compound 2.5 % step)
        train.completedInstanceWithWorkingSet(owner, day.getId(), ex.getId(),
            BigDecimal.valueOf(77.5), 8, 0);

        Prescription p = svc.prescribe(owner, ex, false);

        var work = p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WORKING).toList();
        assertThat(work.get(0).getTargetWeightKg()).isEqualByComparingTo(BigDecimal.valueOf(80)); // 77.5 × 1.025 = 79.4 → 80
        assertThat(p.rationale()).contains("+2,5 kg (+3%)");
    }

    @Test
    void testPrescribe_shouldHoldWeight_whenLastRepsInRange() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Fekvenyomás", "chest", "compound");
        train.completedInstanceWithWorkingSet(owner, day.getId(), ex.getId(),
            BigDecimal.valueOf(80), 7, 0); // 7 in [6,8) → hold

        Prescription p = svc.prescribe(owner, ex, false);
        var work = p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WORKING).toList();
        assertThat(work.get(0).getTargetWeightKg()).isEqualByComparingTo(BigDecimal.valueOf(80));
    }

    @Test
    void testPrescribe_shouldReduceWeight_whenLastRepsBelowRepMin() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Fekvenyomás", "chest", "compound");
        train.completedInstanceWithWorkingSet(owner, day.getId(), ex.getId(),
            BigDecimal.valueOf(80), 4, 0); // 4 < 6, grind → 80 × 0.975 = 78 → 77.5

        Prescription p = svc.prescribe(owner, ex, false);
        var work = p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WORKING).toList();
        assertThat(work.get(0).getTargetWeightKg()).isEqualByComparingTo(BigDecimal.valueOf(77.5));
    }

    @Test
    void testPrescribe_shouldIgnoreWarmupHistory_whenComputingBase() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Fekvenyomás", "chest", "compound");
        // a heavier WARMUP row (100kg) must not become the reference; only working (80×8) counts
        train.completedInstanceWithSets(owner, day.getId(), ex.getId(), sets -> {
            sets.add(train.set("warmup", BigDecimal.valueOf(100), 8, 4));
            sets.add(train.set("working", BigDecimal.valueOf(80), 8, 0));
        });

        Prescription p = svc.prescribe(owner, ex, false);
        var work = p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WORKING).toList();
        assertThat(work.get(0).getTargetWeightKg()).isEqualByComparingTo(BigDecimal.valueOf(82.5)); // 80 × 1.025 = 82 → nearest real weight 82.5
    }

    @Test
    void testPrescribe_shouldEmitWeightSignal_whenLastTopSetHitRepMax() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Fekvenyomás", "chest", "compound");
        train.completedInstanceWithWorkingSet(owner, day.getId(), ex.getId(),
            BigDecimal.valueOf(60), 8, 0); // repMax hit → 60 × 1.025 = 61.5 → 62.5 (compound)

        Prescription p = svc.prescribe(owner, ex, false);

        assertThat(p.progression()).isNotNull();
        assertThat(p.progression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.WEIGHT);
        assertThat(p.progression().getTargetWeightKg()).isEqualByComparingTo(BigDecimal.valueOf(62.5));
        assertThat(p.progression().getDeltaKg()).isEqualByComparingTo(BigDecimal.valueOf(2.5));
    }

    @Test
    void testPrescribe_shouldEmitRepSignal_whenInRange() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Fekvenyomás", "chest", "compound");
        train.completedInstanceWithWorkingSet(owner, day.getId(), ex.getId(),
            BigDecimal.valueOf(60), 7, 0); // 7 in [6,8) → build a rep

        Prescription p = svc.prescribe(owner, ex, false);

        assertThat(p.progression()).isNotNull();
        assertThat(p.progression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.REP);
        assertThat(p.progression().getDeltaReps()).isEqualTo(1);
        assertThat(p.progression().getTargetReps()).isEqualTo(8);
    }

    @Test
    void testPrescribe_shouldEmitNullSignal_whenNoHistoryAndNoAnchor() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Fekvenyomás", "chest", "compound");

        Prescription p = svc.prescribe(owner, ex, false);

        assertThat(p.progression()).isNull();
        assertThat(p.rationale()).contains("Első alkalom");
    }

    @Test
    void testPrescribe_shouldProgressReps_whenLastTopSetWasZeroKgAtRepMax() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Hiperextenzió", "back", "isolation");
        // 0 kg logged = bodyweight; at the range top the proportional step divided by it (mezo-xbhrm)
        train.completedInstanceWithWorkingSet(owner, day.getId(), ex.getId(),
            BigDecimal.ZERO, ex.getRepMax(), 2);

        Prescription p = svc.prescribe(owner, ex, false);

        assertThat(p.progression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.REP);
        assertThat(p.rationale()).contains("Testsúlyos");
        var work = p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WORKING).toList();
        assertThat(work.get(0).getTargetWeightKg()).isNull();
    }

    @Test
    void testPrescribe_shouldRegress_whenDeloadWeek() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Fekvenyomás", "chest", "compound");
        train.completedInstanceWithWorkingSet(owner, day.getId(), ex.getId(),
            BigDecimal.valueOf(60), 8, 0);

        Prescription p = svc.prescribe(owner, ex, true);

        assertThat(p.progression()).isNotNull();
        assertThat(p.progression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.DELOAD);
        assertThat(p.progression().getTargetWeightKg()).isEqualByComparingTo(BigDecimal.valueOf(55));
        assertThat(p.progression().getDeltaKg().signum()).isNegative();
    }

    @Test
    void testPrescribe_shouldLightenToLoadFactorWithRirFloor_whenComebackLoadFactor() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Guggolás", "quad", "compound");
        train.completedInstanceWithWorkingSet(owner, day.getId(), ex.getId(),
            BigDecimal.valueOf(100), 8, 0);

        Prescription p = svc.prescribe(owner, ex, false, 3, false, new BigDecimal("0.90"), 3);

        assertThat(p.progression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.DELOAD);
        assertThat(p.progression().getTargetWeightKg()).isEqualByComparingTo("90");
        assertThat(p.progression().getDeltaKg()).isEqualByComparingTo("-10");
        assertThat(p.rationale()).isEqualTo("Visszatérő edzés — kb. 10%-kal könnyebb");
        var work = p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WORKING).toList();
        assertThat(work).hasSize(3).allSatisfy(s -> {
            assertThat(s.getTargetWeightKg()).isEqualByComparingTo("90");
            assertThat(s.getTargetRIR()).isEqualTo(3);
        });
    }

    @Test
    void testPrescribe_shouldKeepHold_whenLoadFactorSnapsBackToHeldBase() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Oldalemelés", "shoulders", "isolation");
        train.completedInstanceWithWorkingSet(owner, day.getId(), ex.getId(),
            BigDecimal.valueOf(10), 8, 0);

        Prescription p = svc.prescribe(owner, ex, false, 3, false, new BigDecimal("0.90"), 3);

        assertThat(p.progression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.HOLD);
        assertThat(p.progression().getTargetWeightKg()).isEqualByComparingTo("10");
        assertThat(p.rationale()).doesNotContain("könnyebb");
    }

    @Test
    void testPrescribe_shouldBehaveAsBefore_whenLoadFactorNull() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = train.createExercise(owner, day.getId(), "Guggolás", "quad", "compound");
        train.completedInstanceWithWorkingSet(owner, day.getId(), ex.getId(),
            BigDecimal.valueOf(100), 8, 0);

        Prescription plain = svc.prescribe(owner, ex, false, 3, false);
        Prescription p = svc.prescribe(owner, ex, false, 3, false, null, 0);

        assertThat(p.progression().getLever()).isEqualTo(plain.progression().getLever());
        assertThat(p.progression().getTargetWeightKg()).isEqualByComparingTo(plain.progression().getTargetWeightKg());
        assertThat(p.rationale()).isEqualTo(plain.rationale());
        assertThat(p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WORKING))
            .allSatisfy(s -> assertThat(s.getTargetRIR()).isZero());
    }

    // ── rep-range-aware reference + styled prescription (mezo-r36n9.79, T1 Task 8) ──────────────

    private ExerciseEntity ranged(UUID owner, UUID day, String name, String muscle, String type,
                                  int repMin, int repMax, int rir) {
        ExerciseEntity e = train.createExercise(owner, day, name, muscle, type);
        e.setRepMin(repMin);
        e.setRepMax(repMax);
        e.setTargetRir(rir);
        return train.save(e);
    }

    /** A completed instance {@code daysAgo} with one working set snapshotted at its trained range. */
    private ExerciseSetEntity done(UUID owner, WorkoutSessionEntity day, ExerciseEntity ex, int daysAgo,
                                   String kg, int reps, int rir, int snapMin, int snapMax) {
        WorkoutSessionEntity inst = train.createWorkoutInstance(
            owner, day, LocalDate.now().minusDays(daysAgo), "completed");
        ExerciseSetEntity s = train.createLoggedSet(owner, ex.getId(), inst.getId(), 0, kg, reps, rir);
        s.setTargetRepMin(snapMin);
        s.setTargetRepMax(snapMax);
        return exerciseSetRepository.saveAndFlush(s);
    }

    private static PrescribeOptions styled(ExerciseEntity ex, StyleContext ctx) {
        return new PrescribeOptions(false, ex.getWorkingSets(), false, null, 0, ctx, LocalDate.now(), null);
    }

    @Test
    void twiceAWeekDifferentRangesUseTheirOwnReference() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var heavyDay = train.createTemplateDay(owner, meso.getId(), "Hétfő");
        var lightDay = train.createTemplateDay(owner, meso.getId(), "Csütörtök");
        ExerciseEntity heavy = ranged(owner, heavyDay.getId(), "Fekvenyomás", "chest", "compound", 4, 6, 1);
        ExerciseEntity light = ranged(owner, lightDay.getId(), "Fekvenyomás", "chest", "compound", 10, 12, 1);
        done(owner, heavyDay, heavy, 7, "100", 5, 1, 4, 6);
        done(owner, lightDay, light, 4, "70", 11, 1, 10, 12);   // the newest instance overall

        Prescription forHeavy = svc.prescribe(owner, heavy, false);
        Prescription forLight = svc.prescribe(owner, light, false);

        // heavy day judged against its own 100×5 (in 4–6 → +1 rep), not against Thursday's 70×11
        assertThat(forHeavy.progression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.REP);
        assertThat(forHeavy.progression().getTargetWeightKg()).isEqualByComparingTo("100");
        assertThat(forHeavy.progression().getTargetReps()).isEqualTo(6);
        assertThat(forLight.progression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.REP);
        assertThat(forLight.progression().getTargetWeightKg()).isEqualByComparingTo("70");
        assertThat(forLight.progression().getTargetReps()).isEqualTo(12);
    }

    @Test
    void convertedReferenceAfterRangeChange() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = ranged(owner, day.getId(), "Fekvenyomás", "chest", "compound", 10, 12, 1);
        done(owner, day, ex, 10, "100", 5, 1, 4, 6); // inside its own 4–6, outside the new 10–12

        Prescription p = svc.prescribe(owner, ex, false);

        // e1RM 100 × (1 + 6/30) = 120 → at 10 reps @ RIR 1: 120 / (1 + 11/30) = 87.8 → 87.5 kg × 10
        assertThat(p.progression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.WEIGHT);
        assertThat(p.progression().getTargetWeightKg()).isEqualByComparingTo("87.5");
        assertThat(p.progression().getTargetReps()).isEqualTo(10);
        assertThat(p.progression().getDeltaKg()).isEqualByComparingTo("-12.5");
        assertThat(p.rationale()).startsWith("Új tartomány (10–12)");
    }

    @Test
    void convertedReferenceOnDeloadWeekRegressesAfterConverting() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = ranged(owner, day.getId(), "Fekvenyomás", "chest", "compound", 10, 12, 1);
        done(owner, day, ex, 10, "100", 5, 1, 4, 6);

        Prescription p = svc.prescribe(owner, ex, true);

        // converted 87.5 × 0.9 = 78.75 → plate grid 80, reps at the floor
        assertThat(p.progression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.DELOAD);
        assertThat(p.progression().getTargetWeightKg()).isEqualByComparingTo("80");
        assertThat(p.progression().getTargetReps()).isEqualTo(10);
        assertThat(p.progression().getDeltaKg()).isEqualByComparingTo("-20");
    }

    @Test
    void inRangeDifferentRangeReferenceIsJudgedAsToday() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = ranged(owner, day.getId(), "Lábtolás", "quad", "compound", 8, 12, 1);
        done(owner, day, ex, 7, "145", 11, 1, 8, 10); // trained at 8–10, 11 reps lie in the new 8–12

        Prescription p = svc.prescribe(owner, ex, false);

        assertThat(p.progression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.REP);
        assertThat(p.progression().getTargetWeightKg()).isEqualByComparingTo("145");
        assertThat(p.progression().getTargetReps()).isEqualTo(12);
        assertThat(p.rationale()).isEqualTo("Múlt hét 11 rep a tartományban → +1 rep");
    }

    @Test
    void outOfOwnRangeReferenceIsNotConverted() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = ranged(owner, day.getId(), "Evezés", "back", "compound", 8, 12, 1);
        done(owner, day, ex, 7, "60", 6, 1, 8, 10); // 6 reps: under its own 8–10 AND the new 8–12

        Prescription p = svc.prescribe(owner, ex, false);

        // judged as today: under the floor at target effort → the proportional drop (60 × 0.975 → 57.5)
        assertThat(p.rationale()).doesNotContain("Új tartomány");
        assertThat(p.progression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.WEIGHT);
        assertThat(p.progression().getTargetWeightKg()).isEqualByComparingTo("57.5");
        assertThat(p.rationale()).contains("a cél alatt");
    }

    @Test
    void styledPrescriptionCarriesReserveAndRest() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = ranged(owner, day.getId(), "Fekvenyomás", "chest", "compound", 6, 10, 2);
        done(owner, day, ex, 7, "80", 8, 1, 6, 10);

        Prescription p = svc.prescribe(owner, ex,
            styled(ex, new StyleContext(TrainingStyle.BALANCED, 1, 150, 3)));

        assertThat(p.sets()).allSatisfy(s -> assertThat(s.getRestSec()).isEqualTo(150));
        assertThat(p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WORKING))
            .allSatisfy(s -> assertThat(s.getTargetRIR()).isEqualTo(1));
        assertThat(p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WARMUP))
            .allSatisfy(s -> assertThat(s.getTargetRIR()).isNull());
    }

    @Test
    void styledGrindHoldsWhenTwoRepsShortOfPrescribed() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = ranged(owner, day.getId(), "Fekvenyomás", "chest", "compound", 6, 10, 1);
        ExerciseSetEntity s = done(owner, day, ex, 7, "80", 8, 1, 6, 10);
        s.setTargetReps(10);
        exerciseSetRepository.saveAndFlush(s);

        Prescription unstyled = svc.prescribe(owner, ex, false);
        Prescription p = svc.prescribe(owner, ex, styled(ex, new StyleContext(TrainingStyle.BALANCED, 1, 150, 3)));

        // unstyled: RIR 1 on target → +1 rep. Styled at reserve 1: 8 of 10 prescribed reps is a grind → hold
        assertThat(unstyled.progression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.REP);
        assertThat(p.progression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.HOLD);
        assertThat(p.progression().getTargetWeightKg()).isEqualByComparingTo("80");
    }

    @Test
    void styledOvershootUsesTheStyleOverflow() {
        UUID owner = ownerId();
        var meso = train.createActiveMeso(owner);
        var day = train.createTemplateDay(owner, meso.getId(), "Kedd");
        ExerciseEntity ex = ranged(owner, day.getId(), "Oldalemelés", "shoulders", "isolation", 12, 15, 2);
        done(owner, day, ex, 7, "10", 18, 2, 12, 15); // 12.5 kg would be +25 % → reps first

        Prescription unstyled = svc.prescribe(owner, ex, false);
        Prescription volume = svc.prescribe(owner, ex, styled(ex, new StyleContext(TrainingStyle.VOLUME, 2, 75, 4)));

        // 18 = 15 + 3: unstyled overflow (3) is spent → forced jump; volume's overflow (4) builds one more rep
        assertThat(unstyled.progression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.WEIGHT);
        assertThat(volume.progression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.REP);
        assertThat(volume.progression().getTargetReps()).isEqualTo(19);
    }

    // ── per-day history: last day instance, first or stale day (mezo-r36n9.235.1) ───────────────

    private static final String FIRST_ON_DAY =
        "Ezen a napon most csinálod először, ezért a közös előzményedből indulunk.";
    private static final String DAY_STALE =
        "Ezen a napon rég csináltad, ezért a frissebb edzésedből indulunk.";

    /** One block that trains the same exercise on two days, each with its own rep range. */
    private record TwoDays(UUID owner, WorkoutSessionEntity monday, ExerciseEntity mondayRow,
                           WorkoutSessionEntity thursday, ExerciseEntity thursdayRow) { }

    private TwoDays twoDays(int mondayMin, int mondayMax, int thursdayMin, int thursdayMax) {
        UUID owner = ownerId();
        UUID block = train.createActiveMeso(owner).getId();
        WorkoutSessionEntity monday = train.createWorkoutSession(owner, block, "Hét", "gym", 0, "active");
        WorkoutSessionEntity thursday = train.createWorkoutSession(owner, block, "Csü", "gym", 1, "active");
        return new TwoDays(owner,
            monday, ranged(owner, monday.getId(), "Fekvenyomás", "chest", "compound", mondayMin, mondayMax, 1),
            thursday, ranged(owner, thursday.getId(), "Fekvenyomás", "chest", "compound", thursdayMin, thursdayMax, 1));
    }

    private SlotHistory mondayHistory(TwoDays d, Source expected) {
        SlotHistory h = slotHistoryResolver
            .load(d.owner(), List.of(new SlotHistoryResolver.Slot(d.monday(), d.mondayRow())))
            .get(d.mondayRow().getId());
        assertThat(h.source()).isEqualTo(expected);
        return h;
    }

    private static PrescribeOptions options(boolean deload, boolean hold, String loadFactor, SlotHistory history) {
        return new PrescribeOptions(deload, 3, hold, loadFactor == null ? null : new BigDecimal(loadFactor), 0,
            StyleContext.NONE, LocalDate.now(), history);
    }

    private Prescription onMonday(TwoDays d, Source source, boolean deload, boolean hold, String loadFactor) {
        return svc.prescribe(d.owner(), d.mondayRow(), options(deload, hold, loadFactor, mondayHistory(d, source)));
    }

    private Prescription shared(TwoDays d) {
        return svc.prescribe(d.owner(), d.mondayRow(), options(false, false, null, null));
    }

    /** A plain repeat: HOLD, no deltas, the given sentence; signal and working sets agree. */
    private static void assertRepeats(Prescription p, String kg, int reps, String rationale) {
        assertThat(p.rationale()).isEqualTo(rationale);
        assertThat(p.progression().getRationale()).isEqualTo(rationale);
        assertThat(p.progression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.HOLD);
        assertThat(p.progression().getDeltaKg()).isNull();
        assertThat(p.progression().getDeltaReps()).isNull();
        assertTarget(p, kg, reps);
    }

    /** A lighter day: DELOAD to {@code kg}, with its own sentence. */
    private static void assertLowered(Prescription p, String kg, int reps, String deltaKg, String rationale) {
        assertThat(p.rationale()).isEqualTo(rationale);
        assertThat(p.progression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.DELOAD);
        assertThat(p.progression().getDeltaKg()).isEqualByComparingTo(deltaKg);
        assertTarget(p, kg, reps);
    }

    private static void assertTarget(Prescription p, String kg, int reps) {
        assertThat(p.progression().getTargetReps()).isEqualTo(reps);
        assertKg(p.progression().getTargetWeightKg(), kg);
        assertThat(p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WORKING))
            .hasSize(3).allSatisfy(s -> {
                assertThat(s.getTargetReps()).isEqualTo(reps);
                assertKg(s.getTargetWeightKg(), kg);
            });
    }

    private static void assertKg(BigDecimal actual, String kg) {
        if (kg == null) {
            assertThat(actual).isNull();
        } else {
            assertThat(actual).isEqualByComparingTo(kg);
        }
    }

    @Test
    void dayWinsOverAnotherDaysSameRange() {
        TwoDays d = twoDays(8, 10, 8, 10);
        done(d.owner(), d.monday(), d.mondayRow(), 20, "100", 5, 1, 4, 6);
        done(d.owner(), d.thursday(), d.thursdayRow(), 7, "70", 9, 1, 8, 10);

        assertThat(shared(d).progression().getTargetWeightKg()).isEqualByComparingTo("70");
        Prescription p = onMonday(d, Source.DAY, false, false, null);

        // e1RM 120 → at 8 reps @ RIR 1: 92.3 → 92.5 kg, converted from Monday's own 100 × 5
        assertThat(p.progression().getLever()).isEqualTo(ProgressionSignal.LeverEnum.WEIGHT);
        assertThat(p.progression().getTargetWeightKg()).isEqualByComparingTo("92.5");
        assertThat(p.progression().getDeltaKg()).isEqualByComparingTo("-7.5");
        assertThat(p.rationale()).startsWith("Új tartomány (8–10)");
    }

    @Test
    void sharedMatchesTheOldResult() {
        UUID owner = ownerId();
        UUID block = train.createActiveMeso(owner).getId();
        WorkoutSessionEntity day = train.createWorkoutSession(owner, block, "Hét", "gym", 0, "active");
        ExerciseEntity stepUp = ranged(owner, day.getId(), "Fekvenyomás", "chest", "compound", 8, 10, 1);
        done(owner, day, stepUp, 14, "80", 10, 1, 8, 10);   // same range: the reference
        done(owner, day, stepUp, 7, "100", 5, 1, 4, 6);     // newer, another range
        ExerciseEntity converted = ranged(owner, day.getId(), "Evezés", "back", "compound", 4, 6, 1);
        done(owner, day, converted, 7, "70", 11, 1, 10, 12);

        for (ExerciseEntity ex : List.of(stepUp, converted)) {
            SlotHistory h = slotHistoryResolver
                .load(owner, List.of(new SlotHistoryResolver.Slot(day, ex))).get(ex.getId());
            assertThat(h.source()).isEqualTo(Source.SHARED);
            Prescription old = svc.prescribe(owner, ex, options(false, false, null, null));

            assertThat(old.progression().getDeltaKg()).isPositive();
            assertThat(svc.prescribe(owner, ex, options(false, false, null, h))).isEqualTo(old);
        }
    }

    @Test
    void firstOnDayRepeatsTheWeight() {
        TwoDays d = twoDays(8, 10, 8, 10);
        done(d.owner(), d.thursday(), d.thursdayRow(), 7, "80", 12, 2, 8, 10);

        assertThat(shared(d).progression().getDeltaKg()).isPositive(); // ready for a step up

        assertRepeats(onMonday(d, Source.FIRST_ON_DAY, false, false, null), "80", 10, FIRST_ON_DAY);
        // a held day changes nothing on a repeat, so the day's own reason stays
        assertRepeats(onMonday(d, Source.FIRST_ON_DAY, false, true, null), "80", 10, FIRST_ON_DAY);
    }

    @Test
    void firstOnDayNeverLowersAGrind() {
        TwoDays d = twoDays(8, 10, 8, 10);
        done(d.owner(), d.thursday(), d.thursdayRow(), 7, "60", 6, 1, 8, 10);

        assertThat(shared(d).progression().getDeltaKg()).isNegative(); // today's rule lowers it

        assertRepeats(onMonday(d, Source.FIRST_ON_DAY, false, false, null), "60", 8, FIRST_ON_DAY);
    }

    @Test
    void staleDaySaysWhy() {
        TwoDays d = twoDays(8, 10, 8, 10);
        done(d.owner(), d.monday(), d.mondayRow(), 40, "90", 8, 1, 8, 10);
        done(d.owner(), d.thursday(), d.thursdayRow(), 5, "80", 10, 1, 8, 10);

        assertRepeats(onMonday(d, Source.DAY_STALE, false, false, null), "80", 10, DAY_STALE);
    }

    @Test
    void firstOnDayKeepsAnUpwardConversion() {
        TwoDays d = twoDays(4, 6, 10, 12);
        done(d.owner(), d.thursday(), d.thursdayRow(), 7, "70", 11, 1, 10, 12);

        // e1RM 98 → at 4 reps @ RIR 1: 84 → 85 kg
        assertThat(shared(d).progression().getDeltaKg()).isEqualByComparingTo("15");

        assertRepeats(onMonday(d, Source.FIRST_ON_DAY, false, false, null), "85", 4, FIRST_ON_DAY);
    }

    @Test
    void firstOnDayKeepsADownwardConversion() {
        TwoDays d = twoDays(10, 12, 4, 6);
        done(d.owner(), d.thursday(), d.thursdayRow(), 7, "100", 5, 1, 4, 6);

        assertThat(shared(d).progression().getDeltaKg()).isEqualByComparingTo("-12.5");

        assertRepeats(onMonday(d, Source.FIRST_ON_DAY, false, false, null), "87.5", 10, FIRST_ON_DAY);
        assertRepeats(onMonday(d, Source.FIRST_ON_DAY, false, true, null), "87.5", 10, FIRST_ON_DAY);
    }

    @ParameterizedTest
    @NullSource
    @ValueSource(strings = "0")
    void firstOnDayRepeatsBodyweightReps(String kg) {
        TwoDays d = twoDays(8, 10, 8, 10);
        bodyweight(d, 9, kg, 30);
        assertThat(shared(d).progression().getTargetReps()).isEqualTo(10); // today's rule adds one
        assertRepeats(onMonday(d, Source.FIRST_ON_DAY, false, false, null), null, 9, FIRST_ON_DAY);
        assertRepeats(onMonday(d, Source.FIRST_ON_DAY, false, true, null), null, 9, FIRST_ON_DAY);

        bodyweight(d, 14, kg, 20);
        assertRepeats(onMonday(d, Source.FIRST_ON_DAY, false, false, null), null, 10, FIRST_ON_DAY);

        bodyweight(d, 5, kg, 10);
        assertRepeats(onMonday(d, Source.FIRST_ON_DAY, false, false, null), null, 8, FIRST_ON_DAY);
        // a held day doesn't lift the reps to the range, so it keeps its own number and reason
        assertRepeats(onMonday(d, Source.FIRST_ON_DAY, false, true, null), null, 5,
            "Könnyített nap — a múlt heti súly marad");
    }

    /** A completed Thursday with one weightless (null) or 0 kg set; newer than the ones before it. */
    private void bodyweight(TwoDays d, int reps, String kg, int daysAgo) {
        WorkoutSessionEntity inst = train.createWorkoutInstance(
            d.owner(), d.thursday(), LocalDate.now().minusDays(daysAgo), "completed");
        train.createExerciseSetFull(d.owner(), d.thursdayRow().getId(), inst.getId(), 0,
            kg == null ? null : new BigDecimal(kg), reps, false);
    }

    @Test
    void deloadStillLowers() {
        String deload = "Deload hét — visszaveszünk";
        TwoDays same = twoDays(8, 10, 8, 10);
        done(same.owner(), same.thursday(), same.thursdayRow(), 7, "100", 9, 1, 8, 10);
        assertLowered(onMonday(same, Source.FIRST_ON_DAY, true, false, null), "90", 8, "-10", deload);
    }

    @Test
    void deloadStillLowersAfterAConversion() {
        TwoDays d = twoDays(10, 12, 4, 6);
        done(d.owner(), d.thursday(), d.thursdayRow(), 7, "100", 5, 1, 4, 6);

        // converted 87.5 × 0.9 = 78.75 → 80
        assertLowered(onMonday(d, Source.FIRST_ON_DAY, true, false, null), "80", 10, "-20",
            "Deload hét — visszaveszünk");
    }

    @Test
    void comebackStillLowers() {
        TwoDays d = twoDays(8, 10, 8, 10);
        done(d.owner(), d.thursday(), d.thursdayRow(), 7, "100", 12, 1, 8, 10);

        assertLowered(onMonday(d, Source.FIRST_ON_DAY, false, false, "0.90"), "90", 10, "-10",
            "Visszatérő edzés — kb. 10%-kal könnyebb");
    }

    @Test
    void comebackStillLowersAfterAConversion() {
        TwoDays d = twoDays(10, 12, 4, 6);
        done(d.owner(), d.thursday(), d.thursdayRow(), 7, "100", 5, 1, 4, 6);

        assertLowered(onMonday(d, Source.FIRST_ON_DAY, false, false, "0.90"), "80", 10, "-20",
            "Visszatérő edzés — kb. 10%-kal könnyebb");
    }

    @Test
    void comebackThatSnapsBackSaysTheDaysReason() {
        TwoDays d = twoDays(8, 10, 8, 10);
        done(d.owner(), d.thursday(), d.thursdayRow(), 7, "10", 9, 1, 8, 10); // 9 kg snaps back to 10

        assertRepeats(onMonday(d, Source.FIRST_ON_DAY, false, false, "0.90"), "10", 9, FIRST_ON_DAY);
    }

    @Test
    void lightenedConversionKeepsItsOwnReason() {
        TwoDays d = twoDays(4, 6, 10, 12);
        done(d.owner(), d.thursday(), d.thursdayRow(), 7, "70", 11, 1, 10, 12);

        // the held day undoes the upward conversion, so it changed the result
        assertRepeats(onMonday(d, Source.FIRST_ON_DAY, false, true, null), "70", 6,
            "Könnyített nap — a múlt heti súly marad");
    }

    @Test
    void noHistoryStillAsksForAWeight() {
        TwoDays d = twoDays(8, 10, 8, 10);

        Prescription p = onMonday(d, Source.FIRST_ON_DAY, false, false, null);

        assertThat(p.rationale()).isEqualTo("Első alkalom — add meg a súlyt");
        assertThat(p.progression()).isNull();
        assertThat(p.sets()).allSatisfy(s -> assertThat(s.getTargetWeightKg()).isNull());
    }

    @Test
    void noHistoryStillStartsFromTheAnchor() {
        TwoDays d = twoDays(8, 10, 8, 10);
        d.mondayRow().setAnchorWeightKg(new BigDecimal("40"));
        train.save(d.mondayRow());

        Prescription p = onMonday(d, Source.FIRST_ON_DAY, false, false, null);

        assertThat(p.rationale()).isEqualTo("Kezdő súly (anchor)");
        assertThat(p.progression()).isNull();
        assertThat(p.sets().stream().filter(s -> s.getKind() == PrescribedSet.KindEnum.WORKING))
            .hasSize(3).allSatisfy(s -> assertThat(s.getTargetWeightKg()).isEqualByComparingTo("40"));
    }

    @Autowired private SlotHistoryResolver slotHistoryResolver;
    @Autowired private io.mrkuhne.mezo.feature.train.repository.ExerciseSetRepository exerciseSetRepository;

    /** Find-or-create yields the demodata-seeded owner's id — the single-user principal. */
    private UUID ownerId() {
        return databasePopulator.populateUser(ownerProperties.ownerEmail());
    }

    @Autowired private io.mrkuhne.mezo.support.DatabasePopulator databasePopulator;
    @Autowired private io.mrkuhne.mezo.feature.auth.OwnerProperties ownerProperties;
}
