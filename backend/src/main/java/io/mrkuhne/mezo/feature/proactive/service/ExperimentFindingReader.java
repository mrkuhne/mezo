package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.lifelog.fact.Certainty;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFinding;
import io.mrkuhne.mezo.feature.lifelog.port.FindingReader;
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentEntity;
import io.mrkuhne.mezo.feature.proactive.repository.ExperimentRepository;
import java.time.LocalDate;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The experiments he took on (mezo-r36n9.585, spec §5.3): the one that runs, and what the finished ones showed. */
@Service
@RequiredArgsConstructor
public class ExperimentFindingReader implements FindingReader {

    private final ExperimentRepository experiments;

    @Override
    public FindingType type() {
        return FindingType.EXPERIMENT;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFinding> read(UUID user, LocalDate from, LocalDate to) {
        return experiments.findByCreatedByAndStatusInOrderByGeneratedAtDesc(user,
                List.of(ExperimentEntity.STATUS_ACTIVE, ExperimentEntity.STATUS_COMPLETED)).stream()
            .filter(experiment -> experiment.getStartDate() != null && !experiment.getStartDate().isAfter(to)
                && !lastDay(experiment).isBefore(from))
            .sorted(Comparator.comparing(ExperimentEntity::getStartDate).reversed())
            .map(experiment -> finding(experiment, to)).toList();
    }

    private static LifeFinding finding(ExperimentEntity experiment, LocalDate to) {
        boolean running = ExperimentEntity.STATUS_ACTIVE.equals(experiment.getStatus()) || lastDay(experiment).isAfter(to);
        boolean undecided = running || experiment.getVerdict() == null
            || ExperimentEntity.VERDICT_INSUFFICIENT.equals(experiment.getVerdict());
        return LifeFinding.of(FindingType.EXPERIMENT, experiment.getId(), experiment.getTitle()
                + (running || experiment.getOutcome() == null ? "" : ". Eredmény: " + experiment.getOutcome()),
            ExperimentEntity.SOURCE_COUNCIL.equals(experiment.getSource()) ? "szakértők" : "Atlas",
            experiment.getStartDate(), lastDay(experiment), undecided ? Certainty.OPEN : Certainty.COMPUTED);
    }

    private static LocalDate lastDay(ExperimentEntity experiment) {
        return experiment.getStartDate().plusDays(Math.max(1, experiment.getTotalDays()) - 1L);
    }
}
