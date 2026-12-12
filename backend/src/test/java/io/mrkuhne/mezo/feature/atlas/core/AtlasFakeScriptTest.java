package io.mrkuhne.mezo.feature.atlas.core;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import java.nio.charset.StandardCharsets;
import java.util.List;
import org.junit.jupiter.api.Test;

/** The scripting channels Atlas tests drive the fake model through (no real model is ever called in a test). */
class AtlasFakeScriptTest {

    private final FakeCompanionLlm fake = new FakeCompanionLlm();

    @Test
    void scriptAtlas_shouldAnswerInOrderAndRepeatTheLast_whenThePromptCarriesTheMarker() {
        fake.scriptAtlas("ATLAS-TESZT-PROMPT", "első", "második");

        assertThat(fake.complete("x ATLAS-TESZT-PROMPT y", "bármi")).isEqualTo("első");
        assertThat(fake.complete("x ATLAS-TESZT-PROMPT y", "bármi")).isEqualTo("második");
        assertThat(fake.completeSmart("x ATLAS-TESZT-PROMPT y", "bármi")).isEqualTo("második");
        assertThat(fake.atlasScriptCalls("ATLAS-TESZT-PROMPT")).isEqualTo(3);
        assertThat(fake.atlasScriptCalls("nincs ilyen")).isZero();
    }

    @Test
    void clearAtlasScripts_shouldEndTheScript_whenATestIsOver() {
        fake.scriptAtlas("ATLAS-TESZT-PROMPT", "{\"ok\":true}");
        fake.clearAtlasScripts();

        assertThat(fake.complete("ATLAS-TESZT-PROMPT", "[fake-atlas:{\"from\":\"sentinel\"}]"))
            .isEqualTo("{\"from\":\"sentinel\"}");
        assertThat(fake.atlasScriptCalls("ATLAS-TESZT-PROMPT")).isZero();
    }

    @Test
    void sequence_shouldStartOver_whenItsLastEntryWasGiven() {
        String user = "[fake-atlas-seq:rossz||{\"jó\":[1,2]}]";

        assertThat(fake.complete("p", user)).isEqualTo("rossz");
        assertThat(fake.complete("p", user)).isEqualTo("{\"jó\":[1,2]}");
        assertThat(fake.complete("p", user)).isEqualTo("rossz");
    }

    @Test
    void imageCall_shouldTreatTheImageBytesAsTheScriptedDocument_whenTheyHoldTheSentinel() {
        var image = new CompanionLlm.InlineImage(
            "[fake-atlas:{\"cells\":[{\"label\":\"Testsúly\",\"value\":\"82,4\"}]}]".getBytes(StandardCharsets.UTF_8),
            "image/png");

        assertThat(fake.complete("p", "olvasd be", List.of(image)))
            .isEqualTo("{\"cells\":[{\"label\":\"Testsúly\",\"value\":\"82,4\"}]}");
    }

    @Test
    void imageCall_shouldPreferTheProgrammaticScript_whenBothArePresent() {
        fake.scriptAtlas("ATLAS-KEP-PROMPT", "{\"from\":\"script\"}");
        var image = new CompanionLlm.InlineImage("[fake-atlas:{\"from\":\"image\"}]".getBytes(StandardCharsets.UTF_8),
            "image/png");

        assertThat(fake.complete("ATLAS-KEP-PROMPT", "olvasd be", List.of(image))).isEqualTo("{\"from\":\"script\"}");
    }
}
