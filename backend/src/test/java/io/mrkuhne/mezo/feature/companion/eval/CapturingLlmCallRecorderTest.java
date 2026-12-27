package io.mrkuhne.mezo.feature.companion.eval;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.entity.CallKind;
import io.mrkuhne.mezo.feature.llmlog.entity.CallStatus;
import io.mrkuhne.mezo.feature.llmlog.service.LlmCallRecord;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.Test;

class CapturingLlmCallRecorderTest {

    private final List<LlmCallRecord> passedOn = new ArrayList<>();
    private final AtomicReference<UUID> actor = new AtomicReference<>();
    private final CapturingLlmCallRecorder recorder = new CapturingLlmCallRecorder(passedOn::add, actor::get);

    private static LlmCallRecord call(String feature, String operation, String system, String user, String response) {
        return LlmCallRecord.builder().callKind(CallKind.CHAT).requestedModel("claude-haiku-5-5")
            .servedModel("claude-haiku-5-5").status(CallStatus.SUCCESS).latencyMs(12).systemPrompt(system)
            .conversationHistory("").userMessage(user).responseText(response)
            .context(new LlmCallContext(feature, operation, null, null)).build();
    }

    @Test
    void record_shouldKeepAllCallsUncut_whenTheTextIsLongerThanTheLogLimit() {
        UUID user = UUID.randomUUID();
        actor.set(user);
        String system = "s".repeat(40_000);
        String message = "u".repeat(60_000);

        recorder.record(call("companion_chat", "stream", system, message, "első"));
        recorder.record(call("companion_chat", "title", "rövid", "kérdés", "második"));

        List<ModelCall> calls = recorder.callsOf(user);
        assertThat(calls).hasSize(2);
        assertThat(calls.get(0).system()).hasSize(40_000);
        assertThat(calls.get(0).user()).hasSize(60_000);
        assertThat(calls).extracting(ModelCall::operation).containsExactly("stream", "title");
        assertThat(calls.get(1)).isEqualTo(new ModelCall("companion_chat", "title", "claude-haiku-5-5", "rövid", "",
            "kérdés", "második", "SUCCESS", "CHAT", 12));
        assertThat(passedOn).as("the real recorder still gets every call").hasSize(2);
    }

    @Test
    void record_shouldKeepTheText_whenTheFeatureScrubsItsPayload() {
        UUID user = UUID.randomUUID();
        actor.set(user);

        recorder.record(call("penz_sms", "parse", "Olvasd ki a tranzakciót.", "OTP: 12 480 Ft kártyás vásárlás",
            "{\"amount\":12480}"));

        ModelCall call = recorder.callsOf(user).getFirst();
        assertThat(call.user()).isEqualTo("OTP: 12 480 Ft kártyás vásárlás");
        assertThat(call.response()).isEqualTo("{\"amount\":12480}");
    }

    @Test
    void record_shouldSeparateUsers_whenCallsInterleave() {
        UUID first = UUID.randomUUID();
        UUID second = UUID.randomUUID();

        actor.set(first);
        recorder.record(call("proactive_feed", "morning", "a", "b", "egy"));
        actor.set(second);
        recorder.record(call("proactive_feed", "morning", "a", "b", "kettő"));
        actor.set(first);
        recorder.record(call("proactive_feed", "morning", "a", "b", "három"));
        actor.set(null);
        recorder.record(call("proactive_feed", "morning", "a", "b", "gazdátlan"));

        assertThat(recorder.callsOf(first)).extracting(ModelCall::response).containsExactly("egy", "három");
        assertThat(recorder.callsOf(second)).extracting(ModelCall::response).containsExactly("kettő");
        assertThat(recorder.callsOf(CapturingLlmCallRecorder.NOBODY)).extracting(ModelCall::response)
            .containsExactly("gazdátlan");
        recorder.forget(first);
        assertThat(recorder.callsOf(first)).isEmpty();
        assertThat(recorder.callsOf(second)).hasSize(1);
    }

    @Test
    void awaitQuiet_shouldWait_whileWorkIsStillRunning() {
        UUID user = UUID.randomUUID();
        actor.set(user);
        recorder.record(call("companion_chat", "stream", "a", "b", "c"));
        long busyUntil = System.nanoTime() + Duration.ofMillis(600).toNanos();

        long t0 = System.nanoTime();
        List<ModelCall> calls = recorder.awaitQuiet(user, Duration.ofMillis(100), Duration.ofSeconds(30),
            () -> System.nanoTime() < busyUntil);

        assertThat(calls).hasSize(1);
        assertThat(Duration.ofNanos(System.nanoTime() - t0)).isBetween(Duration.ofMillis(550), Duration.ofSeconds(29));
    }
}
