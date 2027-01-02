package io.mrkuhne.mezo.feature.lifegoal.service;

import io.mrkuhne.mezo.feature.companion.LifeGoalSource;
import io.mrkuhne.mezo.feature.companion.tools.LifeGoalText;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/** The active life goals with the day's pillars, for {@link StandingType#LIFE_GOALS} (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.LIFEGOAL_SWITCH, havingValue = "true")
public class LifeGoalStandingReader implements StandingReader {

    private final LifeGoalSource source;

    @Override
    public StandingType type() {
        return StandingType.LIFE_GOALS;
    }

    @Override
    public List<StandingFact> read(UUID user, LocalDate asOf) {
        LifeGoalSource.Summary summary = source.summary(user, asOf);
        if (summary.goals().isEmpty()) {
            return List.of();
        }
        List<StandingFact> facts = new ArrayList<>();
        summary.goals().forEach(g -> facts.add(fact(g.title() + " (" + LifeGoalText.dimensionHu(g.dimension()) + "), "
            + LifeGoalText.arrowWord(g.arrow()) + ", aznap " + g.pillarsHitToday() + "/" + g.pillarsTotal()
            + " pillér teljesült")));
        if (summary.weakestPillar() != null) {
            facts.add(fact("leggyengébb pillér: " + summary.weakestPillar()));
        }
        summary.livePlans().forEach(plan -> facts.add(fact("aznap élő terv: " + plan)));
        return facts;
    }

    private static StandingFact fact(String headline) {
        return StandingFact.of(StandingType.LIFE_GOALS, null, headline);
    }
}
