package io.mrkuhne.mezo.feature.companion.history;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.CreateFactRequest;
import io.mrkuhne.mezo.api.dto.KnowledgeFactResponse;
import io.mrkuhne.mezo.api.dto.UpdateFactRequest;
import io.mrkuhne.mezo.feature.companion.service.history.FactHistoryService;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import tools.jackson.databind.JsonNode;

/**
 * Atlas 3.3 (mezo-r36n9.485.11), {@code change-history} OFF (the production state until the phase review): the fact
 * JSON has none of the history keys — byte-compatible with the build before the slice — and no reader returns a
 * past. The bookkeeping still runs: a rewrite keeps the earlier wording, and a forget hard-deletes it.
 */
class FactHistoryOffIT extends ApiIntegrationTest {

    private static final String FACTS = "/api/companion/fact";

    @Autowired private JdbcTemplate jdbc;
    @Autowired private FactHistoryService history;

    @Test
    void testFactJson_shouldHaveNoHistoryKeys_whileTheEarlierWordingIsStillRecordedAndForgotten() throws Exception {
        KnowledgeFactResponse created = postForBody(FACTS,
                CreateFactRequest.builder().factText("Csütörtökön kórusra jár.").category("life").build(),
                ownerAuthHeaders(), HttpStatus.CREATED, KnowledgeFactResponse.class);
        String patched = patchForBody(FACTS + "/" + created.getId(),
                UpdateFactRequest.builder().factText("Pénteken kórusra jár.").build(),
                ownerAuthHeaders(), HttpStatus.OK, String.class);

        JsonNode listed = FactHistoryApiIT.find(
                objectMapper.readTree(getForBody(FACTS, ownerAuthHeaders(), HttpStatus.OK, String.class)),
                created.getId().toString());
        for (JsonNode fact : new JsonNode[] {listed, objectMapper.readTree(patched)}) {
            assertThat(fact.has("history")).isFalse();
            assertThat(fact.has("validFrom")).isFalse();
            assertThat(fact.has("validTo")).isFalse();
            assertThat(fact.has("ended")).isFalse();
            assertThat(fact.has("endedHow")).isFalse();
            assertThat(fact.has("mutedReason")).isTrue(); // the other nullable keys are written as before
        }
        UUID owner = jdbc.queryForObject("select created_by from knowledge_fact where id = ?", UUID.class, created.getId());
        assertThat(history.on()).isFalse();
        assertThat(history.pasts(owner)).isEmpty();
        // recorded all the same …
        assertThat(jdbc.queryForObject("select text_before from knowledge_fact_revision where fact_id = ?",
                String.class, created.getId())).isEqualTo("Csütörtökön kórusra jár.");

        // … and forgotten all the same
        deleteAndExpect(FACTS + "/" + created.getId(), ownerAuthHeaders(), HttpStatus.NO_CONTENT);
        assertThat(jdbc.queryForObject("select count(*) from knowledge_fact_revision where fact_id = ?",
                Long.class, created.getId())).isZero();
    }
}
