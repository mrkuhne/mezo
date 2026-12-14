package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.api.dto.GymExerciseInput;
import io.mrkuhne.mezo.feature.train.config.TrainTechniqueProperties;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import java.util.List;
import java.util.Locale;
import java.util.Objects;
import java.util.Optional;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * The app's own recommendation on a custom workout (mezo-r36n9.449, owner 2026-12-14): a custom workout used to keep
 * exactly what the client sent, so it never got a recommended technique or a challenge. Now every exercise the
 * workout has not stored before gets the per-exercise recommendation ({@link TechniqueRecommender}) when it came
 * without a technique of its own, up to the planner's {@code max-per-day}, and a new workout gets one challenge on its
 * first exercise that may carry one. Rows it stored before are never touched, so a pick he removed stays removed.
 * Picks go in with source {@code planner}, the same as the planner's on a run.
 */
@Component
@RequiredArgsConstructor
public class CustomWorkoutRecommender {

    private final CatalogAttributes catalogAttributes;
    private final TrainTechniqueProperties techniqueProps;

    /** Which fresh rows are new to the workout: no stored row with the same catalog id, else the same name. */
    public static boolean[] newRows(List<ExerciseEntity> fresh, List<ExerciseEntity> stored) {
        boolean[] out = new boolean[fresh.size()];
        for (int i = 0; i < fresh.size(); i++) {
            ExerciseEntity f = fresh.get(i);
            out[i] = stored.stream().noneMatch(s -> f.getCatalogId() != null
                ? Objects.equals(f.getCatalogId(), s.getCatalogId())
                : s.getCatalogId() == null && key(s.getName()).equals(key(f.getName())));
        }
        return out;
    }

    /**
     * Puts the recommended technique on every new row that came without one (until the workout carries
     * {@code max-per-day} techniques) and, when {@code challenge} is asked and no row carries one yet, a challenge on
     * the first counting row that may take it. Works on the fresh, already styled entities in place.
     *
     * @param style the style the new rows were stamped with (null: nothing is recommended)
     */
    public void recommend(List<ExerciseEntity> fresh, boolean[] isNew, List<GymExerciseInput> inputs,
                          TrainingStyle style, boolean challenge) {
        if (style == null || fresh.isEmpty()) {
            return;
        }
        TrainTechniqueProperties.Planner cfg = techniqueProps.planner();
        CatalogAttributes.AttrsLookup attrs = catalogAttributes.loadAttrs(
            fresh.stream().map(ExerciseEntity::getCatalogId).filter(Objects::nonNull).toList());
        long carried = fresh.stream().filter(r -> Technique.fromWire(r.getTechnique()) != Technique.NONE).count();
        int allowance = (int) Math.max(0, cfg.maxPerDay() - carried);
        for (int i = 0; i < fresh.size() && allowance > 0; i++) {
            ExerciseEntity row = fresh.get(i);
            GymExerciseInput in = inputs.get(i);
            if (!isNew[i] || !row.isCountsTowardVolume() || in.getTechnique() != null || in.getTechniqueSource() != null
                || Technique.fromWire(row.getTechnique()) != Technique.NONE) {
                continue;
            }
            Optional<TechniqueRecommender.Recommendation> rec = TechniqueRecommender.recommend(planRow(row, i, attrs, style), cfg);
            if (rec.isPresent() && rec.get().technique() != Technique.NONE
                && TechniqueRules.check(rec.get().technique(), row.isChallenge(), attrs.of(row.getCatalogId())).isEmpty()) {
                row.setTechnique(rec.get().technique().wire());
                row.setTechniqueSource(TechniquePlanner.SOURCE_PLANNER);
                allowance--;
            }
        }
        if (!challenge || fresh.stream().anyMatch(ExerciseEntity::isChallenge)) {
            return;
        }
        for (ExerciseEntity row : fresh) {
            if (row.isCountsTowardVolume() && !"plyo".equals(row.getType())
                && TechniqueRules.check(Technique.fromWire(row.getTechnique()), true, attrs.of(row.getCatalogId())).isEmpty()) {
                row.setChallenge(true);
                return;
            }
        }
    }

    private static TechniquePlanner.PlanRow planRow(ExerciseEntity row, int index, CatalogAttributes.AttrsLookup attrs,
                                                    TrainingStyle block) {
        TrainingStyle effective = row.getTrainingStyle() != null ? TrainingStyle.fromWire(row.getTrainingStyle()) : block;
        return new TechniquePlanner.PlanRow(0, index, row.getId(), row.getMuscle(), row.isCountsTowardVolume(),
            row.getWorkingSets() == null ? 0 : row.getWorkingSets(), row.getType(), row.getRepMax(),
            attrs.of(row.getCatalogId()), effective, Technique.NONE, null, false);
    }

    private static String key(String name) {
        return name == null ? "" : name.trim().toLowerCase(Locale.ROOT);
    }
}
