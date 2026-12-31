package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.train.entity.SportSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.SportSessionRepository;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The logged sport sessions and walks as facts (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class SportFactReader implements FactReader {

    private final SportSessionRepository sessions;

    @Override
    public FactType type() {
        return FactType.SPORT;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        return LoggedMovements.sorted(
                sessions.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(user, from, to)).stream()
            .map(SportFactReader::fact).toList();
    }

    private static LifeFact fact(SportSessionEntity s) {
        boolean estimated = Boolean.TRUE.equals(s.getKcalIsEstimate());
        return LifeFact.of(FactType.SPORT, s.getId(), s.getDate())
            .at(HuText.clock(s.getTime()))
            .headline("Mozgás: " + LoggedMovements.summary(s)
                + (s.getKcal() == null || estimated ? "" : ", " + s.getKcal() + " kcal"))
            .detail(detail(s))
            .note(s.getNotes())
            .measure(Measure.DURATION_MIN, s.getDurationMin())
            .measure(Measure.RPE, s.getRpe() != null ? s.getRpe() : s.getIntensity())
            .measure(Measure.SHOULDER_STRAIN, s.getShoulderStrain())
            .measure(Measure.ROUNDS, s.getRounds())
            .measure(estimated ? Measure.KCAL_ESTIMATE : Measure.KCAL, s.getKcal())
            .measure(Measure.COUNT, 1)
            .recordedAt(s.getCreatedAt())
            .kind(s.getSport())
            .build();
    }

    private static String detail(SportSessionEntity s) {
        List<String> parts = new ArrayList<>();
        if (s.getSetsPlayed() != null) {
            parts.add(s.getSetsPlayed() + " szett");
        }
        if (s.getShoulderStrain() != null) {
            parts.add("vállterhelés " + s.getShoulderStrain() + "/10");
        }
        if (s.getJumpCount() != null) {
            parts.add(s.getJumpCount() + " ugrás");
        }
        if (s.getRounds() != null) {
            parts.add(s.getRounds() + " kör");
        }
        return String.join(", ", parts);
    }
}
