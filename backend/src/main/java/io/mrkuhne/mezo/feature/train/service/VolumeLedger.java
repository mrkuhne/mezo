package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.train.VolumeProgressionGate;
import io.mrkuhne.mezo.feature.train.config.VolumeProperties;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.MuscleGroupVolumeLogEntity;
import io.mrkuhne.mezo.feature.train.entity.ProvenanceEnvelope;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.MuscleGroupVolumeLogRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import jakarta.persistence.EntityManager;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The weekly volume log is DERIVED (volume engine v2, spec §6.1): one row per coarse muscle
 * group the active run's template days train with counting exercises, {@code currentSets} = the
 * sum of the plan's {@code working_sets}, plus the group's landmarks and tier band. Recomputed
 * after every write that can change it. A planned run (or the switch off) has no rows.
 */
@Service
@RequiredArgsConstructor
public class VolumeLedger {

    /** The plan-derived provenance every row carries (a refresh also replaces an old seeded baseline/note). */
    private static final String BASELINE_NAME = "A terv szerint";
    private static final String DERIVED_NOTE = "A heti sorozatszám a terv gyakorlataiból adódik össze.";

    private final MesocycleRepository mesocycleRepository;
    private final MuscleGroupVolumeLogRepository volumeLogRepository;
    private final WorkoutSessionRepository workoutSessionRepository;
    private final ExerciseRepository exerciseRepository;
    private final VolumeProperties props;
    private final ObjectProvider<VolumeProgressionGate> volumeGate;
    private final EntityManager entityManager;

    /** Idempotent. Gate off or run not active: touches nothing. */
    @Transactional
    public void sync(UUID createdBy, UUID mesocycleId) {
        if (mesocycleId == null || volumeGate.getIfAvailable() == null) {
            return;
        }
        MesocycleEntity meso = mesocycleRepository.findById(mesocycleId)
            .filter(m -> createdBy.equals(m.getCreatedBy()))
            .orElse(null);
        if (meso == null || !"active".equals(meso.getStatus())) {
            return;
        }
        if (meso.getVolumeModel() < 2) {
            return; // the old targets in the ledger are the migration's input — never overwrite them
        }
        Map<String, Integer> setsByGroup = planSetsByGroup(createdBy, meso);
        Map<String, MuscleGroupVolumeLogEntity> existing = new TreeMap<>();
        volumeLogRepository.findByCreatedByAndMesocycleIdInOrderByMuscleAsc(createdBy, List.of(mesocycleId))
            .forEach(r -> existing.put(r.getMuscle(), r));

        List<MuscleGroupVolumeLogEntity> toSave = new ArrayList<>();
        setsByGroup.forEach((group, sets) -> {
            VolumeProperties.Baseline b = props.baselines().get(group);
            VolumeBands.Band band = VolumeBands.band(b, PriorityTier.of(meso.getMusclePriorities(), group),
                meso.isSportLoaded(group), props.bands());
            MuscleGroupVolumeLogEntity row = existing.remove(group);
            if (row == null) {
                row = new MuscleGroupVolumeLogEntity();
                row.setCreatedBy(createdBy);
                row.setMesocycleId(mesocycleId);
                row.setMuscle(group);
                // confidence is contract-required on VolumeSource; 0.5 = derived, not personalized.
                row.setSource(new ProvenanceEnvelope(
                    new ProvenanceEnvelope.Baseline(BASELINE_NAME, b.mev(), b.mav(), b.mrv()),
                    List.of(), 0.5, DERIVED_NOTE, null));
            } else {
                ProvenanceEnvelope old = row.getSource();
                row.setSource(new ProvenanceEnvelope(
                    new ProvenanceEnvelope.Baseline(BASELINE_NAME, b.mev(), b.mav(), b.mrv()),
                    old != null && old.adjustments() != null ? old.adjustments() : List.of(),
                    old != null ? old.confidence() : Double.valueOf(0.5),
                    DERIVED_NOTE,
                    old != null ? old.userOverride() : null));
            }
            row.setMev(b.mev());
            row.setMav(b.mav());
            row.setMrv(b.mrv());
            row.setBandLow(band.low());
            row.setBandHigh(band.high());
            row.setCurrentSets(sets);
            toSave.add(row);
        });
        if (!existing.isEmpty()) {
            // Physical delete: a soft-deleted tombstone would collide with the (mesocycle, muscle)
            // unique constraint when the group is trained again. Done BEFORE the upserts below.
            // Only the deleted rows leave the persistence context (detached first, so no pending
            // state of theirs is flushed and no stale managed copy outlives the DELETE); the
            // caller's other managed entities stay managed — the query never clears.
            List<UUID> gone = existing.values().stream().map(MuscleGroupVolumeLogEntity::getId).toList();
            existing.values().forEach(entityManager::detach);
            volumeLogRepository.hardDeleteByIds(gone);
        }
        if (!toSave.isEmpty()) {
            volumeLogRepository.saveAll(toSave);
        }
    }

    /** Σ working_sets per coarse group over the run's template days; exempt exercises and groups
     *  without a landmark entry (core, traps) never appear. In a block that alternates two weeks the running
     *  week's days count, and a group only the other week trains stays in with zero (mezo-r36n9.593). */
    private Map<String, Integer> planSetsByGroup(UUID createdBy, MesocycleEntity meso) {
        List<WorkoutSessionEntity> rows = workoutSessionRepository
            .findByCreatedByAndMesocycleIdInOrderByOrderIndexAsc(createdBy, List.of(meso.getId()));
        List<UUID> templateIds = MesoTemplateDays.ids(rows);
        String running = WeekVariant.ofWeek(MesoWeeks.clampWeek(meso.getStartDate(), meso.getWeeks()));
        Set<UUID> resting = rows.stream().filter(d -> d.getWeekVariant() != null && !running.equals(d.getWeekVariant()))
            .map(WorkoutSessionEntity::getId).collect(Collectors.toSet());
        Map<String, Integer> sets = new TreeMap<>();
        if (templateIds.isEmpty()) {
            return sets;
        }
        for (ExerciseEntity e : exerciseRepository
                .findByCreatedByAndWorkoutSessionIdInOrderByOrderIndexAsc(createdBy, templateIds)) {
            if (!e.isCountsTowardVolume()) {
                continue;
            }
            String group = MuscleGroup.of(e.getMuscle());
            if (props.baselines().containsKey(group)) {
                sets.merge(group, resting.contains(e.getWorkoutSessionId()) ? 0 : e.getWorkingSets(), Integer::sum);
            }
        }
        return sets;
    }
}
