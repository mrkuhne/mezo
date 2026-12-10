package io.mrkuhne.mezo.feature.nutrition.service;

import io.mrkuhne.mezo.api.dto.DietSettingsPreviewResponse;
import io.mrkuhne.mezo.api.dto.DietSettingsResponse;
import io.mrkuhne.mezo.api.dto.SetDietSettingsRequest;
import io.mrkuhne.mezo.feature.goal.engine.service.DietPreferences;
import io.mrkuhne.mezo.feature.goal.engine.service.GoalEngineService;
import io.mrkuhne.mezo.feature.goal.entity.GoalPrescriptionJson;
import io.mrkuhne.mezo.feature.nutrition.config.NutritionTargetsProperties;
import io.mrkuhne.mezo.feature.nutrition.port.NutritionModePort;
import io.mrkuhne.mezo.feature.nutrition.entity.DietSettingsEntity;
import io.mrkuhne.mezo.feature.nutrition.repository.DietSettingsRepository;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.LocalDate;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The /api/diet/settings service (Diet Plan slice 1, mezo-xwgb). Save upserts the per-owner
 * singleton row and re-evaluates the owner's ACTIVE goal in the same transaction — the split moving
 * changes the segments' carbsG/fatG (Task 5), so the 7th recompute trigger keeps them fresh.
 *
 * <p>{@code previewSettings} (mezo-u2pd) is the read-only twin of that save: it projects what the
 * draft WOULD prescribe today, through the same calculator and the same day projection, so the
 * settings screen can show live macro numbers before the user commits.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.DIET_SETTINGS_SWITCH, havingValue = "true")
public class DietSettingsService {

    private static final String PRESET_CUSTOM = "custom";
    private static final int PCT_X10_TOTAL = 1000;

    private final DietSettingsRepository repository;
    private final DietPreferencesResolver resolver;
    private final GoalEngineService goalEngineService;
    private final NutritionTargetsProperties nutritionTargets;
    private final WorkoutWindowQueryService workoutWindowQueryService;
    private final PersonalNutritionFallback personalFallback;
    private final NutritionModePort nutritionModes;

    /** Config-default ghost when unset — never 404: the split always resolves. */
    public DietSettingsResponse getSettings(UUID userId) {
        return compose(resolver.resolve(userId));
    }

    @Transactional
    public DietSettingsResponse setSettings(UUID userId, SetDietSettingsRequest req) {
        validateCustomSplit(req);
        boolean wasLearning = resolver.resolve(userId).learningEnabled();
        DietSettingsEntity row = repository.findByCreatedByAndDeletedFalse(userId)
            .orElseGet(() -> {
                DietSettingsEntity e = new DietSettingsEntity();
                e.setCreatedBy(userId); // server-side from principal, never from client
                return e;
            });
        boolean custom = PRESET_CUSTOM.equals(req.getSplitPreset().getValue());
        row.setSplitPreset(req.getSplitPreset().getValue());
        row.setProteinPctX10(custom ? req.getProteinPctX10() : null);
        row.setCarbsPctX10(custom ? req.getCarbsPctX10() : null);
        row.setFatPctX10(custom ? req.getFatPctX10() : null);
        row.setProteinTier(req.getProteinTier().getValue());
        row.setProteinGkgX10(req.getProteinGkgX10());
        row.setWaterMl(req.getWaterMl());
        row.setFiberG(req.getFiberG());
        row.setDayTypeShiftKcal(req.getDayTypeShiftKcal());
        row.setLearningEnabled(req.getLearningEnabled() != null ? req.getLearningEnabled() : row.getLearningEnabled());
        repository.save(row);
        if (!wasLearning && Boolean.TRUE.equals(row.getLearningEnabled())) {
            // Switch flipped back ON (mezo-3n2so): an open weekly_correction proposed while the
            // formula served would, once accepted, write a balance adjustment the learned path
            // ignores — retire it before the recompute serves the learned base again.
            goalEngineService.retireWeeklyCorrection(userId);
        }
        // The split moved (Diet Plan slice 1 — the 7th recompute trigger): re-prescribe the owner's
        // ACTIVE goal so segments carry the new carbsG/fatG. No active goal → skip gracefully.
        goalEngineService.recomputeActiveGoal(userId);
        return compose(resolver.resolve(userId));
    }

    /**
     * Project TODAY's macro targets for an UNSAVED draft (mezo-u2pd) — the settings screen's macro
     * preview. Read-only in the strong sense: no preference row is written and the active goal
     * keeps its stored prescription; {@link GoalEngineService#previewActiveGoalSegment} runs the
     * SAME {@code GoalPrescriptionCalculator} the save path runs, and the segment is projected
     * through the SAME {@link DayTargetProjector} the Fuel day and the meal scorer use, with the
     * draft's {@link EnergyBase} (base + BMR floor) and today's logged movement bound in — so the
     * previewed kcal is the served day target (base + logged movement + balance, BMR floor) that
     * Mentés will make real (mezo-tb3s2). No active goal / no biometric profile / no covering
     * segment → the user's own maintenance ({@link PersonalNutritionFallback}, the static config only
     * as its last resort), flagged {@code source=config}.
     *
     * <p>The draft is validated like a save: an incoherent custom split is a 400, not a silently
     * balanced projection.
     */
    @Transactional(readOnly = true)
    public DietSettingsPreviewResponse previewSettings(UUID userId, SetDietSettingsRequest req) {
        validateCustomSplit(req);
        LocalDate today = LocalDate.now();
        GoalEngineService.SegmentPreview preview =
            goalEngineService.previewActiveGoalSegment(userId, toPreferences(userId, req), today);
        GoalPrescriptionJson.Segment seg = preview == null ? null : preview.segment();
        // Same fallback and nutrition mode as the day page (mezo-r36n9.338): no covering segment →
        // the user's own maintenance, never the owner's static config numbers.
        DailyTargets t = DayTargetProjector.project(
            seg,
            preview == null ? null : EnergyBase.of(preview.bootstrap()),
            () -> workoutWindowQueryService.movementOn(userId, today),
            seg == null ? personalFallback.forUser(userId) : nutritionTargets,
            false, nutritionModes.modeOf(userId));
        return DietSettingsPreviewResponse.builder()
            .kcal(t.kcal())
            .proteinG(t.p())
            .carbsG(t.c())
            .fatG(t.f())
            .source(DietSettingsPreviewResponse.SourceEnum.fromValue(t.source()))
            .build();
    }

    /**
     * The request as engine preferences — the custom pcts drop out for every named preset, as on
     * save. The learning switch is not part of the draft's macro fields, but the calculator still
     * reads {@link DietPreferences#learningEnabled()} (mezo-3n2so): honour the draft's value when
     * the caller sent one, else fall back to the caller's stored/resolved switch.
     */
    private DietPreferences toPreferences(UUID userId, SetDietSettingsRequest req) {
        boolean custom = PRESET_CUSTOM.equals(req.getSplitPreset().getValue());
        boolean learningEnabled = req.getLearningEnabled() != null
            ? req.getLearningEnabled()
            : resolver.resolve(userId).learningEnabled();
        return new DietPreferences(
            req.getSplitPreset().getValue(),
            custom ? req.getProteinPctX10() : null,
            custom ? req.getCarbsPctX10() : null,
            custom ? req.getFatPctX10() : null,
            req.getProteinTier().getValue(),
            req.getWaterMl(),
            req.getFiberG(),
            req.getDayTypeShiftKcal(),
            learningEnabled,
            req.getProteinGkgX10());
    }

    /** Custom split must sum to exactly 100.0% (all three fields present). */
    private static void validateCustomSplit(SetDietSettingsRequest req) {
        if (!PRESET_CUSTOM.equals(req.getSplitPreset().getValue())) {
            return;
        }
        Integer p = req.getProteinPctX10();
        Integer c = req.getCarbsPctX10();
        Integer f = req.getFatPctX10();
        if (p == null || c == null || f == null || p + c + f != PCT_X10_TOTAL) {
            throw new SystemRuntimeErrorException(
                SystemMessage.error("DIET_SPLIT_SUM_INVALID").build(), HttpStatus.BAD_REQUEST);
        }
    }

    private static DietSettingsResponse compose(DietPreferences p) {
        return DietSettingsResponse.builder()
            .splitPreset(DietSettingsResponse.SplitPresetEnum.fromValue(p.splitPreset()))
            .proteinPctX10(p.proteinPctX10())
            .carbsPctX10(p.carbsPctX10())
            .fatPctX10(p.fatPctX10())
            .proteinTier(DietSettingsResponse.ProteinTierEnum.fromValue(p.proteinTier()))
            .proteinGkgX10(p.proteinGkgX10())
            .waterMl(p.waterMl())
            .fiberG(p.fiberG())
            .dayTypeShiftKcal(p.dayTypeShiftKcal())
            .learningEnabled(p.learningEnabled())
            .build();
    }
}
