package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.train.entity.RunSessionLogEntity;
import io.mrkuhne.mezo.feature.train.repository.RunSessionLogRepository;
import java.time.LocalDate;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The runs logged on a running block as facts (mezo-r36n9.585); such a log has no clock time. */
@Service
@RequiredArgsConstructor
public class RunFactReader implements FactReader {

    private final RunSessionLogRepository runs;

    @Override
    public FactType type() {
        return FactType.RUN;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        return runs.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(user, from, to).stream()
            .sorted(Comparator.comparing(RunSessionLogEntity::getDate).thenComparing(RunSessionLogEntity::getId))
            .map(RunFactReader::fact).toList();
    }

    private static LifeFact fact(RunSessionLogEntity r) {
        boolean estimated = Boolean.TRUE.equals(r.getKcalIsEstimate());
        return LifeFact.of(FactType.RUN, r.getId(), r.getDate())
            .headline("Futás: " + LoggedMovements.summary(r)
                + (r.getKcal() == null || estimated ? "" : ", " + r.getKcal() + " kcal"))
            .detail(r.getHrRecoverySec() == null ? "" : "pulzusmegnyugvás " + r.getHrRecoverySec() + " mp")
            .note(r.getNotes())
            .measure(Measure.DURATION_MIN, r.getDurationMin())
            .measure(Measure.ROUNDS, r.getCompletedRounds())
            .measure(Measure.RPE, r.getRpeActual())
            .measure(Measure.HR_RECOVERY_S, r.getHrRecoverySec())
            .measure(estimated ? Measure.KCAL_ESTIMATE : Measure.KCAL, r.getKcal())
            .measure(Measure.COUNT, 1)
            .recordedAt(r.getCreatedAt())
            .build();
    }
}
