package io.mrkuhne.mezo.feature.companion.reflection.service;

import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.Certainty;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFinding;
import io.mrkuhne.mezo.feature.lifelog.port.FindingReader;
import io.mrkuhne.mezo.feature.lifelog.service.OwnerClock;
import java.time.LocalDate;
import java.util.Comparator;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Stream;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The stored patterns as findings (mezo-r36n9.585): the ones in the given states that stood between the two days. */
@Component
@RequiredArgsConstructor
class PatternFindings {

    private static final String PEOPLE = "people:";
    private static final String TOPIC = "topic:";

    private final PatternRepository patterns;
    private final OwnerClock ownerClock;

    Stream<LifeFinding> read(UUID user, LocalDate from, LocalDate to, Set<String> statuses, Set<String> kinds,
                             FindingType type, Certainty certainty, Function<PatternEntity, String> headline) {
        return patterns.findByCreatedByAndStatusInAndDeletedFalse(user, statuses).stream()
            .filter(row -> kinds.contains(row.getKind()))
            .filter(row -> !ownerClock.dayOf(row.getCreatedAt()).isAfter(to))
            .filter(row -> !ownerClock.dayOf(row.getLastDetectedAt()).isBefore(from))
            .sorted(Comparator.comparing(PatternEntity::getLastDetectedAt).reversed())
            .map(row -> {
                LifeFinding finding = LifeFinding.of(type, row.getId(), headline.apply(row), source(row),
                    ownerClock.dayOf(row.getCreatedAt()), null, certainty);
                return fromHisWords(row) ? finding.aboutSomebody() : finding;
            });
    }

    private static String source(PatternEntity row) {
        return switch (row.getKind()) {
            case PatternEntity.KIND_STATISTICAL -> "mintakereső";
            case PatternEntity.KIND_AI_HYPOTHESIS -> "heti sejtés";
            default -> "észrevétel";
        };
    }

    /** It was seen in what he wrote, so it may name somebody: only numbers on both sides never do. */
    private static boolean fromHisWords(PatternEntity row) {
        if (PatternEntity.KIND_STATISTICAL.equals(row.getKind())) {
            return false;
        }
        var plan = row.getTestPlan();
        return plan == null || Stream.of(plan.seriesA(), plan.seriesB())
            .anyMatch(series -> series.startsWith(PEOPLE) || series.startsWith(TOPIC));
    }
}
