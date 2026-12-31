package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import io.mrkuhne.mezo.feature.train.entity.RunningBlockEntity;
import io.mrkuhne.mezo.feature.train.repository.RunningBlockRepository;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The running plan of the day, for {@link StandingType#RUNNING_BLOCK}: gone before its start and after its end. */
@Service
@RequiredArgsConstructor
public class RunningBlockStandingReader implements StandingReader {

    private static final String ACTIVE = "active";

    private final RunningBlockRepository blocks;

    @Override
    public StandingType type() {
        return StandingType.RUNNING_BLOCK;
    }

    @Override
    @Transactional(readOnly = true)
    public List<StandingFact> read(UUID user, LocalDate asOf) {
        return blocks.findByCreatedByAndStatusAndDeletedFalse(user, ACTIVE).stream()
            .filter(b -> runsOn(b, asOf))
            .map(b -> StandingFact.of(StandingType.RUNNING_BLOCK, b.getId(),
                PlanWords.blockWeek(b.getTitle(), b.getStartDate(), b.getWeeks(), asOf))).toList();
    }

    private static boolean runsOn(RunningBlockEntity b, LocalDate day) {
        return (b.getStartDate() == null || !day.isBefore(b.getStartDate()))
            && (b.getEndDate() == null || !day.isAfter(b.getEndDate()));
    }
}
