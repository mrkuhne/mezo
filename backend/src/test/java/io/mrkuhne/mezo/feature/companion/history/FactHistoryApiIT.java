package io.mrkuhne.mezo.feature.companion.history;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.CreateFactRequest;
import io.mrkuhne.mezo.api.dto.KnowledgeFactResponse;
import io.mrkuhne.mezo.api.dto.UpdateFactRequest;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.TestPropertySource;
import tools.jackson.databind.JsonNode;

/**
 * Atlas 3.3 (mezo-r36n9.485.11), the wire with {@code change-history} ON: the fact JSON carries the validity window,
 * {@code ended} and the earlier versions; a null end and a null {@code endedHow} are simply not written.
 */
@TestPropertySource(properties = "mezo.companion.atlas.change-history=true")
class FactHistoryApiIT extends ApiIntegrationTest {

    private static final String FACTS = "/api/companion/fact";

    @Test
    void testListFacts_shouldCarryTheHistoryFields_whenTheSwitchIsOn() throws Exception {
        KnowledgeFactResponse created = postForBody(FACTS,
                CreateFactRequest.builder().factText("Kedden szolfézsra jár.").category("life").build(),
                ownerAuthHeaders(), HttpStatus.CREATED, KnowledgeFactResponse.class);
        patchForBody(FACTS + "/" + created.getId(), UpdateFactRequest.builder().factText("Szerdán szolfézsra jár.").build(),
                ownerAuthHeaders(), HttpStatus.OK, KnowledgeFactResponse.class);

        JsonNode fact = find(objectMapper.readTree(getForBody(FACTS, ownerAuthHeaders(), HttpStatus.OK, String.class)),
                created.getId().toString());

        assertThat(fact.get("factText").asString()).isEqualTo("Szerdán szolfézsra jár.");
        assertThat(fact.get("ended").asBoolean()).isFalse();
        assertThat(fact.has("validFrom")).isTrue();
        assertThat(fact.has("validTo")).isFalse();
        assertThat(fact.has("endedHow")).isFalse();
        assertThat(fact.get("history")).hasSize(1);
        JsonNode earlier = fact.get("history").get(0);
        assertThat(earlier.get("text").asString()).isEqualTo("Kedden szolfézsra jár.");
        assertThat(earlier.get("how").asString()).isEqualTo("edited");
        assertThat(earlier.has("until")).isTrue();
    }

    static JsonNode find(JsonNode list, String id) {
        for (JsonNode node : list) {
            if (id.equals(node.get("id").asString())) {
                return node;
            }
        }
        throw new AssertionError("fact " + id + " not in the list");
    }
}
