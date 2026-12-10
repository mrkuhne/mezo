package io.mrkuhne.mezo.feature.character;

import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;

import io.mrkuhne.mezo.api.dto.LearningPauseResponse;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.character.repository.CharacterReplyRepository;
import io.mrkuhne.mezo.feature.companion.repository.MemoryEmbeddingRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.CharacterReplyPopulator;
import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.ActiveProfiles;

/**
 * "Most ne tanulj" (mezo-rrjxe): the user's reply to a character claim is an explicit act and is still
 * processed, but the text written during a pause is never turned into a memory vector; the same reply
 * after resume is. The control reply proves the worker ran.
 * Gated classes covered here: CharacterReplyWorker.
 */
@ActiveProfiles("companion-fake")
@Import(CharacterReplyPopulator.class)
class LearningPauseCharacterReplyIT extends ApiIntegrationTest {

    @Autowired private CharacterReplyPopulator data;
    @Autowired private OwnerProperties owner;
    @Autowired private CharacterReplyRepository replies;
    @Autowired private MemoryEmbeddingRepository memory;

    private UUID reply(UUID claimId, String text) {
        var response = postForBody("/api/character/replies",
                Map.of("sourceType", "CLAIM", "sourceId", claimId, "clientRequestId", UUID.randomUUID(),
                        "text", text),
                ownerAuthHeaders(), HttpStatus.OK, Map.class);
        return UUID.fromString((String) response.get("id"));
    }

    private void awaitFinished(UUID id) {
        await().atMost(Duration.ofSeconds(10)).untilAsserted(() -> assertThat(
                List.of("SAVED", "PROCESSING")).doesNotContain(replies.findById(id).orElseThrow().getStatus()));
    }

    @Test
    void aReplyDuringAPause_isProcessed_butNeverEmbedded() {
        var claim = data.claim(databasePopulator.populateUser(owner.ownerEmail()));
        putForBody("/api/auth/learning-pause", Map.of("duration", "UNTIL_RESUMED"), ownerAuthHeaders(),
                HttpStatus.OK, LearningPauseResponse.class);
        UUID paused = reply(claim.getId(), "Csak hétvégén edzek.");
        awaitFinished(paused);

        deleteAndExpect("/api/auth/learning-pause", ownerAuthHeaders(), HttpStatus.OK);
        UUID control = reply(claim.getId(), "Hétköznap is szoktam sétálni.");
        awaitFinished(control);

        assertThat(memory.findByKindAndRefId("character_reply", control)).isPresent();
        assertThat(memory.findByKindAndRefId("character_reply", paused)).isEmpty();
    }
}
