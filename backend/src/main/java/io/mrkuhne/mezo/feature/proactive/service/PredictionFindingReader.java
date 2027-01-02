package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.lifelog.fact.Certainty;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFinding;
import io.mrkuhne.mezo.feature.lifelog.port.FindingReader;
import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import io.mrkuhne.mezo.feature.proactive.repository.PredictionRepository;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What Atlas foretold and how it turned out (mezo-r36n9.585, spec §5.3); what ran out without a number is left out. */
@Service
@RequiredArgsConstructor
public class PredictionFindingReader implements FindingReader {

    private final PredictionRepository predictions;

    @Override
    public FindingType type() {
        return FindingType.PREDICTION;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFinding> read(UUID user, LocalDate from, LocalDate to) {
        return predictions.findByCreatedByOrderByValidFromDescGeneratedAtDesc(user).stream()
            .filter(prediction -> !PredictionEntity.STATUS_EXPIRED.equals(prediction.getStatus()))
            .filter(prediction -> !prediction.getValidFrom().isAfter(to) && !prediction.getValidTo().isBefore(from))
            .map(prediction -> finding(prediction, to)).toList();
    }

    private static LifeFinding finding(PredictionEntity prediction, LocalDate to) {
        // a text about a past day does not know yet how it ended
        boolean open = PredictionEntity.STATUS_PENDING.equals(prediction.getStatus())
            || prediction.getValidTo().isAfter(to);
        return LifeFinding.of(FindingType.PREDICTION, prediction.getId(), prediction.getTitle()
                + (open || prediction.getActual() == null ? "" : " (" + prediction.getActual() + ")"),
            prediction.getExpertKey() == null ? "heti jóslat" : "szakértők", prediction.getValidFrom(),
            prediction.getValidTo(), open ? Certainty.OPEN
                : PredictionEntity.STATUS_VALIDATED.equals(prediction.getStatus()) ? Certainty.CONFIRMED : Certainty.REFUTED);
    }
}
