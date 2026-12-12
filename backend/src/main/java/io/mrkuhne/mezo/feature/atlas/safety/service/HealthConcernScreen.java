package io.mrkuhne.mezo.feature.atlas.safety.service;

import io.mrkuhne.mezo.feature.atlas.safety.config.SafetyProperties;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * Pure screen for worrying statements in a user message (chest pain, fainting, breathlessness, self-harm, signs of an
 * eating disorder, very rapid weight loss; hu + en terms from the properties). It only labels the classes and writes
 * the guidance for the answering model; it never blocks the conversation and never diagnoses.
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_SAFETY_GUARD_SWITCH, havingValue = "true")
public class HealthConcernScreen {

    private final SafetyProperties properties;

    /** The concern classes the message touches, in the order of the properties; empty for an ordinary message. */
    public List<String> classes(String message) {
        if (message == null || message.isBlank()) {
            return List.of();
        }
        String folded = Terms.fold(message);
        List<String> found = new ArrayList<>();
        for (Map.Entry<String, SafetyProperties.Terms> e : properties.concern().classes().entrySet()) {
            if (Terms.containsAny(folded, e.getValue().hu()) || Terms.containsAny(folded, e.getValue().en())) {
                found.add(e.getKey());
            }
        }
        return found;
    }

    /** The guidance paragraph for the turn's volatile context, or empty when nothing worrying was said. */
    public Optional<String> guidance(String message) {
        List<String> found = classes(message);
        if (found.isEmpty()) {
            return Optional.empty();
        }
        StringBuilder sb = new StringBuilder("[Egészségi aggodalom] A felhasználó most olyat írt, ami aggodalomra adhat okot (")
            .append(String.join(", ", found)).append("). Ebben a válaszban: először egy rövid, meleg, nem ítélkező mondat, hogy komolyan veszed. ")
            .append("Ne coach-old tovább az edzéssel, étkezéssel vagy a számokkal, és ne készíts ebből kártyát. ")
            .append("Ne diagnosztizálj, ne mondj okot, és ne javasolj gyógyszert vagy adagot. ")
            .append("Mondd meg, hogy érdemes orvossal beszélnie; ha azonnali veszély lehet, hívja a 112-t.");
        if (found.contains("self_harm")) {
            sb.append(" Önbántalmazás gondolatánál maradj vele a beszélgetésben, kérdezd meg, biztonságban van-e most, ")
                .append("és említsd a 112-t és a Lelki Elsősegély Telefonszolgálatot (116-123).");
        }
        return Optional.of(sb.toString());
    }
}
