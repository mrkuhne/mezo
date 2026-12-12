package io.mrkuhne.mezo.feature.atlas.view.tools;

import io.mrkuhne.mezo.feature.atlas.core.turn.AtlasTurnGuidance;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.Optional;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/** When to call {@code show_view}: one short paragraph in the turn's volatile context. */
@Component
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_VIEW_SWITCH, havingValue = "true")
public class AtlasViewGuidance implements AtlasTurnGuidance {

    private static final String TEXT = "[Nézetek] Ha a user számot, trendet, összevetést vagy napi/heti áttekintést kér a saját adataiból, "
        + "hívd a show_view eszközt: az app natív blokkot rajzol a válasz alá, a számokat a szerver olvassa. "
        + "A válaszszöveg maradjon teljes, és csak olyan számot írj le, amelyet az eszköz összegzése vagy egy másik olvasás megadott. "
        + "Összefüggést sosem fogalmazz ok-okozatként (\"együtt jár\", nem \"miatt\").";

    @Override
    public Optional<String> guidance(UUID owner, String userMessage) {
        return Optional.of(TEXT);
    }

    @Override
    public int order() {
        return 10;
    }
}
