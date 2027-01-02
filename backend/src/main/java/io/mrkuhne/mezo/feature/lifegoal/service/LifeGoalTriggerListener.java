package io.mrkuhne.mezo.feature.lifegoal.service;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.port.FactChangeListener;
import io.mrkuhne.mezo.feature.lifelog.port.FactsChangedEvent;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * Az azonnali ha–akkor triggerek belépője (mezo-iizd.7), a közös változásjelzésen (mezo-r36n9.585): a mentés után pár
 * másodperccel, a kérés-szálon kívül fut, akárhonnan jött a naplózás. Javítás és törlés is jelez, de baj nélkül: a
 * terv a nap mostani állapotát nézi, és egy napra egyszer szólal meg. Egy lezárt napról ugyanaddig szól, ameddig a
 * késleltetett tervek ({@link LifeGoalTriggerService#DELAYED_CLOSED_DAYS}), egy régebbi pótlás néma. A késleltetett
 * tervek nem itt, hanem a {@code LifeGoalEvalJob} következő futásában szólalnak meg (spec D-3).
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.LIFEGOAL_SWITCH, havingValue = "true")
public class LifeGoalTriggerListener implements FactChangeListener {

    private final LifeGoalTriggerService triggerService;

    @Override
    public void onFactsChanged(FactsChangedEvent event) {
        fire(event, FactType.CHECK_IN, LifeGoalTriggerRules.CHECKIN_TRIGGERS);
        fire(event, FactType.SPORT, List.of(LifeGoalTriggerRules.SPORT_SESSION_LOGGED));
    }

    private void fire(FactsChangedEvent event, FactType type, List<String> sources) {
        LocalDate today = LocalDate.now();
        for (LocalDate day : event.days(type::equals, today.minusDays(LifeGoalTriggerService.DELAYED_CLOSED_DAYS), today)) {
            sources.forEach(source -> fire(event.userId(), source, day));
        }
    }

    /** The change is told once, so one failing plan must not take the others with it. */
    private void fire(UUID user, String source, LocalDate day) {
        try {
            triggerService.fireImmediate(user, source, day);
        } catch (Exception e) {
            log.warn("Life-goal trigger evaluation after {} failed for user {}", source, user, e);
        }
    }
}
