package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.lifelog.service.OwnerClock;
import io.mrkuhne.mezo.feature.train.entity.ExerciseCatalogEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseDiscomfortEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseFeedbackEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseSetEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseCatalogRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseDiscomfortRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseFeedbackRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseSetRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The finished gym sessions, and the exercises that felt bad, as facts (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class GymFactReader implements FactReader {

    private static final int PAIN_MAX = 3;
    private static final int PUMP_MAX = 4;
    private static final int WORKLOAD_MAX = 3;
    private static final int SECONDS_PER_MINUTE = 60;
    private static final String CATALOG_KEY = "c:";
    private static final String NAME_KEY = "n:";

    private final WorkoutSessionRepository sessions;
    private final ExerciseSetRepository sets;
    private final ExerciseRepository exercises;
    private final ExerciseFeedbackRepository feedback;
    private final ExerciseDiscomfortRepository discomforts;
    private final ExerciseCatalogRepository catalog;
    private final OwnerClock ownerClock;

    @Override
    public FactType type() {
        return FactType.GYM;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        List<LifeFact> facts = new ArrayList<>(sessionFacts(user, from, to));
        facts.addAll(discomfortFacts(user, from, to));
        facts.sort(Comparator.comparing(LifeFact::day));
        return List.copyOf(facts);
    }

    private List<LifeFact> sessionFacts(UUID user, LocalDate from, LocalDate to) {
        List<WorkoutSessionEntity> done = sessions.findDoneInstancesBetween(user, from, to);
        if (done.isEmpty()) {
            return List.of();
        }
        List<UUID> ids = done.stream().map(WorkoutSessionEntity::getId).toList();
        Map<UUID, List<ExerciseSetEntity>> setsOf = sets.findWorkingSetsInSessions(user, ids).stream()
            .collect(Collectors.groupingBy(ExerciseSetEntity::getWorkoutSessionId));
        Map<UUID, List<ExerciseFeedbackEntity>> feedbackOf = feedback
            .findByCreatedByAndWorkoutSessionIdIn(user, ids).stream()
            .collect(Collectors.groupingBy(ExerciseFeedbackEntity::getWorkoutSessionId));
        Map<UUID, ExerciseEntity> byId = exercisesOf(user, setsOf.values(), feedbackOf.values());
        return done.stream().map(s -> fact(s, setsOf.getOrDefault(s.getId(), List.of()),
            feedbackOf.getOrDefault(s.getId(), List.of()), byId)).toList();
    }

    /** Editing a day of the plan replaces its exercises; what he did with the old ones keeps their names. */
    private Map<UUID, ExerciseEntity> exercisesOf(UUID user, Collection<List<ExerciseSetEntity>> setRows,
        Collection<List<ExerciseFeedbackEntity>> feedbackRows) {
        List<UUID> ids = new ArrayList<>();
        setRows.forEach(rows -> rows.forEach(s -> ids.add(s.getExerciseId())));
        feedbackRows.forEach(rows -> rows.forEach(f -> ids.add(f.getExerciseId())));
        return ids.isEmpty() ? Map.of()
            : exercises.findOwnedByIdIncludingDeleted(user, ids.stream().distinct().toList()).stream()
                .collect(Collectors.toMap(ExerciseEntity::getId, Function.identity()));
    }

    private LifeFact fact(WorkoutSessionEntity session, List<ExerciseSetEntity> done,
        List<ExerciseFeedbackEntity> felt, Map<UUID, ExerciseEntity> byId) {
        BigDecimal volume = done.stream().filter(s -> s.getWeightKg() != null)
            .map(s -> s.getWeightKg().multiply(BigDecimal.valueOf(s.getReps())))
            .reduce(BigDecimal.ZERO, BigDecimal::add);
        Integer minutes = minutes(session);
        StringBuilder headline = new StringBuilder("Edzés: ").append(label(session));
        if (!done.isEmpty()) {
            headline.append(", ").append(done.size()).append(" munkasorozat");
        }
        if (volume.signum() > 0) {
            headline.append(", ").append(HuText.grouped(Math.round(volume.doubleValue()))).append(" kg");
        }
        if (minutes != null) {
            headline.append(", ").append(minutes).append(" perc");
        }
        return LifeFact.of(FactType.GYM, session.getId(), session.getDate())
            .at(ownerClock.timeOn(session.getDate(), session.getStartedAt()))
            .headline(headline.toString())
            .detail(detail(done, felt, byId))
            .note(note(session, done, byId))
            .measure(Measure.SETS, done.isEmpty() ? null : done.size())
            .measure(Measure.VOLUME_KG, volume.signum() > 0 ? volume : null)
            .measure(Measure.DURATION_MIN, minutes)
            .measure(Measure.JOINT_PAIN, felt.stream().map(ExerciseFeedbackEntity::getJointPain)
                .filter(Objects::nonNull).max(Comparator.naturalOrder()).orElse(null))
            .measure(Measure.WORKLOAD, average(felt))
            .measure(Measure.COUNT, 1)
            .recordedAt(session.getCreatedAt())
            .build();
    }

    private static String label(WorkoutSessionEntity session) {
        return session.getDayLabel() == null || session.getDayLabel().isBlank() ? "saját edzés"
            : session.getDayLabel().strip();
    }

    /** The measured training time; a session closed by itself has none, and an estimate is not a fact. */
    private static Integer minutes(WorkoutSessionEntity session) {
        return session.getActiveSeconds() == null || session.getActiveSeconds() < SECONDS_PER_MINUTE ? null
            : Math.round(session.getActiveSeconds() / (float) SECONDS_PER_MINUTE);
    }

    private static Double average(List<ExerciseFeedbackEntity> felt) {
        var workload = felt.stream().map(ExerciseFeedbackEntity::getWorkload).filter(Objects::nonNull)
            .mapToInt(Number::intValue).average();
        return workload.isPresent() ? workload.getAsDouble() : null;
    }

    private static String detail(List<ExerciseSetEntity> done, List<ExerciseFeedbackEntity> felt,
        Map<UUID, ExerciseEntity> byId) {
        Map<UUID, List<ExerciseSetEntity>> perExercise = done.stream()
            .sorted(Comparator.comparingInt((ExerciseSetEntity s) -> order(byId.get(s.getExerciseId())))
                .thenComparing(ExerciseSetEntity::getExerciseId))
            .collect(Collectors.groupingBy(ExerciseSetEntity::getExerciseId, LinkedHashMap::new, Collectors.toList()));
        Map<UUID, ExerciseFeedbackEntity> feltOf = felt.stream()
            .collect(Collectors.toMap(ExerciseFeedbackEntity::getExerciseId, Function.identity(), (a, b) -> b));
        String exercisesText = perExercise.entrySet().stream()
            .map(e -> name(byId.get(e.getKey())) + " " + e.getValue().size() + " sorozat, legjobb " + best(e.getValue())
                + answers(feltOf.get(e.getKey())))
            .collect(Collectors.joining("; "));
        String pain = felt.stream().filter(f -> f.getJointPain() != null && f.getJointPain() > 1)
            .map(f -> name(byId.get(f.getExerciseId())) + " " + f.getJointPain() + "/" + PAIN_MAX)
            .sorted().collect(Collectors.joining(", "));
        return exercisesText + (pain.isEmpty() ? "" : (exercisesText.isEmpty() ? "" : "; ") + "ízületi fájdalom: " + pain);
    }

    private static String best(List<ExerciseSetEntity> done) {
        ExerciseSetEntity top = done.stream().max(Comparator
            .comparing(ExerciseSetEntity::getWeightKg, Comparator.nullsFirst(Comparator.naturalOrder()))
            .thenComparing(ExerciseSetEntity::getReps)).orElseThrow();
        return (top.getWeightKg() == null ? top.getReps() + " ismétlés"
            : HuText.num(top.getWeightKg()) + " kg × " + top.getReps())
            + (top.getRir() == null ? "" : " (RIR " + top.getRir() + ")");
    }

    /** What he answered after the exercise; „pont jó” is the quiet middle of the second question. */
    private static String answers(ExerciseFeedbackEntity felt) {
        if (felt == null) {
            return "";
        }
        String amount = felt.getWorkload() == null ? "" : switch (felt.getWorkload()) {
            case 1 -> ", kevés volt";
            case WORKLOAD_MAX -> ", sok volt";
            default -> "";
        };
        return (felt.getPump() == null ? "" : ", pumpa " + felt.getPump() + "/" + PUMP_MAX) + amount;
    }

    /** What he wrote at the end, then what he wrote to a set, each with the exercise it belongs to. */
    private static String note(WorkoutSessionEntity session, List<ExerciseSetEntity> done,
        Map<UUID, ExerciseEntity> byId) {
        return Stream.concat(Stream.ofNullable(session.getClosingNote()),
                done.stream().filter(s -> s.getNote() != null && !s.getNote().isBlank())
                    .map(s -> name(byId.get(s.getExerciseId())) + ": " + s.getNote().strip()))
            .filter(words -> !words.isBlank()).distinct().collect(Collectors.joining("; "));
    }

    private static int order(ExerciseEntity exercise) {
        return exercise == null || exercise.getOrderIndex() == null ? Integer.MAX_VALUE : exercise.getOrderIndex();
    }

    private static String name(ExerciseEntity exercise) {
        return exercise == null ? "gyakorlat" : exercise.getName();
    }

    /** Told at a swap („nem esik jól”), so it belongs to the day even when no session was finished. */
    private List<LifeFact> discomfortFacts(UUID user, LocalDate from, LocalDate to) {
        List<ExerciseDiscomfortEntity> rows = discomforts
            .findByCreatedByAndNotedOnBetweenAndDeletedFalseOrderByNotedOnAscIdentityKeyAsc(user, from, to);
        List<UUID> catalogIds = rows.stream().map(ExerciseDiscomfortEntity::getCatalogId).filter(Objects::nonNull)
            .distinct().toList();
        Map<UUID, String> names = catalogIds.isEmpty() ? Map.of() : catalog.findByIdIn(catalogIds).stream()
            .collect(Collectors.toMap(ExerciseCatalogEntity::getId, ExerciseCatalogEntity::getName));
        return rows.stream().map(d -> LifeFact.of(FactType.GYM, d.getId(), d.getNotedOn())
            .headline("Nem esett jól egy gyakorlat: " + badOne(d, names))
            .recordedAt(d.getCreatedAt())
            .build()).toList();
    }

    private static String badOne(ExerciseDiscomfortEntity d, Map<UUID, String> names) {
        if (d.getCatalogId() != null && names.containsKey(d.getCatalogId())) {
            return names.get(d.getCatalogId());
        }
        String key = d.getIdentityKey();
        return key.startsWith(NAME_KEY) ? key.substring(NAME_KEY.length())
            : key.startsWith(CATALOG_KEY) ? "ismeretlen gyakorlat" : key;
    }
}
