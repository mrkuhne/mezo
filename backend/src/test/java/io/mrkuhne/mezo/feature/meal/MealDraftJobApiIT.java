package io.mrkuhne.mezo.feature.meal;

import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;

import io.mrkuhne.mezo.api.dto.MealDraftJob;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import java.time.Duration;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.util.LinkedMultiValueMap;

/** HTTP suite for the background meal-draft jobs (mezo-r36n9.303 Task 8) against {@code FakeCompanionLlm}. */
@ActiveProfiles("companion-fake")
class MealDraftJobApiIT extends ApiIntegrationTest {

    private static final String PATH = "/api/meal/ai-draft-jobs";
    private static final String TEXT = "latte [fake-meal:{\"slot\":\"snack\",\"title\":null,\"note\":null,"
            + "\"items\":[{\"name\":\"Latte\",\"amount\":1,\"unit\":\"db\",\"kcal\":120,\"proteinG\":6,"
            + "\"carbsG\":10,\"fatG\":6}]}]";

    private ResponseEntity<MealDraftJob> submit(UUID clientRef, String text) {
        return submit(clientRef, text, MealDraftJob.class);
    }

    private <T> ResponseEntity<T> submit(UUID clientRef, String text, Class<T> type) {
        var parts = new LinkedMultiValueMap<String, Object>();
        parts.add("date", "2026-12-08");
        parts.add("clientRef", clientRef.toString());
        if (text != null) {
            parts.add("text", text);
        }
        return postMultipartForResponse(PATH, parts, type);
    }

    private MealDraftJob awaitReady(UUID id) {
        return await().atMost(Duration.ofSeconds(20)).until(
                () -> getForBody(PATH + "/" + id, ownerAuthHeaders(), HttpStatus.OK, MealDraftJob.class),
                job -> job.getStatus() != MealDraftJob.StatusEnum.PENDING);
    }

    @Test
    void submit_returns202_andTheSameJobForTheSameClientRef() {
        UUID ref = UUID.randomUUID();

        ResponseEntity<MealDraftJob> first = submit(ref, TEXT);
        ResponseEntity<MealDraftJob> again = submit(ref, TEXT);

        assertThat(first.getStatusCode()).isEqualTo(HttpStatus.ACCEPTED);
        assertThat(again.getStatusCode()).isEqualTo(HttpStatus.ACCEPTED);
        assertThat(again.getBody().getId()).isEqualTo(first.getBody().getId());
        assertThat(first.getBody().getClientRef()).isEqualTo(ref);
        assertThat(first.getBody().getDate()).isEqualTo(java.time.LocalDate.parse("2026-12-08"));
    }

    @Test
    void ready_carriesTheDraft_listedUntilConsumed() {
        UUID id = submit(UUID.randomUUID(), TEXT).getBody().getId();

        MealDraftJob done = awaitReady(id);
        assertThat(done.getStatus()).isEqualTo(MealDraftJob.StatusEnum.READY);
        assertThat(done.getDraft().getSlot()).isEqualTo("snack");
        assertThat(done.getDraft().getItems()).hasSize(1);
        assertThat(getForList(PATH + "?status=ready", ownerAuthHeaders(), HttpStatus.OK, MealDraftJob.class))
                .extracting(MealDraftJob::getId).containsExactly(id);

        ResponseEntity<String> consumed = exchangeForResponse(HttpMethod.POST, PATH + "/" + id + "/consume", null,
                ownerAuthHeaders());

        assertThat(consumed.getStatusCode()).isEqualTo(HttpStatus.NO_CONTENT);
        assertThat(getForList(PATH + "?status=ready", ownerAuthHeaders(), HttpStatus.OK, MealDraftJob.class))
                .isEmpty();
    }

    @Test
    void submit_400_whenNeitherTextNorPhoto() {
        ResponseEntity<String> res = submit(UUID.randomUUID(), null, String.class);

        assertThat(res.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
    }

    @Test
    void anotherOwnersJob_is404() {
        UUID id = submit(UUID.randomUUID(), TEXT).getBody().getId();
        RegisteredUser other = registerUser("job-other");

        ResponseEntity<String> res = exchangeForResponse(HttpMethod.GET, PATH + "/" + id, null, other.headers());

        assertThat(res.getStatusCode()).isEqualTo(HttpStatus.NOT_FOUND);
    }
}
