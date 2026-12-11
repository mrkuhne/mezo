package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import java.io.InputStream;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.yaml.snakeyaml.Yaml;

/**
 * mezo-r36n9.403: a statistical pattern speaks in plain sentences. Guards the composer AND the
 * real shipped catalog — the owner saw "A ↔ B" titles return after earlier clean-ups, so no
 * catalog entry may ever render an arrow, an unfilled slot or the old statistics prose again.
 */
class PatternWordingTest {

    private static final CompanionProperties.PatternPair SLEEP_RPE = new CompanionProperties.PatternPair(
            "sleep-quality~next-day-training-rpe", "physiology", "Fiziológia",
            "Könnyebb az edzés, ha jól aludtál?",
            "A rosszabb alvás másnap nehezebbnek érződő edzést hozhat.",
            "Könnyebb az edzés, ha jól aludtál?", "negative",
            "a jobb alvás után {erősség} nehezebbnek érződött az edzés",
            "a jobb alvás után {erősség} könnyebbnek érződött az edzés",
            null, null, 0);

    @Test
    void title_shouldBeTheDirectionSentenceWithStrength_whenNegativeMedium() {
        assertThat(PatternWording.title(SLEEP_RPE, -0.45))
                .isEqualTo("A jobb alvás után érezhetően könnyebbnek érződött az edzés.");
    }

    @Test
    void title_shouldUsePositiveSentenceAndStrengthBands() {
        assertThat(PatternWording.title(SLEEP_RPE, 0.7))
                .isEqualTo("A jobb alvás után jóval nehezebbnek érződött az edzés.");
        assertThat(PatternWording.title(SLEEP_RPE, 0.1))
                .isEqualTo("A jobb alvás után kicsit nehezebbnek érződött az edzés.");
    }

    @Test
    void mechanism_shouldGiveTheWhyLine_whenDirectionIsTheExpectedOne() {
        assertThat(PatternWording.mechanism(SLEEP_RPE, -0.45, 12, 60))
                .isEqualTo("A rosszabb alvás másnap nehezebbnek érződő edzést hozhat. 12 nap adatából, az elmúlt 60 napból.");
    }

    @Test
    void mechanism_shouldSayItRunsTheOtherWay_whenDirectionIsUnexpected() {
        assertThat(PatternWording.mechanism(SLEEP_RPE, 0.45, 12, 60))
                .startsWith("Ez fordítva jött ki")
                .doesNotContain("együttjárás");
    }

    @Test
    void shippedCatalog_shouldRenderOnlyPlainSentences_forEveryPairAndDirection() {
        List<CompanionProperties.PatternPair> pairs = shippedPairs();
        assertThat(pairs).hasSizeGreaterThan(40);
        for (CompanionProperties.PatternPair pair : pairs) {
            assertThat(pair.whenPositiveHu()).as(pair.key()).containsOnlyOnce(PatternWording.STRENGTH_SLOT);
            assertThat(pair.whenNegativeHu()).as(pair.key()).containsOnlyOnce(PatternWording.STRENGTH_SLOT);
            for (String visible : List.of(pair.title(), pair.question(),
                    PatternWording.title(pair, 0.5), PatternWording.title(pair, -0.2),
                    PatternWording.mechanism(pair, 0.5, 20, 60), PatternWording.mechanism(pair, -0.5, 20, 60))) {
                assertThat(visible).as(pair.key())
                        .doesNotContain("↔").doesNotContain("<>").doesNotContain("{").doesNotContain("}")
                        .doesNotContain("együttjárás").doesNotContain("a(z)");
                assertThat(Character.isUpperCase(visible.charAt(0))).as(pair.key() + ": " + visible).isTrue();
            }
        }
    }

    @SuppressWarnings("unchecked")
    private static List<CompanionProperties.PatternPair> shippedPairs() {
        List<CompanionProperties.PatternPair> out = new ArrayList<>();
        try (InputStream in = PatternWordingTest.class.getResourceAsStream("/application.yml")) {
            for (Object doc : new Yaml().loadAll(in)) {
                if (!(doc instanceof Map<?, ?> root) || !(root.get("mezo") instanceof Map<?, ?> mezo)) {
                    continue;
                }
                Map<String, Object> companion = (Map<String, Object>) mezo.get("companion");
                Map<String, Object> patterns = (Map<String, Object>) companion.get("patterns");
                for (Map<String, Object> p : (List<Map<String, Object>>) patterns.get("pairs")) {
                    out.add(new CompanionProperties.PatternPair(
                            (String) p.get("key"), (String) p.get("category"), (String) p.get("label"),
                            (String) p.get("title"), (String) p.get("mechanism"), (String) p.get("question"),
                            (String) p.get("expected-direction"), (String) p.get("when-positive-hu"),
                            (String) p.get("when-negative-hu"), null, null, (Integer) p.get("lag-days")));
                }
            }
        } catch (java.io.IOException e) {
            throw new IllegalStateException(e);
        }
        return out;
    }
}
