package io.mrkuhne.mezo.feature.companion.llm;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;
import tools.jackson.databind.node.ObjectNode;

/** mezo-r36n9.453 Task 2: the explicit cache breakpoint on the stable leading system prefix. */
class PromptCacheMarkerTest {

    private static final JsonMapper JSON = JsonMapper.builder().build();

    @Test
    void testMark_shouldPutTheBreakpointOnTheLeadingSystemMessage_andSetImplicitMode() {
        ObjectNode body = parse("{\"messages\":[{\"role\":\"system\",\"content\":\"S\"},{\"role\":\"user\",\"content\":\"U\"}]}");

        PromptCacheMarker.mark(body, 1);

        assertThat(body.at("/prompt_cache_options/mode").asString()).isEqualTo("implicit");
        assertThat(body.at("/messages/0/content")).isEqualTo(parse(
            "{\"c\":[{\"type\":\"text\",\"text\":\"S\",\"prompt_cache_breakpoint\":{\"mode\":\"explicit\"}}]}").get("c"));
        assertThat(body.at("/messages/1")).isEqualTo(parse("{\"role\":\"user\",\"content\":\"U\"}"));
    }

    @Test
    void testMark_shouldKeepTheSystemTextByteIdentical() {
        String text = "Árvíztűrő tükörfúrógép\n{\"x\": 1}\t– vége";
        ObjectNode body = JSON.createObjectNode();
        body.putArray("messages").addObject().put("role", "system").put("content", text);

        PromptCacheMarker.mark(body, 1);

        assertThat(body.at("/messages/0/content/0/text").asString()).isEqualTo(text);
    }

    @Test
    void testMark_shouldMarkTwoLeadingSystemMessages_forTheHypothesisCritique() {
        ObjectNode body = parse("{\"messages\":[{\"role\":\"system\",\"content\":\"P\"},"
            + "{\"role\":\"system\",\"content\":\"CTX\"},{\"role\":\"user\",\"content\":\"Q\"}]}");

        PromptCacheMarker.mark(body, 2);

        assertThat(breakpointAt(body, 0)).isTrue();
        assertThat(breakpointAt(body, 1)).isTrue();
        assertThat(body.at("/messages/2/content").isString()).isTrue();
    }

    @Test
    void testMark_shouldStopAtTheFirstNonSystemMessage_soTheVolatileContextIsNeverMarked() {
        ObjectNode body = parse("{\"messages\":[{\"role\":\"system\",\"content\":\"S\"},"
            + "{\"role\":\"user\",\"content\":\"U\"},{\"role\":\"system\",\"content\":\"VOLATILE\"}]}");

        PromptCacheMarker.mark(body, 2);

        assertThat(breakpointAt(body, 0)).isTrue();
        assertThat(body.at("/messages/2/content").asString()).isEqualTo("VOLATILE");
    }

    @Test
    void testMark_shouldNeverWriteMoreThanThreeBreakpoints_becauseImplicitModeOwnsTheFourth() {
        ObjectNode body = JSON.createObjectNode();
        var messages = body.putArray("messages");
        for (int i = 0; i < 5; i++) {
            messages.addObject().put("role", "system").put("content", "S" + i);
        }

        PromptCacheMarker.mark(body, 5);

        assertThat(breakpointAt(body, 2)).isTrue();
        assertThat(body.at("/messages/3/content").isString()).isTrue();
    }

    @Test
    void testMark_shouldMarkTheLastTextPart_whenTheContentIsAlreadyAnArray() {
        ObjectNode body = parse("{\"messages\":[{\"role\":\"system\",\"content\":[{\"type\":\"text\",\"text\":\"A\"},"
            + "{\"type\":\"text\",\"text\":\"B\"},{\"type\":\"image_url\",\"image_url\":{\"url\":\"data:x\"}}]}]}");

        PromptCacheMarker.mark(body, 1);

        assertThat(body.at("/messages/0/content/1/prompt_cache_breakpoint/mode").asString()).isEqualTo("explicit");
        assertThat(body.at("/messages/0/content/0/prompt_cache_breakpoint").isMissingNode()).isTrue();
        assertThat(body.at("/messages/0/content/2/prompt_cache_breakpoint").isMissingNode()).isTrue();
    }

    @Test
    void testMark_shouldTreatDeveloperLikeSystem() {
        ObjectNode body = parse("{\"messages\":[{\"role\":\"developer\",\"content\":\"D\"},{\"role\":\"user\",\"content\":\"U\"}]}");

        PromptCacheMarker.mark(body, 1);

        assertThat(breakpointAt(body, 0)).isTrue();
    }

    private static boolean breakpointAt(JsonNode body, int index) {
        return "explicit".equals(body.at("/messages/" + index + "/content/0/prompt_cache_breakpoint/mode").asString(null));
    }

    private static ObjectNode parse(String json) {
        return (ObjectNode) JSON.readTree(json);
    }
}
