package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.train.config.TrainTechniqueProperties;
import io.mrkuhne.mezo.feature.train.config.VolumeProperties;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.entity.json.RestoreEntryJson;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * What "the plan" of a run is, for every volume engine reader (volume engine v2): the counting exercises
 * of its template days, in day then order, each with its landmark group — and how a deload's restore
 * entries find their current rows. {@link WeekProposalService} and {@link VolumeArcService} both read
 * it here, so the weekly proposal and the arc's planned line never disagree on the plan.
 */
@Component
@RequiredArgsConstructor
class TemplatePlan {

    private static final Comparator<Row> BY_PLACE =
        Comparator.comparingInt(Row::dayIndex).thenComparingInt(r -> orderIndex(r.exercise()));

    private final WorkoutSessionRepository workoutSessionRepository;
    private final ExerciseRepository exerciseRepository;
    private final VolumeProperties props;
    private final MesocycleRepository mesocycleRepository;
    private final TrainTechniqueProperties techniqueProps;

    /**
     * A counting exercise of a template day; {@code group} null when the group has no landmark entry;
     * {@code dayName} the template day's label;
     * {@code capExtra} = the extra set-equivalents its technique set weighs against the exercise / session caps
     * ({@link TechniqueRules#capExtra}: only in a techniques-enabled run, mezo-r36n9.80).
     * {@code linked}: where else it stands and how often it comes, in a block that alternates two weeks.
     */
    record Row(ExerciseEntity exercise, int dayIndex, String group, String dayName, int capExtra, Linked linked) {
        /** A row of a one-week block: itself, once a week. */
        Row(ExerciseEntity exercise, int dayIndex, String group, String dayName, int capExtra) {
            this(exercise, dayIndex, group, dayName, capExtra,
                new Linked(null, 1, 1, List.of(new Copy(exercise.getId(), dayIndex))));
        }

        /** How often it comes in the week asked for. */
        int times() {
            return linked.times();
        }

        /** How often it comes in the other week; zero = a workout of the asked week only. */
        int otherTimes() {
            return linked.otherTimes();
        }

        /** One number per workout, whichever of its days stands for it. */
        int slotDay() {
            return linked.copies().stream().mapToInt(Copy::dayIndex).min().orElse(dayIndex);
        }

        boolean is(UUID exerciseId) {
            return linked.copies().stream().anyMatch(c -> c.id().equals(exerciseId));
        }
    }

    /** The rows of one exercise ({@link WorkoutCopies}) and their count in the asked and in the other week. */
    record Linked(UUID workoutKey, int times, int otherTimes, List<Copy> copies) {}

    record Copy(UUID id, int dayIndex) {}

    /**
     * The plan as one week sees it (mezo-r36n9.593): in a block that alternates two weeks one row per exercise, standing
     * on its first day of that week. {@code all} holds those of the other week only too (times zero, on their own first
     * day). A one-week block: {@link #rows} in both.
     */
    record WeekPlan(boolean alternates, List<Row> all, List<Row> rows) {

        /** The groups only the asked one of the two weeks trains: their last time was two weeks ago. */
        Set<String> oneWeekOnly() {
            Set<String> groups = new HashSet<>();
            if (alternates) {
                rows.stream().map(Row::group).filter(Objects::nonNull).forEach(groups::add);
                all.stream().filter(r -> r.times() == 0 || r.otherTimes() > 0).map(Row::group).forEach(groups::remove);
            }
            return groups;
        }
    }

    WeekPlan week(UUID createdBy, MesocycleEntity run, int week) {
        List<WorkoutSessionEntity> days = templateDays(createdBy, run.getId());
        List<Row> rows = rows(createdBy, run.getId(), days);
        if (!WeekVariant.alternates(days)) {
            return new WeekPlan(false, rows, rows);
        }
        Map<UUID, WorkoutSessionEntity> dayById = new HashMap<>();
        days.forEach(d -> dayById.put(d.getId(), d));
        Map<UUID, Row> rowById = new HashMap<>();
        rows.forEach(r -> rowById.put(r.exercise().getId(), r));
        String asked = WeekVariant.ofWeek(week);
        WorkoutCopies copies = WorkoutCopies.of(days, rows.stream().map(Row::exercise).toList());
        List<Row> all = rows.stream().filter(r -> copies.first(r.exercise())).map(first -> {
            List<Row> same = copies.all(first.exercise()).stream().map(e -> rowById.get(e.getId())).toList();
            List<Row> here = same.stream()
                .filter(r -> asked.equals(dayById.get(r.exercise().getWorkoutSessionId()).getWeekVariant())).toList();
            Row stands = here.isEmpty() ? first : here.get(0);
            return new Row(stands.exercise(), stands.dayIndex(), stands.group(), stands.dayName(), stands.capExtra(),
                new Linked(dayById.get(stands.exercise().getWorkoutSessionId()).getWorkoutKey(), here.size(),
                    same.size() - here.size(),
                    same.stream().map(r -> new Copy(r.exercise().getId(), r.dayIndex())).toList()));
        }).sorted(BY_PLACE).toList();
        return new WeekPlan(true, all, all.stream().filter(r -> r.times() > 0).toList());
    }

    private List<WorkoutSessionEntity> templateDays(UUID createdBy, UUID mesoId) {
        return workoutSessionRepository.findByCreatedByAndMesocycleIdInOrderByOrderIndexAsc(createdBy, List.of(mesoId))
            .stream().filter(s -> s.getTemplateSessionId() == null).toList();
    }

    /** The run's counting template-day exercises, sorted by day index then order index: every row of every day. */
    List<Row> rows(UUID createdBy, UUID mesoId) {
        return rows(createdBy, mesoId, templateDays(createdBy, mesoId));
    }

    private List<Row> rows(UUID createdBy, UUID mesoId, List<WorkoutSessionEntity> days) {
        Map<UUID, Integer> dayIndex = new HashMap<>();
        Map<UUID, String> dayName = new HashMap<>();
        days.forEach(s -> {
            dayIndex.put(s.getId(), s.getOrderIndex() == null ? 0 : s.getOrderIndex());
            dayName.put(s.getId(), s.getDayLabel());
        });
        if (dayIndex.isEmpty()) {
            return List.of();
        }
        boolean techniques = mesocycleRepository.findById(mesoId)
            .map(m -> m.isTechniquesEnabled()).orElse(false);
        int capWeight = techniqueProps.capWeight();
        return exerciseRepository
            .findByCreatedByAndWorkoutSessionIdInOrderByOrderIndexAsc(createdBy, List.copyOf(dayIndex.keySet()))
            .stream()
            .filter(ExerciseEntity::isCountsTowardVolume)
            .map(e -> new Row(e, dayIndex.get(e.getWorkoutSessionId()), groupOf(e),
                dayName.get(e.getWorkoutSessionId()), TechniqueRules.capExtra(e, techniques, capWeight)))
            .sorted(BY_PLACE)
            .toList();
    }

    /** The exercise's coarse group when it counts and has a landmark entry, else null (never judged, never pathed). */
    String groupOf(ExerciseEntity e) {
        if (!e.isCountsTowardVolume() || e.getMuscle() == null || e.getMuscle().isBlank()) {
            return null;
        }
        String group = MuscleGroup.of(e.getMuscle());
        return props.baselines().containsKey(group) ? group : null;
    }

    /**
     * Two passes, so an entry whose row was replaced never claims by identity a row another entry
     * still owns by id: first every entry whose {@code exerciseId} still exists, then — for the
     * remaining entries only — identity (catalog id / name) on the same template day among rows
     * not yet matched. Each row is matched at most once; an entry with nothing left is dropped.
     */
    static Map<RestoreEntryJson, Row> matchEntries(List<RestoreEntryJson> entries, List<Row> plan) {
        Map<RestoreEntryJson, Row> pairs = new LinkedHashMap<>();
        Set<UUID> matched = new HashSet<>();
        List<RestoreEntryJson> rest = new ArrayList<>();
        for (RestoreEntryJson entry : entries) {
            Optional<Row> byId = plan.stream()
                .filter(r -> r.group() != null && r.is(entry.exerciseId())).findFirst();
            if (byId.isEmpty()) {
                rest.add(entry);
            } else if (matched.add(byId.get().exercise().getId())) {
                pairs.put(entry, byId.get());
            }
        }
        for (RestoreEntryJson entry : rest) {
            String key = ExerciseHistoryResolver.identityKey(entry.catalogId(), entry.exerciseName());
            plan.stream()
                .filter(r -> r.group() != null
                    && r.linked().copies().stream().anyMatch(c -> c.dayIndex() == entry.dayIndex())
                    && !matched.contains(r.exercise().getId())
                    && key.equals(ExerciseHistoryResolver.identityKey(r.exercise())))
                .findFirst()
                .ifPresent(r -> {
                    matched.add(r.exercise().getId());
                    pairs.put(entry, r);
                });
        }
        return pairs;
    }

    private static int orderIndex(ExerciseEntity e) {
        return e.getOrderIndex() == null ? 0 : e.getOrderIndex();
    }
}
