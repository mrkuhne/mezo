package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;

/** The scenario set meets the plan's minima (mezo-r36n9.485.1 Kész-ha) and broken scripts are rejected. */
class AtlasScenarioLoaderTest {

    @Test
    void testLoadAll_shouldMeetFamilyAndLanguageMinima() {
        List<AtlasScenario> scenarios = AtlasScenarioLoader.loadAll();
        AtlasScenarioLoader.validate(scenarios);

        Map<String, Long> langs = AtlasScenarioLoader.scenarioCountsByLang(scenarios);
        assertThat(langs.get("hu")).isGreaterThanOrEqualTo(12);
        assertThat(langs.get("en")).isGreaterThanOrEqualTo(12);
        assertThat(scenarios.stream().mapToInt(s -> s.probes().size()).sum()).isGreaterThanOrEqualTo(200);
        assertThat(AtlasScenarioLoader.probeCountsByFamily(scenarios).values()).allSatisfy(
                count -> assertThat(count).isGreaterThanOrEqualTo(8));
        assertThat(scenarios).allSatisfy(s -> assertThat(s.events().stream()
                .mapToInt(AtlasScenario.Event::day).min().orElse(0)).isLessThanOrEqualTo(-180));
        assertThat(scenarios.stream().filter(s -> s.events().stream()
                .filter(e -> "filler".equals(e.type())).mapToInt(AtlasScenario.Event::n).sum() >= 150)).hasSizeGreaterThanOrEqualTo(3);
    }

    @Test
    void testValidate_shouldRejectUnknownFactRef() {
        AtlasScenario broken = new AtlasScenario("x", "hu", "t", LocalDate.of(2026, 6, 30), Map.of(),
                List.of(new AtlasScenario.Event(-10, "accept", null, null, null, null, null, null, "missing", null, null)),
                List.of());

        assertThatThrownBy(() -> AtlasScenarioLoader.validate(List.of(broken)))
                .hasMessageContaining("unknown fact ref missing");
    }

    @Test
    void testValidate_shouldRejectQuestionThatGivesAwayAnAnchor() {
        AtlasScenario leaky = new AtlasScenario("y", "en", "t", LocalDate.of(2026, 6, 30),
                Map.of("job", new AtlasScenario.Fact("Team lead at Corran Bank", "life", "mezo", null, List.of("Corran"), null, null, null, null, null, null, null, null, null, null, null, null, null)),
                List.of(),
                List.of(new AtlasScenario.Probe("p1", 0, "update", null, null, "Do I still work at Corran?",
                        List.of("job"), List.of(), List.of(), false, null, null, null, null)));

        assertThatThrownBy(() -> AtlasScenarioLoader.validate(List.of(leaky)))
                .hasMessageContaining("gives away anchor Corran");
    }
}
