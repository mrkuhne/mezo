package io.mrkuhne.mezo.feature.biometrics.sleep.service;

import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepGoalRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The sleep goal he set, for {@link StandingType#SLEEP_GOAL}; the app's default is not his goal (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class SleepGoalStandingReader implements StandingReader {

    private static final double MINUTES_PER_HOUR = 60;

    private final SleepGoalRepository sleepGoals;
    private final SleepAnchorPort anchors;

    @Override
    public StandingType type() {
        return StandingType.SLEEP_GOAL;
    }

    @Override
    @Transactional(readOnly = true)
    public List<StandingFact> read(UUID user, LocalDate asOf) {
        return sleepGoals.findByCreatedByAndDeletedFalse(user).map(goal -> {
            SleepAnchorPort.SleepAnchor times = anchors.resolve(user);
            return List.of(StandingFact.of(StandingType.SLEEP_GOAL, goal.getId(),
                HuText.num(goal.getTargetMinutes() / MINUTES_PER_HOUR, 1) + " óra, lefekvés " + times.bed()
                    + ", ébredés " + times.wake()));
        }).orElse(List.of());
    }
}
