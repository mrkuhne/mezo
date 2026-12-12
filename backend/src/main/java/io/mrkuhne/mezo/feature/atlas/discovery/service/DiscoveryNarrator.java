package io.mrkuhne.mezo.feature.atlas.discovery.service;

import io.mrkuhne.mezo.feature.atlas.core.config.AtlasTaskClass;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasInference;
import io.mrkuhne.mezo.feature.atlas.core.text.AtlasTextGuard;
import io.mrkuhne.mezo.feature.atlas.discovery.config.DiscoveryProperties;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.math.BigDecimal;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * Optional model wording of a discovery's statement, only with the narration switch on. The model gets the computed fact
 * sheet and may only reword; the answer is accepted when it passes the causal-language guard, contains no number that is
 * not in the fact sheet and passes the atlas text guard. Otherwise (and when no model answers) the template stays.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_DISCOVERY_SWITCH, FeaturesConfiguration.ATLAS_NARRATION_SWITCH,
    FeaturesConfiguration.COMPANION_SWITCH},
    havingValue = "true")
public class DiscoveryNarrator {

    /** The marker every wording prompt carries (tests script the fake model by it). */
    public static final String PROMPT_MARKER = "[atlas_discovery_wording]";
    static final String SLUG = "atlas_discovery_wording";
    private static final Pattern NUMBER = Pattern.compile("\\d+(?:[.,]\\d+)?");

    private final AtlasInference inference;
    private final DiscoveryProperties properties;

    private final Map<String, String> cache = new LinkedHashMap<>(16, 0.75f, true) {
        @Override
        protected boolean removeEldestEntry(Map.Entry<String, String> eldest) {
            return size() > properties.narration().cacheSize();
        }
    };

    /**
     * The reworded statement when one is already cached, or (when {@code mayCall}) after asking the model; empty means
     * "keep the template".
     */
    public Optional<String> reword(UUID owner, UUID patternId, String language, String factSheet, boolean mayCall) {
        String key = patternId + "|" + language + "|" + factSheet.hashCode();
        synchronized (cache) {
            String cached = cache.get(key);
            if (cached != null) {
                return cached.isEmpty() ? Optional.empty() : Optional.of(cached);
            }
        }
        if (!mayCall) {
            return Optional.empty();
        }
        String system = PROMPT_MARKER + " Egy személyes adatelemzés egyik megállapítását kell átfogalmaznod "
            + ("en".equals(language) ? "angolul" : "magyarul") + ", egyetlen, természetes hangú mondatban vagy két rövid mondatban. "
            + "Szabályok: kizárólag a megadott tényeket használd; számot csak a tényekből idézhetsz, újat nem találhatsz ki; "
            + "a két dolog együttjárását írd le, soha ne mondd, hogy az egyik okozza, kiváltja vagy eredményezi a másikat; "
            + "ne adj orvosi tanácsot; ne használj felsorolást, jelölést vagy emojit. Csak az átfogalmazott szöveggel válaszolj.";
        String answer = inference.tryText(owner, AtlasTaskClass.SUMMARIZATION, SLUG, "reword", system, factSheet);
        String accepted = accept(answer, factSheet) ? answer.strip() : "";
        synchronized (cache) {
            cache.put(key, accepted);
        }
        return accepted.isEmpty() ? Optional.empty() : Optional.of(accepted);
    }

    /** Is the model's text safe to show: associative, only known numbers, plain text? */
    boolean accept(String answer, String factSheet) {
        if (answer == null || answer.isBlank() || answer.length() > properties.narration().maxChars()) {
            return false;
        }
        String lower = answer.toLowerCase(Locale.ROOT);
        if (properties.causalTerms().stream().anyMatch(lower::contains)) {
            return false;
        }
        if (!AtlasTextGuard.violations(answer, properties.narration().maxChars()).isEmpty()) {
            return false;
        }
        Set<BigDecimal> known = numbers(factSheet);
        return known.containsAll(numbers(answer));
    }

    static Set<BigDecimal> numbers(String text) {
        Set<BigDecimal> out = new HashSet<>();
        Matcher m = NUMBER.matcher(text);
        while (m.find()) {
            out.add(new BigDecimal(m.group().replace(',', '.')).stripTrailingZeros());
        }
        return out;
    }
}
