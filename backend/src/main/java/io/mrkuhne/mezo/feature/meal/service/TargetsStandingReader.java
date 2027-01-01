package io.mrkuhne.mezo.feature.meal.service;

import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import io.mrkuhne.mezo.feature.nutrition.service.DailyTargets;
import io.mrkuhne.mezo.feature.train.service.RecoveryFuelMode;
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

    private static final String NONE_TODAY =
        "ma nincs: kímélő nap, az evést ne mérd semmihez és ne említs hiányt";
    private static final String ON_THE_ROAD = " (úton van: csak tájékoztató, ne kérd számon)";
    private static final String INJURED = " (sérülés: nem kell kevesebbet ennie, a fehérje a fő cél)";

    private final FuelDayService fuelDays;

    @Override
    public StandingType type() {
        return StandingType.TARGETS;
    }

    @Override
    public List<StandingFact> read(UUID user, LocalDate asOf) {
        return List.of(StandingFact.of(StandingType.TARGETS, null, words(user, asOf)));
    }

    /** Kihagyás S3: a sick day has no numbers to be measured by, on the road they are only for orientation. */
    private String words(UUID user, LocalDate asOf) {
        RecoveryFuelMode mode = fuelDays.recoveryMode(user, asOf).orElse(null);
        if (mode == RecoveryFuelMode.GUIDANCE) {
            return NONE_TODAY;
        }
        DailyTargets t = fuelDays.dailyTargets(user, asOf);
        String numbers = HuText.grouped(t.kcal()) + " kcal, " + t.p() + " g fehérje, " + t.c() + " g szénhidrát, "
            + t.f() + " g zsír";
        if (mode == RecoveryFuelMode.ESTIMATE) {
            return numbers + ON_THE_ROAD;
        }
        return mode == RecoveryFuelMode.MAINTENANCE ? numbers + INJURED : numbers;
    }
}
