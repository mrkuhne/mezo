package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The running strength block, for {@link StandingType#MESOCYCLE} (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class MesocycleStandingReader implements StandingReader {

    private static final String ACTIVE = "active";

    private final MesocycleRepository mesocycles;

    @Override
    public StandingType type() {
        return StandingType.MESOCYCLE;
    }

    @Override
    @Transactional(readOnly = true)
    public List<StandingFact> read(UUID user, LocalDate asOf) {
        return mesocycles.findByCreatedByAndStatusAndDeletedFalse(user, ACTIVE).stream()
            .map(m -> StandingFact.of(StandingType.MESOCYCLE, m.getId(), headline(m, asOf))).toList();
    }

    private static String headline(MesocycleEntity m, LocalDate asOf) {
        return PlanWords.blockWeek(m.getTitle(), m.getStartDate(), m.getWeeks(), asOf)
            + (m.getSplit() == null || m.getSplit().isBlank() ? "" : " (" + m.getSplit().strip() + ")");
    }
}
