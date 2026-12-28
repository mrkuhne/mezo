package io.mrkuhne.mezo.techcore.json;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import tools.jackson.core.JacksonException;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;
import tools.jackson.databind.json.JsonMapper;

/** mezo-r36n9.573: the failure shapes seen in model answers, with invented texts. */
class ModelJsonTest {

    private final ObjectMapper mapper = JsonMapper.builder().build();

    record Verdict(Double score, String reasoning, Boolean grounded) {}

    @Test
    void testReadTree_shouldDropTheExtraCloser_whenAStrayBracketPrecedesTheNextKey() {
        JsonNode node = ModelJson.readTree(mapper, "{\"body\":[\"alma\",\"körte\"]],\"x\":1}");

        assertThat(node.get("body").size()).isEqualTo(2);
        assertThat(node.get("x").asInt()).isEqualTo(1);
    }

    @ParameterizedTest
    @ValueSource(strings = {
        "{\"score\":0.5,\"reasoning\":\"kevés az adat\"],\"grounded\":true}",
        "{\"score\":0.5,\"reasoning\":\"kevés az adat\"},\"grounded\":true}",
        "Itt a válasz: {\"score\":0.5,\"reasoning\":\"kevés az adat\",\"grounded\":true} Kész.",
        "```json\n{\"score\":0.5,\"reasoning\":\"kevés az adat\",\"grounded\":true}\n```",
        "{\"score\":0.5,\"reasoning\":\"kevés az adat\",\" grounded \":true}",
    })
    void testReadValue_shouldRecoverTheVerdict_whenTheShapeIsKnown(String raw) {
        Verdict verdict = ModelJson.readValue(mapper, raw, Verdict.class);

        assertThat(verdict).isEqualTo(new Verdict(0.5, "kevés az adat", true));
    }

    @Test
    void testReadValue_shouldEscapeTheInnerQuote_whenAHungarianQuotationIsClosedPlainly() {
        Verdict verdict = ModelJson.readValue(mapper,
                "{\"reasoning\":\"A „reggeli\" bejegyzés rövid, a „késő\", nem hosszú\",\"grounded\":true}",
                Verdict.class);

        assertThat(verdict.reasoning()).isEqualTo("A „reggeli\" bejegyzés rövid, a „késő\", nem hosszú");
        assertThat(verdict.grounded()).isTrue();
    }

    @Test
    void testReadValue_shouldReadAnArray_whenAStrayBraceSitsBetweenItems() {
        List<Map<String, Object>> items = ModelJson.readValue(mapper,
                "[{\"a\":\"x\"}},{\"a\":\"y\"}]", new TypeReference<List<Map<String, Object>>>() {});

        assertThat(items).extracting(m -> m.get("a")).containsExactly("x", "y");
    }

    @Test
    void testReadValue_shouldLeaveAValidAnswerUntouched() {
        String raw = "{\"reasoning\":\"zárójel ] } és „idézet” a szövegben, \\\"ez\\\" is\",\"grounded\":false}";

        assertThat(ModelJson.readValue(mapper, raw, Verdict.class).reasoning())
                .isEqualTo("zárójel ] } és „idézet” a szövegben, \"ez\" is");
    }

    @ParameterizedTest
    @ValueSource(strings = {
        "{\"score\":0.5,\"reasoning\":\"félbe",
        "{\"score\":0.5,\"body\":[\"a\",\"b\"",
        "{\"a\":{\"score\":0.5},\"reasoning\":\"x\"",
        "[{\"score\":0.5},{\"score\":",
        "{\"score\":0.5,\"body\":[\"a\"}",
        "nincs itt semmi",
    })
    void testReadTree_shouldStillFail_whenTheAnswerIsTruncatedOrNotJson(String raw) {
        assertThatThrownBy(() -> ModelJson.readTree(mapper, raw)).isInstanceOf(JacksonException.class);
    }
}
