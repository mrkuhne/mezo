package io.mrkuhne.mezo.feature.atlas.interaction.service;

import io.mrkuhne.mezo.feature.atlas.core.text.UntrustedContent;
import io.mrkuhne.mezo.feature.atlas.core.turn.AtlasTurnGuidance;
import io.mrkuhne.mezo.feature.atlas.interaction.config.InteractionProperties;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * Reacts to the marker {@code [atlas-interaction:<uuid>]} at the start of a user message: the turn then knows what the
 * owner tapped and what they want to do with it. An unknown, expired or foreign id, or odd input, gives nothing.
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_INTERACTION_SWITCH, havingValue = "true")
public class InteractionTurnGuidance implements AtlasTurnGuidance {

    /** The marker the client puts in front of the first message of an interaction. */
    public static final String MARKER_PREFIX = "[atlas-interaction:";

    private static final Pattern MARKER = Pattern.compile("^\\s*\\[atlas-interaction:([0-9a-fA-F-]{36})]");

    private final InteractionService interactions;
    private final InteractionProperties properties;

    @Override
    public Optional<String> guidance(UUID owner, String userMessage) {
        if (userMessage == null || !userMessage.contains(MARKER_PREFIX)) {
            return Optional.empty();
        }
        Matcher m = MARKER.matcher(userMessage);
        if (!m.find()) {
            return Optional.empty();
        }
        UUID id;
        try {
            id = UUID.fromString(m.group(1));
        } catch (IllegalArgumentException e) {
            return Optional.empty();
        }
        return interactions.live(owner, id).map(row -> {
            Map<String, Object> origin = row.getOrigin();
            Map<String, Object> opener = row.getOpener();
            StringBuilder b = new StringBuilder("A felhasználó egy konkrét dologra koppintott az appban, és erről akar beszélgetni. ")
                .append("Szándéka: ").append(row.getIntent()).append(". Tárgy: ").append(origin.get("objectKind"));
            for (String key : new String[] {"metric", "from", "to", "sceneId"}) {
                if (origin.get(key) != null) {
                    boolean free = "metric".equals(key) || "sceneId".equals(key);
                    String value = String.valueOf(origin.get(key));
                    b.append(", ").append(key).append("=").append(free ? UntrustedContent.fence(key, value) : value);
                }
            }
            b.append(". ").append(UntrustedContent.RULE).append(" Cím: ")
                .append(UntrustedContent.fence("cim", String.valueOf(opener.get("title"))))
                .append(" Ehhez a tárgyhoz és időszakhoz kapcsolódj; a bizonyítékot a megnevezett adatokból vedd, ne találj ki számot. ")
                .append("Csak együttjárást mondj, okot ne; egészségügyi diagnózist ne.");
            String text = b.toString();
            return text.length() <= properties.maxGuidanceChars() ? text : text.substring(0, properties.maxGuidanceChars());
        });
    }

    @Override
    public int order() {
        return 10;
    }
}
