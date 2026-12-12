package io.mrkuhne.mezo.feature.atlas.core.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.atlas.core.config.AtlasTaskClass;
import io.mrkuhne.mezo.feature.atlas.core.inference.AtlasInferenceRequest;
import io.mrkuhne.mezo.feature.atlas.core.inference.AtlasInferenceResult;
import io.mrkuhne.mezo.feature.atlas.core.inference.AtlasInferenceResult.Status;
import io.mrkuhne.mezo.feature.atlas.core.inference.AtlasInferenceStats;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CopyOnWriteArrayList;
import org.junit.jupiter.api.Test;
import org.springframework.ai.tool.ToolCallback;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/** The structured model call over the fake model: tier, call context, strict parse, validation, repair lap, counters. */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.atlas.inference.max-response-chars=400")
class AtlasInferenceIT extends AbstractIntegrationTest {

    record Answer(String title, Integer score) {
    }

    /** The fake writes no llm_log_history row (only the real adapters do), so the test records the call context the writer would read. */
    static class CapturingLlm extends FakeCompanionLlm {
        final List<LlmCallContext> contexts = new CopyOnWriteArrayList<>();
        final java.util.concurrent.atomic.AtomicInteger imageCalls = new java.util.concurrent.atomic.AtomicInteger();
        private final LlmCallContextHolder holder;

        CapturingLlm(LlmCallContextHolder holder) {
            this.holder = holder;
        }

        @Override
        public String complete(String systemPrompt, List<Turn> history, String userMessage,
                               List<ToolCallback> tools, Map<String, Object> toolContext) {
            contexts.add(holder.get());
            return super.complete(systemPrompt, history, userMessage, tools, toolContext);
        }

        @Override
        public String complete(String systemPrompt, String userMessage, List<InlineImage> images) {
            imageCalls.incrementAndGet();
            contexts.add(holder.get()); // a scripted image answer returns before the text entry point is reached
            return super.complete(systemPrompt, userMessage, images);
        }
    }

    @TestConfiguration
    static class Beans {
        @Bean
        @Primary
        CapturingLlm capturingLlm(LlmCallContextHolder holder) {
            return new CapturingLlm(holder);
        }
    }

    @Autowired private AtlasInference inference;
    @Autowired private AtlasInferenceStats stats;
    @Autowired private CapturingLlm model;
    @Autowired private UserPopulator users;

    private static List<String> scoreRange(Answer a) {
        List<String> violations = new ArrayList<>();
        if (a.score() == null || a.score() < 0 || a.score() > 10) {
            violations.add("score must be between 0 and 10");
        }
        return violations;
    }

    private static AtlasInferenceRequest<Answer> request(AtlasTaskClass taskClass, String user) {
        return new AtlasInferenceRequest<>(taskClass, "atlas_test_probe", "probe", "probe_kind", UUID.randomUUID(),
            "Teszt rendszerüzenet " + UUID.randomUUID(), user, List.of(), Answer.class, AtlasInferenceIT::scoreRange);
    }

    @Test
    void testInfer_shouldBeValidOnTheFirstLap_andRunInsideTheLlmCallContext() {
        UUID owner = users.createUser().getId();
        AtlasInferenceRequest<Answer> request = request(AtlasTaskClass.STRUCTURED_PARSING,
            "Kérdés [fake-atlas:{\"title\":\"jó\",\"score\":5}]");
        AtlasInferenceStats.Counters before = stats.of(AtlasTaskClass.STRUCTURED_PARSING);
        int calls = model.contexts.size();

        AtlasInferenceResult<Answer> result = inference.infer(owner, request);

        assertThat(result.status()).isEqualTo(Status.VALID);
        assertThat(result.attempts()).isEqualTo(1);
        assertThat(result.valid()).hasValueSatisfying(a -> assertThat(a.score()).isEqualTo(5));
        assertThat(model.contexts).hasSize(calls + 1);
        assertThat(model.contexts.getLast()).isEqualTo(
            new LlmCallContext("atlas_test_probe", "probe", "probe_kind", request.entityId()));
        assertThat(stats.of(AtlasTaskClass.STRUCTURED_PARSING).valid()).isEqualTo(before.valid() + 1);
    }

    @Test
    void testInfer_shouldReadTheJsonWindow_whenTheModelWrapsItInProse() {
        AtlasInferenceResult<Answer> result = inference.infer(users.createUser().getId(), request(AtlasTaskClass.CLASSIFICATION,
            "[fake-atlas:Íme: ```json {\"title\":\"x\",\"score\":3} ``` kész.]"));

        assertThat(result.status()).isEqualTo(Status.VALID);
    }

    @Test
    void testInfer_shouldRepairInOneLap_whenTheFirstAnswerFailsValidation() {
        AtlasInferenceStats.Counters before = stats.of(AtlasTaskClass.COMPLEX_REASONING);
        long lapsBefore = stats.repairLaps();

        AtlasInferenceResult<Answer> result = inference.infer(users.createUser().getId(), request(AtlasTaskClass.COMPLEX_REASONING,
            "[fake-atlas-seq:{\"title\":\"x\",\"score\":99}||{\"title\":\"x\",\"score\":4}]"));

        assertThat(result.status()).isEqualTo(Status.REPAIRED);
        assertThat(result.attempts()).isEqualTo(2);
        assertThat(result.valid()).hasValueSatisfying(a -> assertThat(a.score()).isEqualTo(4));
        assertThat(stats.of(AtlasTaskClass.COMPLEX_REASONING).repaired()).isEqualTo(before.repaired() + 1);
        assertThat(stats.repairLaps()).isEqualTo(lapsBefore + 1);
    }

    @Test
    void testInfer_shouldRepairInOneLap_whenTheFirstAnswerIsNotJson() {
        AtlasInferenceResult<Answer> result = inference.infer(users.createUser().getId(), request(AtlasTaskClass.EXTRACTION,
            "[fake-atlas-seq:ezt nem tudom||{\"title\":\"x\",\"score\":1}]"));

        assertThat(result.status()).isEqualTo(Status.REPAIRED);
    }

    @Test
    void testInfer_shouldBeInvalidWithoutThrowing_whenTheRepairLapAlsoFails() {
        AtlasInferenceStats.Counters before = stats.of(AtlasTaskClass.SUMMARIZATION);

        AtlasInferenceResult<Answer> result = inference.infer(users.createUser().getId(), request(AtlasTaskClass.SUMMARIZATION,
            "[fake-atlas:{\"title\":\"x\",\"score\":99}]"));

        assertThat(result.status()).isEqualTo(Status.INVALID);
        assertThat(result.attempts()).isEqualTo(2);
        assertThat(result.valid()).isEmpty();
        assertThat(result.violations()).containsExactly("score must be between 0 and 10");
        assertThat(stats.of(AtlasTaskClass.SUMMARIZATION).invalid()).isEqualTo(before.invalid() + 1);
    }

    @Test
    void testInfer_shouldBeInvalid_whenTheAnswerHasAnUnknownProperty() {
        AtlasInferenceResult<Answer> result = inference.infer(users.createUser().getId(), request(AtlasTaskClass.MULTIMODAL,
            "[fake-atlas:{\"title\":\"x\",\"score\":1,\"extra\":true}]"));

        assertThat(result.status()).isEqualTo(Status.INVALID);
        assertThat(result.violations()).singleElement().satisfies(v -> assertThat(v).startsWith("json_invalid"));
    }

    @Test
    void testInfer_shouldRejectAnOverlongAnswerUnparsed() {
        AtlasInferenceResult<Answer> result = inference.infer(users.createUser().getId(), request(AtlasTaskClass.LONG_CONTEXT,
            "[fake-atlas:{\"title\":\"" + "x".repeat(500) + "\",\"score\":1}]"));

        assertThat(result.status()).isEqualTo(Status.INVALID);
        assertThat(result.violations()).containsExactly("answer_too_long");
    }

    @Test
    void testInfer_shouldBeUnavailable_whenTheProviderFails() {
        AtlasInferenceStats.Counters before = stats.of(AtlasTaskClass.INTENT_ROUTING);

        AtlasInferenceResult<Answer> result = inference.infer(users.createUser().getId(), request(AtlasTaskClass.INTENT_ROUTING,
            "[fake-fail]"));

        assertThat(result.status()).isEqualTo(Status.UNAVAILABLE);
        assertThat(result.valid()).isEmpty();
        assertThat(stats.of(AtlasTaskClass.INTENT_ROUTING).unavailable()).isEqualTo(before.unavailable() + 1);
    }

    @Test
    void testInfer_shouldRunValidatorFreeRequests() {
        AtlasInferenceRequest<Answer> request = new AtlasInferenceRequest<>(AtlasTaskClass.AGENT_PLANNING, "atlas_test_probe", "probe",
            null, null, "Rendszer " + UUID.randomUUID(), "[fake-atlas:{\"title\":\"x\",\"score\":500}]", List.of(), Answer.class, null);

        assertThat(inference.infer(users.createUser().getId(), request).status()).isEqualTo(Status.VALID);
    }

    @Test
    void testInfer_shouldSendImagesThroughTheImageEntryPoint_whenImagesAreGiven() {
        AtlasInferenceRequest<Answer> request = new AtlasInferenceRequest<>(AtlasTaskClass.MULTIMODAL, "atlas_test_probe", "image",
            null, null, "Rendszer " + UUID.randomUUID(), "Mi ez a kép? [fake-atlas:{\"title\":\"x\",\"score\":2}]",
            List.of(new CompanionLlm.InlineImage(new byte[] {1, 2, 3}, "image/png")), Answer.class, AtlasInferenceIT::scoreRange);
        int imageCalls = model.imageCalls.get();

        AtlasInferenceResult<Answer> result = inference.infer(users.createUser().getId(), request);

        assertThat(result.status()).isEqualTo(Status.VALID);
        assertThat(model.imageCalls.get()).isEqualTo(imageCalls + 1);
        assertThat(model.contexts.getLast().operation()).isEqualTo("image");
    }

    @Test
    void testText_shouldReturnTheTrimmedAnswer_andEmptyWhenTheCallFails() {
        UUID owner = users.createUser().getId();

        String ok = inference.text(owner, AtlasTaskClass.SUMMARIZATION, "atlas_test_probe", "prose",
            "Rendszer " + UUID.randomUUID(), "[fake-atlas:  Egy mondat.  ]");
        String failed = inference.text(owner, AtlasTaskClass.SUMMARIZATION, "atlas_test_probe", "prose",
            "Rendszer " + UUID.randomUUID(), "[fake-fail]");

        assertThat(ok).isEqualTo("Egy mondat.");
        assertThat(failed).isEmpty();
    }

    @Test
    void testStats_shouldListEveryTaskClass() {
        assertThat(stats.snapshot()).containsKeys(AtlasTaskClass.values());
    }
}
