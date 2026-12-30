package io.mrkuhne.mezo.feature.auth.service;

import io.mrkuhne.mezo.feature.auth.repository.LearningPauseRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.port.LearningPausePort;
import java.time.Instant;
import java.time.LocalDate;
import java.util.Collection;
import java.util.HashSet;
import java.util.List;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.function.Predicate;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The learning pause for the one context assembler (mezo-r36n9.585): the same rules as {@link LearningPauseService}. */
@Service
@RequiredArgsConstructor
public class LearningPauseFacts implements LearningPausePort {

    private final LearningPauseService pause;
    private final LearningPauseRepository pauses;

    @Override
    @Transactional(readOnly = true)
    public Set<LocalDate> pausedDays(UUID user, LocalDate from, LocalDate to) {
        return pause.pausedDays(user, from, to);
    }

    @Override
    @Transactional(readOnly = true)
    public Set<UUID> pausedRows(UUID user, Collection<LifeFact> facts) {
        Set<UUID> ids = facts.stream().map(LifeFact::sourceId).filter(Objects::nonNull).collect(Collectors.toSet());
        if (ids.isEmpty()) {
            return Set.of();
        }
        Set<UUID> rows = new HashSet<>(pauses.taintedAmong(ids));
        List<Instant> recorded = facts.stream().map(LifeFact::recordedAt).filter(Objects::nonNull).sorted().toList();
        if (!recorded.isEmpty()) {
            Predicate<Instant> paused = pause.pausedPredicate(user, recorded.getFirst(),
                recorded.getLast().plusNanos(1_000));
            facts.stream().filter(f -> f.sourceId() != null && paused.test(f.recordedAt()))
                .forEach(f -> rows.add(f.sourceId()));
        }
        return rows;
    }
}
