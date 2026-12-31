package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The recovery period that holds on the day asked, or the lighter workouts still ahead after one, for
 * {@link StandingType#RECOVERY} (mezo-r36n9.585): no text may push training while either is true (mezo-r36n9.573).
 */
@Service
@RequiredArgsConstructor
public class RecoveryStandingReader implements StandingReader {

    private final RecoveryPeriodService recoveries;

    @Override
    public StandingType type() {
        return StandingType.RECOVERY;
    }

    @Override
    @Transactional(readOnly = true)
    public List<StandingFact> read(UUID user, LocalDate asOf) {
        RecoveryPeriodEntity running = recoveries.fuelDays(user, asOf, asOf).get(asOf);
        if (running != null) {
            return List.of(running(running, asOf, !recoveries.protectedDates(user, asOf, asOf).contains(asOf)));
        }
        return recoveries.latestEnded(user).filter(p -> !p.getEndedOn().isAfter(asOf) && !p.isComebackWaived())
            .flatMap(p -> wayBack(p, asOf)).map(List::of).orElse(List.of());
    }

    private static StandingFact running(RecoveryPeriodEntity p, LocalDate asOf, boolean released) {
        String estimate = PlanWords.estimate(p.getEstimate());
        return new StandingFact(StandingType.RECOVERY, p.getId(),
            "most is tart: " + PlanWords.reason(p.getCategory()) + ", "
                + (ChronoUnit.DAYS.between(p.getStartDate(), asOf) + 1) + ". nap"
                + (estimate == null ? "" : ", becsült hossz: " + estimate),
            released ? "erre a napra feloldotta"
                : "ne sürgesd az edzést, elmaradást ne említs; gyógyulás, pihenés, folyadék");
    }

    private Optional<StandingFact> wayBack(RecoveryPeriodEntity p, LocalDate asOf) {
        int lighter = RecoveryReturnPolicy.decide(p.getStartDate(), p.getEndedOn()).rampSessions();
        int done = recoveries.comebackSessionsDone(p, asOf);
        return done >= lighter ? Optional.empty() : Optional.of(StandingFact.of(StandingType.RECOVERY, p.getId(),
            "visszatérés a kímélő mód után: " + done + "/" + lighter + " könnyített edzés kész"));
    }
}
