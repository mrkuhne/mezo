package io.mrkuhne.mezo.feature.biometrics.weight.service;

import io.mrkuhne.mezo.feature.biometrics.weight.repository.WeightLogRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The weigh-ins of a day as facts (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class WeightFactReader implements FactReader {

    private final WeightLogRepository weights;

    @Override
    public FactType type() {
        return FactType.WEIGHT;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        return weights.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateAscCreatedAtAsc(user, from, to).stream()
            .map(w -> LifeFact.of(FactType.WEIGHT, w.getId(), w.getDate())
                .headline("Súly: " + HuText.num(w.getWeightKg().doubleValue(), 1) + " kg")
                .note(w.getNote())
                .measure(Measure.WEIGHT_KG, w.getWeightKg())
                .recordedAt(w.getCreatedAt())
                .build())
            .toList();
    }
}
