package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The running strength block, for {@link StandingType#MESOCYCLE} (mezo-r36n9.585): its week, and what he noted to its
 * exercises. Such a note stays with the exercise from session to session, so it holds longer than a day.
 */
@Service
@RequiredArgsConstructor
public class MesocycleStandingReader implements StandingReader {

    private static final String ACTIVE = "active";

    private final MesocycleRepository mesocycles;
    private final WorkoutSessionRepository sessions;
    private final ExerciseRepository exercises;

    @Override
    public StandingType type() {
        return StandingType.MESOCYCLE;
    }

    @Override
    @Transactional(readOnly = true)
    public List<StandingFact> read(UUID user, LocalDate asOf) {
        return mesocycles.findByCreatedByAndStatusAndDeletedFalse(user, ACTIVE).stream()
            .flatMap(m -> Stream.of(headline(m, asOf), notes(user, m.getId())).filter(words -> !words.isEmpty())
                .map(words -> StandingFact.of(StandingType.MESOCYCLE, m.getId(), words))).toList();
    }

    private String notes(UUID user, UUID block) {
        List<UUID> days = sessions.findByCreatedByAndMesocycleIdInOrderByOrderIndexAsc(user, List.of(block)).stream()
            .filter(day -> day.getDate() == null).map(WorkoutSessionEntity::getId).toList();
        String notes = days.isEmpty() ? "" : exercises
            .findByCreatedByAndWorkoutSessionIdInOrderByOrderIndexAsc(user, days).stream()
            .filter(e -> e.getNote() != null && !e.getNote().isBlank())
            .map(e -> e.getName() + " " + HuText.quoted(e.getNote())).distinct().collect(Collectors.joining(", "));
        return notes.isEmpty() ? "" : "a saját jegyzetei a gyakorlatokhoz: " + notes;
    }

    private static String headline(MesocycleEntity m, LocalDate asOf) {
        return PlanWords.blockWeek(m.getTitle(), m.getStartDate(), m.getWeeks(), asOf)
            + (m.getSplit() == null || m.getSplit().isBlank() ? "" : " (" + m.getSplit().strip() + ")");
    }
}
