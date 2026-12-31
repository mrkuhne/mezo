package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.train.config.TrainStyleProperties;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseSetEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseSetRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.feature.train.service.SlotHistory.Best;
import io.mrkuhne.mezo.feature.train.service.SlotHistory.DayBest;
import io.mrkuhne.mezo.feature.train.service.SlotHistory.Instance;
import io.mrkuhne.mezo.feature.train.service.SlotHistory.Scope;
import io.mrkuhne.mezo.feature.train.service.SlotHistory.Source;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

/**
 * Reads the per-day history of exercises (mezo-r36n9.235, spec §5.1–§5.4). A slot is (template day row,
 * {@link ExerciseHistoryResolver#identityKey identity}): weekdays, order, labels and exercise row ids change on
 * edits and are never keys. Deleted exercise rows still resolve the identity; deleted instances and sets, open
 * workouts and other users' data never count.
 *
 * <p>In a block that alternates two weeks the day of a slot is its workout (mezo-r36n9.593): every day of one workout
 * key shares one history, one split place and one day best.
 *
 * <p>{@link #load} makes at most four reads, however many slots it gets.
 */
@Service
@RequiredArgsConstructor
public class SlotHistoryResolver {

    private static final String CUSTOM = "custom";

    private final ExerciseRepository exerciseRepository;
    private final ExerciseSetRepository exerciseSetRepository;
    private final WorkoutSessionRepository workoutSessionRepository;
    private final TrainStyleProperties styleProperties;

    /**
     * One exercise on one day. {@code templateDay} is the TEMPLATE day row, passed explicitly because a row
     * swapped for today belongs to the instance, not to the day.
     */
    public record Slot(WorkoutSessionEntity templateDay, ExerciseEntity row) { }

    /** A completed instance with its block day; both ids are null when it is not a block day's workout. */
    private record Trained(Instance instance, UUID dayId, UUID blockId) { }

    /**
     * The live template days of the requested blocks, what they plan, and the custom sessions found among them.
     * {@code firstDay}: a day that shares its workout with others -> the one day that stands for them all.
     */
    private record Blocks(List<WorkoutSessionEntity> days, Map<UUID, Set<String>> plannedByDay, Set<UUID> custom,
                          Map<UUID, UUID> firstDay) {
        UUID place(UUID dayId) {
            return firstDay.getOrDefault(dayId, dayId);
        }
    }

    /** The history of every slot, keyed by exercise row id. Slots that are not on a block day are {@code SHARED}. */
    public Map<UUID, SlotHistory> load(UUID createdBy, List<Slot> slots) {
        if (slots.isEmpty()) {
            return Map.of();
        }
        Set<String> wanted = slots.stream().map(s -> keyOf(s.row())).collect(Collectors.toSet());
        Map<UUID, String> keyByRow = new HashMap<>();
        Map<String, Map<UUID, int[]>> rangesByKey = new HashMap<>();
        for (Slot slot : slots) {
            ExerciseEntity row = slot.row();
            addRow(keyByRow, rangesByKey, keyOf(row), row.getId(), row.getRepMin(), row.getRepMax());
        }
        for (ExerciseRepository.ExerciseIdentityRow r : exerciseRepository.findIdentityRowsIncludingDeleted(createdBy)) {
            String key = ExerciseHistoryResolver.identityKey(r.getCatalogId(), r.getName());
            if (wanted.contains(key)) {
                addRow(keyByRow, rangesByKey, key, r.getId(), r.getRepMin(), r.getRepMax());
            }
        }
        Blocks blocks = readBlocks(createdBy, slots);
        Map<String, List<Trained>> trainedByKey = readTrained(createdBy, keyByRow, blocks.custom());

        Map<UUID, SlotHistory> out = new HashMap<>();
        for (Slot slot : slots) {
            String key = keyOf(slot.row());
            out.put(slot.row().getId(), history(slot.templateDay(), key,
                trainedByKey.getOrDefault(key, List.of()), blocks, rangesByKey.get(key)));
        }
        return out;
    }

    private static String keyOf(ExerciseEntity row) {
        return ExerciseHistoryResolver.identityKey(row);
    }

    private static void addRow(Map<UUID, String> keyByRow, Map<String, Map<UUID, int[]>> rangesByKey,
                               String key, UUID rowId, int repMin, int repMax) {
        keyByRow.put(rowId, key);
        rangesByKey.computeIfAbsent(key, k -> new HashMap<>()).put(rowId, new int[] {repMin, repMax});
    }

    private static boolean isBlockDay(WorkoutSessionEntity day) {
        return day.getMesocycleId() != null && !CUSTOM.equals(day.getOrigin());
    }

    private Blocks readBlocks(UUID createdBy, List<Slot> slots) {
        Set<UUID> blockIds = slots.stream().map(Slot::templateDay).filter(SlotHistoryResolver::isBlockDay)
            .map(WorkoutSessionEntity::getMesocycleId).collect(Collectors.toSet());
        if (blockIds.isEmpty()) {
            return new Blocks(List.of(), Map.of(), Set.of(), Map.of());
        }
        // Filtered by block id only: the result holds the days AND their instances.
        List<WorkoutSessionEntity> days = new ArrayList<>();
        Set<UUID> custom = new HashSet<>();
        for (WorkoutSessionEntity s : workoutSessionRepository
                .findByCreatedByAndMesocycleIdInOrderByOrderIndexAsc(createdBy, blockIds)) {
            if (!isBlockDay(s)) {
                custom.add(s.getId());
            } else if (s.getTemplateSessionId() == null) {
                days.add(s);
            }
        }
        Map<UUID, Set<String>> plannedByDay = new HashMap<>();
        if (!days.isEmpty()) {
            for (ExerciseEntity e : exerciseRepository.findByCreatedByAndWorkoutSessionIdInOrderByOrderIndexAsc(
                    createdBy, days.stream().map(WorkoutSessionEntity::getId).toList())) {
                plannedByDay.computeIfAbsent(e.getWorkoutSessionId(), k -> new HashSet<>()).add(keyOf(e));
            }
        }
        return new Blocks(days, plannedByDay, custom, firstDays(days, slots));
    }

    private static Map<UUID, UUID> firstDays(List<WorkoutSessionEntity> days, List<Slot> slots) {
        Map<List<UUID>, UUID> byWorkout = new HashMap<>();
        Map<UUID, UUID> out = new HashMap<>();
        Stream.concat(days.stream(), slots.stream().map(Slot::templateDay).filter(SlotHistoryResolver::isBlockDay))
            .filter(d -> d.getWorkoutKey() != null)
            .forEach(d -> out.put(d.getId(), byWorkout.computeIfAbsent(
                List.of(d.getMesocycleId(), d.getWorkoutKey()), k -> d.getId())));
        return out;
    }

    /** Each identity's completed instances, newest first (query order). */
    private Map<String, List<Trained>> readTrained(UUID createdBy, Map<UUID, String> keyByRow, Set<UUID> custom) {
        Map<String, Map<UUID, Trained>> byKey = new HashMap<>();
        for (ExerciseSetRepository.SlotSet s : exerciseSetRepository
                .findCompletedWorkingHistoryWithDay(createdBy, List.copyOf(keyByRow.keySet()))) {
            UUID instanceId = s.set().getWorkoutSessionId();
            boolean onBlockDay = s.mesocycleId() != null && !custom.contains(instanceId);
            byKey.computeIfAbsent(keyByRow.get(s.set().getExerciseId()), k -> new LinkedHashMap<>())
                .computeIfAbsent(instanceId, id -> new Trained(new Instance(id, s.date(), new ArrayList<>()),
                    onBlockDay ? s.templateSessionId() : null, onBlockDay ? s.mesocycleId() : null))
                .instance().sets().add(s.set());
        }
        Map<String, List<Trained>> out = new HashMap<>();
        byKey.forEach((key, instances) -> out.put(key, List.copyOf(instances.values())));
        return out;
    }

    private SlotHistory history(WorkoutSessionEntity slotDay, String key, List<Trained> trained, Blocks blocks,
                                Map<UUID, int[]> rangeByRow) {
        List<Instance> shared = trained.stream().map(Trained::instance).toList();
        Best allTimeBest = best(shared);
        Set<UUID> split = isBlockDay(slotDay) ? splitDays(slotDay, key, trained, blocks) : Set.of();
        List<Instance> day = onDay(trained, slotDay.getId(), blocks);
        if (split.size() < 2) {
            return new SlotHistory(Scope.SHARED, Source.SHARED, shared, day, allTimeBest, List.of(), rangeByRow);
        }
        return new SlotHistory(Scope.DAY, source(shared, day), shared, day, allTimeBest,
            dayBests(slotDay, split, trained, blocks), rangeByRow);
    }

    /** The places of the slot's own block that plan or ever trained the identity, dropped days included (spec §5.2). */
    private static Set<UUID> splitDays(WorkoutSessionEntity slotDay, String key, List<Trained> trained, Blocks blocks) {
        UUID blockId = slotDay.getMesocycleId();
        Set<UUID> split = new HashSet<>();
        split.add(blocks.place(slotDay.getId()));
        blocks.days().stream()
            .filter(d -> blockId.equals(d.getMesocycleId()))
            .map(WorkoutSessionEntity::getId)
            .filter(id -> blocks.plannedByDay().getOrDefault(id, Set.of()).contains(key))
            .map(blocks::place)
            .forEach(split::add);
        trained.stream()
            .filter(t -> blockId.equals(t.blockId()))
            .map(Trained::dayId)
            .filter(Objects::nonNull)
            .map(blocks::place)
            .forEach(split::add);
        return split;
    }

    /**
     * A day is stale when the exercise was trained elsewhere more than {@code dayMaxLagDays} later (spec §5.3).
     * The age is relative to the other days, never to today. Without both dates a day is not stale.
     */
    private Source source(List<Instance> shared, List<Instance> day) {
        if (day.isEmpty()) {
            return Source.FIRST_ON_DAY;
        }
        LocalDate newestShared = shared.getFirst().date();
        LocalDate newestOnDay = day.getFirst().date();
        boolean stale = newestShared != null && newestOnDay != null
            && ChronoUnit.DAYS.between(newestOnDay, newestShared) > styleProperties.dayMaxLagDays();
        return stale ? Source.DAY_STALE : Source.DAY;
    }

    /** The split's live days plus the slot's own, in block order (spec §5.6); of a workout on many days one. */
    private static List<DayBest> dayBests(WorkoutSessionEntity slotDay, Set<UUID> split, List<Trained> trained,
                                          Blocks blocks) {
        List<WorkoutSessionEntity> days = new ArrayList<>(blocks.days());
        if (days.stream().noneMatch(d -> d.getId().equals(slotDay.getId()))) {
            days.add(slotDay);
        }
        Map<UUID, WorkoutSessionEntity> byPlace = new HashMap<>();
        days.stream().filter(d -> split.contains(blocks.place(d.getId())))
            .sorted(Comparator.comparingInt((WorkoutSessionEntity d) -> nearness(d, slotDay))
                .thenComparingInt(WorkoutSessionEntity::getOrderIndex))
            .forEach(d -> byPlace.putIfAbsent(blocks.place(d.getId()), d));
        return byPlace.values().stream()
            .sorted(Comparator.comparingInt(WorkoutSessionEntity::getOrderIndex))
            .map(d -> new DayBest(d.getId(), d.getDayLabel(), d.getWeekVariant() == null ? null : d.getType(),
                d.getId().equals(slotDay.getId()),
                best(onDay(trained, d.getId(), blocks))))
            .toList();
    }

    /** Which day names a workout: the slot's own, else one of its week, else any. */
    private static int nearness(WorkoutSessionEntity day, WorkoutSessionEntity slotDay) {
        return day.getId().equals(slotDay.getId()) ? 0
            : Objects.equals(day.getWeekVariant(), slotDay.getWeekVariant()) ? 1 : 2;
    }

    private static List<Instance> onDay(List<Trained> trained, UUID dayId, Blocks blocks) {
        UUID place = blocks.place(dayId);
        return trained.stream().filter(t -> t.dayId() != null && place.equals(blocks.place(t.dayId())))
            .map(Trained::instance).toList();
    }

    /** The record order: heaviest, then most reps, then the earliest date. A missing weight is never a record. */
    private static Best best(List<Instance> instances) {
        return instances.stream()
            .flatMap(i -> i.sets().stream()
                .filter(s -> s.getWeightKg() != null)
                .map(s -> new Best(s.getWeightKg(), s.getReps(), i.date() != null ? i.date() : setDate(s))))
            .max(Comparator.comparing(Best::weightKg)
                .thenComparing(Best::reps)
                .thenComparing(Best::date, Comparator.reverseOrder()))
            .orElse(null);
    }

    /** The same fallback date as {@code ExerciseRecordService.setDate}. */
    private static LocalDate setDate(ExerciseSetEntity s) {
        Instant at = s.getDoneAt() != null ? s.getDoneAt() : s.getCreatedAt();
        return at.atZone(ZoneId.systemDefault()).toLocalDate();
    }
}
