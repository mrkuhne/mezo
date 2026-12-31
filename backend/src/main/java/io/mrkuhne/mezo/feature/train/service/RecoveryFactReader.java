package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.lifelog.service.OwnerClock;
import io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Every day a recovery period covers, as a fact of that day (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class RecoveryFactReader implements FactReader {

    private final RecoveryPeriodService recoveries;
    private final OwnerClock ownerClock;

    @Override
    public FactType type() {
        return FactType.RECOVERY;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        Map<LocalDate, RecoveryPeriodEntity> days = new TreeMap<>(recoveries.fuelDays(user, from, to));
        LocalDate today = ownerClock.today();
        // how long it still lasts is not known: the days ahead are no facts yet
        days.entrySet().removeIf(d -> d.getValue().getEndedOn() == null && d.getKey().isAfter(today));
        if (days.isEmpty()) {
            return List.of();
        }
        Set<LocalDate> resting = recoveries.protectedDates(user, from, to);
        List<LifeFact> facts = new ArrayList<>();
        days.forEach((day, period) -> facts.add(fact(day, period, resting.contains(day))));
        return List.copyOf(facts);
    }

    private static LifeFact fact(LocalDate day, RecoveryPeriodEntity period, boolean resting) {
        String estimate = PlanWords.estimate(period.getEstimate());
        return LifeFact.of(FactType.RECOVERY, period.getId(), day)
            .headline("Kímélő mód: " + PlanWords.reason(period.getCategory()) + ", "
                + (ChronoUnit.DAYS.between(period.getStartDate(), day) + 1) + ". nap"
                + (resting ? "" : ", erre a napra feloldotta"))
            .detail(estimate == null ? "" : "becsült hossz: " + estimate)
            .recordedAt(period.getCreatedAt())
            .build();
    }
}
