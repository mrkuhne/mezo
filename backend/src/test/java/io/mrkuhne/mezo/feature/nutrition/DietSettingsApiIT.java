package io.mrkuhne.mezo.feature.nutrition;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.DietSettingsPreviewResponse;
import io.mrkuhne.mezo.api.dto.DietSettingsResponse;
import io.mrkuhne.mezo.api.dto.SetDietSettingsRequest;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.biometrics.profile.entity.BiometricProfileEntity;
import io.mrkuhne.mezo.feature.biometrics.profile.repository.BiometricProfileRepository;
import io.mrkuhne.mezo.feature.goal.entity.ExpenditureEstimateEntity;
import io.mrkuhne.mezo.feature.goal.entity.GoalEntity;
import io.mrkuhne.mezo.feature.goal.entity.GoalPrescriptionJson;
import io.mrkuhne.mezo.feature.goal.entity.GoalSuggestionEntity;
import io.mrkuhne.mezo.feature.goal.entity.GoalSuggestionPayloadJson;
import io.mrkuhne.mezo.feature.goal.repository.GoalSuggestionRepository;
import io.mrkuhne.mezo.feature.goal.repository.ExpenditureEstimateRepository;
import io.mrkuhne.mezo.feature.goal.repository.GoalRepository;
import io.mrkuhne.mezo.feature.goal.service.GoalService;
import io.mrkuhne.mezo.feature.meal.service.FuelDayService;
import io.mrkuhne.mezo.feature.nutrition.service.DailyTargets;
import io.mrkuhne.mezo.feature.nutrition.service.PersonalNutritionFallback;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.BiometricProfilePopulator;
import io.mrkuhne.mezo.support.populator.GoalPopulator;
import io.mrkuhne.mezo.support.populator.GoalSuggestionPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;

/** HTTP round-trips through the generated {@code DietSettingsApi} contract. */
class DietSettingsApiIT extends ApiIntegrationTest {

    @Autowired private GoalRepository goalRepository;
    @Autowired private ExpenditureEstimateRepository expenditureEstimateRepository;
    @Autowired private GoalPopulator goalPopulator;
    @Autowired private BiometricProfilePopulator profilePopulator;
    @Autowired private BiometricProfileRepository profileRepository;
    @Autowired private GoalService goalService;
    @Autowired private OwnerProperties ownerProperties;
    @Autowired private GoalSuggestionPopulator suggestionPopulator;
    @Autowired private GoalSuggestionRepository suggestionRepository;
    @Autowired private FuelDayService fuelDayService;
    @Autowired private TrainPopulator trainPopulator;
    @Autowired private WeightLogPopulator weightLogPopulator;
    @Autowired private PersonalNutritionFallback personalFallback;

    @Test
    void testGetDietSettings_shouldReturnConfigDefaultGhost_whenNoneSet() {
        DietSettingsResponse s =
            getForBody("/api/diet/settings", ownerAuthHeaders(), HttpStatus.OK, DietSettingsResponse.class);

        assertThat(s.getSplitPreset()).isEqualTo(DietSettingsResponse.SplitPresetEnum.BALANCED);
        assertThat(s.getProteinTier()).isEqualTo(DietSettingsResponse.ProteinTierEnum.MODERATE);
        assertThat(s.getWaterMl()).isEqualTo(4000);
        assertThat(s.getFiberG()).isEqualTo(30);
    }

    @Test
    void testSetDietSettings_shouldUpsertSingleRow_whenSavedTwice() {
        HttpHeaders auth = ownerAuthHeaders();
        putForBody("/api/diet/settings",
            SetDietSettingsRequest.builder()
                .splitPreset(SetDietSettingsRequest.SplitPresetEnum.LOW_CARB)
                .proteinTier(SetDietSettingsRequest.ProteinTierEnum.HIGH)
                .waterMl(3500).fiberG(35).dayTypeShiftKcal(0).build(),
            auth, HttpStatus.OK, DietSettingsResponse.class);
        DietSettingsResponse second = putForBody("/api/diet/settings",
            SetDietSettingsRequest.builder()
                .splitPreset(SetDietSettingsRequest.SplitPresetEnum.CUSTOM)
                .proteinPctX10(300).carbsPctX10(400).fatPctX10(300)
                .proteinTier(SetDietSettingsRequest.ProteinTierEnum.MODERATE)
                .waterMl(4000).fiberG(30).dayTypeShiftKcal(0).build(),
            auth, HttpStatus.OK, DietSettingsResponse.class);

        assertThat(second.getSplitPreset()).isEqualTo(DietSettingsResponse.SplitPresetEnum.CUSTOM);
        assertThat(second.getFatPctX10()).isEqualTo(300);

        DietSettingsResponse read =
            getForBody("/api/diet/settings", auth, HttpStatus.OK, DietSettingsResponse.class);
        assertThat(read.getSplitPreset()).isEqualTo(DietSettingsResponse.SplitPresetEnum.CUSTOM);
    }

    @Test
    void testSetDietSettings_shouldReturn400_whenCustomSplitDoesNotSumTo1000() {
        SetDietSettingsRequest bad = SetDietSettingsRequest.builder()
            .splitPreset(SetDietSettingsRequest.SplitPresetEnum.CUSTOM)
            .proteinPctX10(300).carbsPctX10(300).fatPctX10(300) // 900 ≠ 1000
            .proteinTier(SetDietSettingsRequest.ProteinTierEnum.MODERATE)
            .waterMl(4000).fiberG(30).dayTypeShiftKcal(0).build();

        putForBody("/api/diet/settings", bad, ownerAuthHeaders(), HttpStatus.BAD_REQUEST, String.class);
    }

    @Test
    void testSetDietSettings_shouldAcceptKetoAndProteinGkg() {
        DietSettingsResponse s = putForBody("/api/diet/settings",
            SetDietSettingsRequest.builder()
                .splitPreset(SetDietSettingsRequest.SplitPresetEnum.KETO)
                .proteinTier(SetDietSettingsRequest.ProteinTierEnum.MODERATE)
                .proteinGkgX10(22)
                .waterMl(4000).fiberG(30).dayTypeShiftKcal(0).build(),
            ownerAuthHeaders(), HttpStatus.OK, DietSettingsResponse.class);

        assertThat(s.getSplitPreset()).isEqualTo(DietSettingsResponse.SplitPresetEnum.KETO);
        assertThat(s.getProteinGkgX10()).isEqualTo(22);
        DietSettingsResponse read =
            getForBody("/api/diet/settings", ownerAuthHeaders(), HttpStatus.OK, DietSettingsResponse.class);
        assertThat(read.getProteinGkgX10()).isEqualTo(22);
    }

    @Test
    void testSetDietSettings_shouldReturn400_whenProteinGkgOutOfRange() {
        SetDietSettingsRequest bad = SetDietSettingsRequest.builder()
            .splitPreset(SetDietSettingsRequest.SplitPresetEnum.HIGH_PROTEIN)
            .proteinTier(SetDietSettingsRequest.ProteinTierEnum.MODERATE)
            .proteinGkgX10(30)
            .waterMl(4000).fiberG(30).dayTypeShiftKcal(0).build();

        putForBody("/api/diet/settings", bad, ownerAuthHeaders(), HttpStatus.BAD_REQUEST, String.class);
    }

    @Test
    void testDietSettingsEndpoints_shouldReturn401_whenNoToken() {
        getForBody("/api/diet/settings", null, HttpStatus.UNAUTHORIZED, Void.class);
    }

    @Test
    void testGetDietSettings_shouldReturnLearningEnabledTrue_whenNoneSet() {
        DietSettingsResponse s =
            getForBody("/api/diet/settings", ownerAuthHeaders(), HttpStatus.OK, DietSettingsResponse.class);

        assertThat(s.getLearningEnabled()).isTrue(); // config ghost default (mezo-3n2so)
    }

    @Test
    void testSetDietSettings_shouldStoreLearningEnabled_whenTheRequestSendsIt() {
        HttpHeaders auth = ownerAuthHeaders();

        DietSettingsResponse off = putForBody("/api/diet/settings",
            SetDietSettingsRequest.builder()
                .splitPreset(SetDietSettingsRequest.SplitPresetEnum.BALANCED)
                .proteinTier(SetDietSettingsRequest.ProteinTierEnum.MODERATE)
                .waterMl(4000).fiberG(30).dayTypeShiftKcal(0)
                .learningEnabled(false).build(),
            auth, HttpStatus.OK, DietSettingsResponse.class);
        assertThat(off.getLearningEnabled()).isFalse();

        // A save WITHOUT the field keeps the stored value — never silently flips it back on.
        DietSettingsResponse stillOff = putForBody("/api/diet/settings",
            SetDietSettingsRequest.builder()
                .splitPreset(SetDietSettingsRequest.SplitPresetEnum.LOW_CARB)
                .proteinTier(SetDietSettingsRequest.ProteinTierEnum.MODERATE)
                .waterMl(4000).fiberG(30).dayTypeShiftKcal(0).build(),
            auth, HttpStatus.OK, DietSettingsResponse.class);
        assertThat(stillOff.getLearningEnabled()).isFalse();

        DietSettingsResponse read =
            getForBody("/api/diet/settings", auth, HttpStatus.OK, DietSettingsResponse.class);
        assertThat(read.getLearningEnabled()).isFalse();
    }

    @Test
    void testSetDietSettings_shouldReprescribeActiveGoal_withNewSplit() {
        UUID owner = databasePopulator.populateUser(ownerProperties.ownerEmail());
        HttpHeaders auth = ownerAuthHeaders();
        profilePopulator.create(owner);
        GoalEntity goal = goalPopulator.createGoal(owner, "cut", "planned");
        BigDecimal seededWeightKg = goal.getStartWeightKg(); // no weigh-ins => engine falls back to this
        goalService.activateGoal(owner, goal.getId()); // initial recompute (balanced ghost split)

        // Act: switch to low_carb (fat share 0.40).
        putForBody("/api/diet/settings",
            SetDietSettingsRequest.builder()
                .splitPreset(SetDietSettingsRequest.SplitPresetEnum.LOW_CARB)
                .proteinTier(SetDietSettingsRequest.ProteinTierEnum.MODERATE)
                .waterMl(4000).fiberG(30).dayTypeShiftKcal(0).build(),
            auth, HttpStatus.OK, DietSettingsResponse.class);

        // Assert: the active goal's prescription segments now carry fatG ≈ 0.40×kcal/9 (>= floor).
        GoalEntity reloaded = goalRepository
            .findByCreatedByAndStatusAndDeletedFalse(owner, "active").get(0);
        GoalPrescriptionJson.Segment seg = reloaded.getPrescription().segments().get(0);
        assertThat(seg.fatG())
            .isEqualTo((int) Math.round(
                Math.max(seg.kcal() * 0.40 / 9.0, 0.6 * seededWeightKg.doubleValue())));
    }

    // ── draft preview (mezo-u2pd) ───────────────────────────────────────────────────────────────

    private static SetDietSettingsRequest draft(
        SetDietSettingsRequest.SplitPresetEnum preset, SetDietSettingsRequest.ProteinTierEnum tier) {
        return SetDietSettingsRequest.builder()
            .splitPreset(preset).proteinTier(tier)
            .waterMl(4000).fiberG(30).dayTypeShiftKcal(0).build();
    }

    /**
     * An ACTIVE goal whose window actually covers TODAY — the preview projects the segment of
     * today's goal-week, so the populator's fixed 2026-06-01..07-27 window would fall outside it
     * and every projection would degrade to the config fallback.
     */
    private GoalEntity activeGoalCoveringToday(UUID owner) {
        GoalEntity goal = goalPopulator.createGoal(owner, "cut", "planned");
        goal.setStartDate(LocalDate.now().minusWeeks(1));
        goal.setTargetDate(LocalDate.now().plusWeeks(7));
        goalRepository.saveAndFlush(goal);
        goalService.activateGoal(owner, goal.getId());
        return goal;
    }

    /** Today's covering segment of the owner's ACTIVE goal — the one the preview projects. */
    private GoalPrescriptionJson.Segment todaysSegment(UUID owner, GoalEntity goal) {
        GoalEntity reloaded =
            goalRepository.findByCreatedByAndStatusAndDeletedFalse(owner, "active").get(0);
        long week = ChronoUnit.DAYS.between(goal.getStartDate(), LocalDate.now()) / 7 + 1;
        return GoalPrescriptionJson.currentSegment(reloaded.getPrescription(), week);
    }

    @Test
    void testPreviewDietSettings_shouldProjectTheDraftSplit_withoutSavingOrReprescribing() {
        UUID owner = databasePopulator.populateUser(ownerProperties.ownerEmail());
        HttpHeaders auth = ownerAuthHeaders();
        profilePopulator.create(owner);
        GoalEntity goal = activeGoalCoveringToday(owner); // prescribed under the balanced ghost split
        BigDecimal seededWeightKg = goal.getStartWeightKg(); // no weigh-ins => engine falls back to this
        GoalPrescriptionJson.Segment before = todaysSegment(owner, goal);

        DietSettingsPreviewResponse preview = postForBody("/api/diet/settings/preview",
            draft(SetDietSettingsRequest.SplitPresetEnum.LOW_CARB,
                SetDietSettingsRequest.ProteinTierEnum.MODERATE),
            auth, HttpStatus.OK, DietSettingsPreviewResponse.class);

        // The projection is the engine's own low_carb (0.40 fat share) number, floored at 0.6 g/kg —
        // and it MOVED off what the saved balanced split prescribes (the mezo-u2pd bug: it did not).
        assertThat(preview.getSource()).isEqualTo(DietSettingsPreviewResponse.SourceEnum.GOAL);
        assertThat(preview.getFatG()).isEqualTo((int) Math.round(
            Math.max(preview.getKcal() * 0.40 / 9.0, 0.6 * seededWeightKg.doubleValue())));
        assertThat(preview.getFatG()).isNotEqualTo(before.fatG());

        // …and NOTHING moved: the goal keeps its balanced prescription and no row was written.
        assertThat(todaysSegment(owner, goal).fatG()).isEqualTo(before.fatG());
        assertThat(getForBody("/api/diet/settings", auth, HttpStatus.OK, DietSettingsResponse.class)
            .getSplitPreset()).isEqualTo(DietSettingsResponse.SplitPresetEnum.BALANCED);
    }

    @Test
    void testPreviewDietSettings_shouldRaiseProtein_whenTheDraftPicksTheHighTier() {
        UUID owner = databasePopulator.populateUser(ownerProperties.ownerEmail());
        HttpHeaders auth = ownerAuthHeaders();
        // No bf% on purpose: with the populator's 15% the LBM path (3.1 g/kg LBM) wins and the
        // 2.6 g/kg BW cap binds for BOTH tiers, so the tier would be invisible. Unknown bf% is the
        // BW path, which is exactly where moderate (2.0) and high (2.2) differ.
        BiometricProfileEntity profile = profilePopulator.create(owner);
        profile.setBodyFatPct(null);
        profileRepository.saveAndFlush(profile);
        activeGoalCoveringToday(owner);

        DietSettingsPreviewResponse moderate = postForBody("/api/diet/settings/preview",
            draft(SetDietSettingsRequest.SplitPresetEnum.BALANCED,
                SetDietSettingsRequest.ProteinTierEnum.MODERATE),
            auth, HttpStatus.OK, DietSettingsPreviewResponse.class);
        DietSettingsPreviewResponse high = postForBody("/api/diet/settings/preview",
            draft(SetDietSettingsRequest.SplitPresetEnum.BALANCED,
                SetDietSettingsRequest.ProteinTierEnum.HIGH),
            auth, HttpStatus.OK, DietSettingsPreviewResponse.class);

        assertThat(high.getProteinG()).isGreaterThan(moderate.getProteinG());
        assertThat(high.getKcal()).isEqualTo(moderate.getKcal()); // the tier never moves the budget
    }

    @Test
    void testPreviewDietSettings_shouldMatchWhatTheSaveProduces() {
        UUID owner = databasePopulator.populateUser(ownerProperties.ownerEmail());
        HttpHeaders auth = ownerAuthHeaders();
        profilePopulator.create(owner);
        GoalEntity goal = activeGoalCoveringToday(owner);
        SetDietSettingsRequest req = draft(SetDietSettingsRequest.SplitPresetEnum.HIGH_CARB,
            SetDietSettingsRequest.ProteinTierEnum.HIGH);

        DietSettingsPreviewResponse preview = postForBody(
            "/api/diet/settings/preview", req, auth, HttpStatus.OK, DietSettingsPreviewResponse.class);
        putForBody("/api/diet/settings", req, auth, HttpStatus.OK, DietSettingsResponse.class);

        // The whole point of routing the preview through the calculator: no drift from the save.
        // kcal/carbs are the SERVED day target (mezo-tb3s2) — what the Fuel day shows after Mentés.
        GoalPrescriptionJson.Segment saved = todaysSegment(owner, goal);
        DailyTargets served = fuelDayService.dailyTargets(owner, LocalDate.now());
        assertThat(preview.getKcal()).isEqualTo(served.kcal());
        assertThat(preview.getProteinG()).isEqualTo(saved.proteinG());
        assertThat(preview.getCarbsG()).isEqualTo(served.c());
        assertThat(preview.getFatG()).isEqualTo(saved.fatG());
    }

    /**
     * mezo-tb3s2 final review: the preview used to project WITHOUT the goal's base — segment kcal +
     * extra, no BMR floor — so with a planned week (the segment's planning kcal carries the weekly
     * movement) it showed a number the Fuel day never serves. It must equal today's served target:
     * base + today's logged movement + balance, BMR floor.
     */
    @Test
    void testPreviewDietSettings_shouldServeTheFuelDayTarget_whenThePlanAndTodaysMovementDiffer() {
        UUID owner = databasePopulator.populateUser(ownerProperties.ownerEmail());
        HttpHeaders auth = ownerAuthHeaders();
        profilePopulator.create(owner);
        LocalDate today = LocalDate.now();
        int otherDay = today.getDayOfWeek().plus(3).getValue() - 1;
        trainPopulator.createScheduleSlot(owner, otherDay, "18:00", 90, "training"); // planned, not today
        activeGoalCoveringToday(owner);
        trainPopulator.withKcal(trainPopulator.createSportSessionNoTime(owner, today, 45), 300); // unplanned, logged
        GoalPrescriptionJson.Segment seg = todaysSegment(owner,
            goalRepository.findByCreatedByAndStatusAndDeletedFalse(owner, "active").get(0));

        DietSettingsPreviewResponse preview = postForBody("/api/diet/settings/preview",
            draft(SetDietSettingsRequest.SplitPresetEnum.BALANCED, SetDietSettingsRequest.ProteinTierEnum.MODERATE),
            auth, HttpStatus.OK, DietSettingsPreviewResponse.class);

        DailyTargets served = fuelDayService.dailyTargets(owner, today);
        assertThat(served.source()).isEqualTo("goal");
        assertThat(preview.getKcal()).isEqualTo(served.kcal());
        assertThat(preview.getCarbsG()).isEqualTo(served.c());
        assertThat(preview.getKcal())
            .as("not the pre-fix base-less shape (planning kcal + extra)")
            .isNotEqualTo(seg.kcal() + 300);
    }

    @Test
    void testPreviewDietSettings_shouldFallBackToConfigTargets_whenNoActiveGoal() {
        DietSettingsPreviewResponse preview = postForBody("/api/diet/settings/preview",
            draft(SetDietSettingsRequest.SplitPresetEnum.LOW_FAT,
                SetDietSettingsRequest.ProteinTierEnum.MODERATE),
            ownerAuthHeaders(), HttpStatus.OK, DietSettingsPreviewResponse.class);

        assertThat(preview.getSource()).isEqualTo(DietSettingsPreviewResponse.SourceEnum.CONFIG);
        assertThat(preview.getKcal()).isPositive();
    }

    /**
     * mezo-r36n9.338: with no goal the preview used to project the owner's static 3100 kcal while the
     * day page served the user's own maintenance — the settings sheet showed someone else's number.
     */
    @Test
    void testPreviewDietSettings_shouldServeTheDayPageTarget_whenNoGoalButProfileAndWeight() {
        UUID owner = databasePopulator.populateUser(ownerProperties.ownerEmail());
        profilePopulator.create(owner);
        weightLogPopulator.createWeightLog(owner, LocalDate.now().minusDays(1), new BigDecimal("80.0"));

        DietSettingsPreviewResponse preview = postForBody("/api/diet/settings/preview",
            draft(SetDietSettingsRequest.SplitPresetEnum.BALANCED, SetDietSettingsRequest.ProteinTierEnum.MODERATE),
            ownerAuthHeaders(), HttpStatus.OK, DietSettingsPreviewResponse.class);
        DailyTargets served = fuelDayService.dailyTargets(owner, LocalDate.now());

        assertThat(preview.getSource()).isEqualTo(DietSettingsPreviewResponse.SourceEnum.CONFIG);
        assertThat(preview.getKcal()).isEqualTo(served.kcal()).isNotEqualTo(3100);
        assertThat(preview.getProteinG()).isEqualTo(served.p()).isEqualTo(144); // 1.8 g/kg × 80
        assertThat(preview.getCarbsG()).isEqualTo(served.c());
        assertThat(preview.getFatG()).isEqualTo(served.f());
    }

    /**
     * mezo-r36n9.338: a closed Rutin must not jump the no-goal target back to the formula — the
     * learned base serves while the learning switch is on, the formula once it is off.
     */
    @Test
    void testPersonalFallback_shouldUseTheLearnedBase_whenOneExistsAndLearningIsOn() {
        UUID owner = databasePopulator.populateUser(ownerProperties.ownerEmail());
        profilePopulator.create(owner);
        weightLogPopulator.createWeightLog(owner, LocalDate.now().minusDays(1), new BigDecimal("80.0"));
        int formulaKcal = personalFallback.forUser(owner).kcal();

        ExpenditureEstimateEntity row = new ExpenditureEstimateEntity();
        row.setCreatedBy(owner);
        row.setWeekStart(LocalDate.now().minusWeeks(2).with(java.time.DayOfWeek.MONDAY));
        row.setStatus("STABLE");
        row.setFormulaBaseKcal(2200);
        row.setPosteriorBaseKcal(1700);
        row.setPosteriorSdKcal(80);
        row.setAppliedBaseKcal(1700);
        row.setStepKcal(-50);
        row.setDirection(-1);
        row.setConfidence("HIGH");
        row.setUsableDays(6);
        row.setWeighInDays(4);
        row.setExcludedDays(List.of());
        expenditureEstimateRepository.saveAndFlush(row);

        int learnedKcal = personalFallback.forUser(owner).kcal();
        assertThat(learnedKcal).isLessThan(formulaKcal);
        assertThat(fuelDayService.dailyTargets(owner, LocalDate.now()).kcal()).isEqualTo(learnedKcal);

        putForBody("/api/diet/settings", withLearning(false), ownerAuthHeaders(), HttpStatus.OK,
            DietSettingsResponse.class);
        assertThat(personalFallback.forUser(owner).kcal()).isEqualTo(formulaKcal);
    }

    @Test
    void testPreviewDietSettings_shouldHonourTheCallerStoredLearningSwitch_whenTheDraftOmitsIt() {
        UUID owner = databasePopulator.populateUser(ownerProperties.ownerEmail());
        HttpHeaders auth = ownerAuthHeaders();
        profilePopulator.create(owner);
        activeGoalCoveringToday(owner);
        // A learned row whose applied base clearly differs from the formula base the goal would
        // otherwise compute — whichever preview reads it will show a different kcal.
        ExpenditureEstimateEntity row = new ExpenditureEstimateEntity();
        row.setCreatedBy(owner);
        row.setWeekStart(LocalDate.now().minusWeeks(2).with(java.time.DayOfWeek.MONDAY));
        row.setStatus("STABLE");
        row.setFormulaBaseKcal(2200);
        row.setPosteriorBaseKcal(1700);
        row.setPosteriorSdKcal(80);
        row.setAppliedBaseKcal(1700);
        row.setStepKcal(-50);
        row.setDirection(-1);
        row.setConfidence("HIGH");
        row.setUsableDays(6);
        row.setWeighInDays(4);
        row.setExcludedDays(List.of());
        expenditureEstimateRepository.saveAndFlush(row);
        // Stored switch off — the draft below sends no learningEnabled at all.
        putForBody("/api/diet/settings",
            SetDietSettingsRequest.builder()
                .splitPreset(SetDietSettingsRequest.SplitPresetEnum.BALANCED)
                .proteinTier(SetDietSettingsRequest.ProteinTierEnum.MODERATE)
                .waterMl(4000).fiberG(30).dayTypeShiftKcal(0)
                .learningEnabled(false).build(),
            auth, HttpStatus.OK, DietSettingsResponse.class);

        DietSettingsPreviewResponse withoutField = postForBody("/api/diet/settings/preview",
            draft(SetDietSettingsRequest.SplitPresetEnum.LOW_CARB, SetDietSettingsRequest.ProteinTierEnum.MODERATE),
            auth, HttpStatus.OK, DietSettingsPreviewResponse.class);
        DietSettingsPreviewResponse explicitOff = postForBody("/api/diet/settings/preview",
            SetDietSettingsRequest.builder()
                .splitPreset(SetDietSettingsRequest.SplitPresetEnum.LOW_CARB)
                .proteinTier(SetDietSettingsRequest.ProteinTierEnum.MODERATE)
                .waterMl(4000).fiberG(30).dayTypeShiftKcal(0)
                .learningEnabled(false).build(),
            auth, HttpStatus.OK, DietSettingsPreviewResponse.class);
        DietSettingsPreviewResponse explicitOn = postForBody("/api/diet/settings/preview",
            SetDietSettingsRequest.builder()
                .splitPreset(SetDietSettingsRequest.SplitPresetEnum.LOW_CARB)
                .proteinTier(SetDietSettingsRequest.ProteinTierEnum.MODERATE)
                .waterMl(4000).fiberG(30).dayTypeShiftKcal(0)
                .learningEnabled(true).build(),
            auth, HttpStatus.OK, DietSettingsPreviewResponse.class);

        // Omitting the field must resolve the STORED (off) value — never hardcode true.
        assertThat(withoutField.getKcal()).isEqualTo(explicitOff.getKcal());
        assertThat(withoutField.getKcal()).isNotEqualTo(explicitOn.getKcal());
    }

    private static SetDietSettingsRequest withLearning(boolean on) {
        return SetDietSettingsRequest.builder()
            .splitPreset(SetDietSettingsRequest.SplitPresetEnum.BALANCED)
            .proteinTier(SetDietSettingsRequest.ProteinTierEnum.MODERATE)
            .waterMl(4000).fiberG(30).dayTypeShiftKcal(0)
            .learningEnabled(on).build();
    }

    /**
     * mezo-3n2so final review: a weekly_correction proposed while the switch was off is a
     * weight-only balance tweak the learned path ignores — turning learning back ON must retire
     * it (superseded, never dismissed), or accepting it would write a dead balanceAdjustment.
     */
    @Test
    void testSetDietSettings_shouldSupersedeOpenWeeklyCorrection_whenLearningIsSwitchedOn() {
        UUID owner = databasePopulator.populateUser(ownerProperties.ownerEmail());
        HttpHeaders auth = ownerAuthHeaders();
        profilePopulator.create(owner);
        GoalEntity goal = activeGoalCoveringToday(owner);
        putForBody("/api/diet/settings", withLearning(false), auth, HttpStatus.OK, DietSettingsResponse.class);
        GoalSuggestionEntity open = suggestionPopulator.createOpen(owner, goal.getId(), "weekly_correction",
            "weekly:" + LocalDate.now(), new GoalSuggestionPayloadJson(
                "Kis korrekció.", null, null, null, null, null, null, "cut",
                LocalDate.now().toString(), -120, new BigDecimal("-0.20"), new BigDecimal("-0.50"), false,
                5, 2800, 2920, OffsetDateTime.now(), new BigDecimal("0.70"), 0));

        // A save that keeps the switch OFF leaves the proposal alone …
        putForBody("/api/diet/settings", withLearning(false), auth, HttpStatus.OK, DietSettingsResponse.class);
        assertThat(suggestionRepository.findById(open.getId()).orElseThrow().getStatus()).isEqualTo("proposed");

        // … the false→true flip retires it.
        putForBody("/api/diet/settings", withLearning(true), auth, HttpStatus.OK, DietSettingsResponse.class);
        GoalSuggestionEntity after = suggestionRepository.findById(open.getId()).orElseThrow();
        assertThat(after.getStatus()).isEqualTo("superseded");
        assertThat(after.getDecidedAt()).isNotNull();
    }

    @Test
    void testPreviewDietSettings_shouldReturn400_whenCustomSplitDoesNotSumTo1000() {
        SetDietSettingsRequest bad = SetDietSettingsRequest.builder()
            .splitPreset(SetDietSettingsRequest.SplitPresetEnum.CUSTOM)
            .proteinPctX10(300).carbsPctX10(300).fatPctX10(300) // 900 ≠ 1000
            .proteinTier(SetDietSettingsRequest.ProteinTierEnum.MODERATE)
            .waterMl(4000).fiberG(30).dayTypeShiftKcal(0).build();

        postForBody("/api/diet/settings/preview", bad, ownerAuthHeaders(),
            HttpStatus.BAD_REQUEST, String.class);
    }
}
