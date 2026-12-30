package io.mrkuhne.mezo.feature.meal.service;

import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import io.mrkuhne.mezo.feature.nutrition.service.DailyTargets;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

/** The day's own food targets, for {@link StandingType#TARGETS}: the numbers every screen shows (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class TargetsStandingReader implements StandingReader {

    private final FuelDayService fuelDays;

    @Override
    public StandingType type() {
        return StandingType.TARGETS;
    }

    @Override
    public List<StandingFact> read(UUID user, LocalDate asOf) {
        DailyTargets t = fuelDays.dailyTargets(user, asOf);
        return List.of(StandingFact.of(StandingType.TARGETS, null, HuText.grouped(t.kcal()) + " kcal, " + t.p()
            + " g fehérje, " + t.c() + " g szénhidrát, " + t.f() + " g zsír"));
    }
}
