package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.llm.AnswerMode;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.Test;

/** mezo-r36n9.453 Task 3: simple chat requests take the cheap one-round path; anything doubtful does not. */
class FastPathClassifierTest {

    private final LlmCallContextHolder contextHolder = new LlmCallContextHolder();
    private final AtomicInteger calls = new AtomicInteger();

    @Test
    void testEffectiveMode_shouldKeepAnExplicitChoice_whateverTheClassifierSays() {
        assertThat(classifier(true, "SIMPLE").effectiveMode("ettem egy almát", AnswerMode.THINKING))
            .isEqualTo(AnswerMode.THINKING);
        assertThat(classifier(true, "DEEP").effectiveMode("miért vagyok fáradt?", AnswerMode.FAST))
            .isEqualTo(AnswerMode.FAST);
        assertThat(calls).hasValue(0);
    }

    @Test
    void testEffectiveMode_shouldGoFast_whenTheRequestIsSimple() {
        assertThat(classifier(true, "SIMPLE").effectiveMode("ettem két tojást", AnswerMode.ADAPTIVE))
            .isEqualTo(AnswerMode.FAST);
        assertThat(classifier(true, " simple\n").effectiveMode("rögzítsd a futásomat", AnswerMode.ADAPTIVE))
            .isEqualTo(AnswerMode.FAST);
    }

    @Test
    void testEffectiveMode_shouldStayAdaptive_onAnyDoubt() {
        for (String answer : new String[] {"DEEP", "talán", "", null}) {
            assertThat(classifier(true, answer).effectiveMode("miért fáradok el délután?", AnswerMode.ADAPTIVE))
                .as("answer %s", answer).isEqualTo(AnswerMode.ADAPTIVE);
        }
    }

    @Test
    void testEffectiveMode_shouldStayAdaptive_whenTheClassifierFails() {
        FastPathClassifier failing = new FastPathClassifier((system, user) -> {
            throw new IllegalStateException("provider down");
        }, new FastPathProperties(true), contextHolder);

        assertThat(failing.effectiveMode("ettem egy almát", AnswerMode.ADAPTIVE)).isEqualTo(AnswerMode.ADAPTIVE);
    }

    @Test
    void testEffectiveMode_shouldNeverAsk_whenTheFastPathIsOff() {
        assertThat(classifier(false, "SIMPLE").effectiveMode("ettem egy almát", AnswerMode.ADAPTIVE))
            .isEqualTo(AnswerMode.ADAPTIVE);
        assertThat(calls).hasValue(0);
    }

    @Test
    void testEffectiveMode_shouldTagTheCall_soItsCostIsVisibleInTheLog() {
        AtomicReference<String> feature = new AtomicReference<>();
        FastPathClassifier tagged = new FastPathClassifier((system, user) -> {
            feature.set(contextHolder.get().feature() + "/" + contextHolder.get().operation());
            return "SIMPLE";
        }, new FastPathProperties(true), contextHolder);

        tagged.effectiveMode("ettem egy almát", AnswerMode.ADAPTIVE);

        assertThat(feature).hasValue("chat_fast_path/classify");
    }

    @Test
    void testEffectiveMode_shouldStayAdaptive_forABlankMessage() {
        assertThat(classifier(true, "SIMPLE").effectiveMode("  ", AnswerMode.ADAPTIVE)).isEqualTo(AnswerMode.ADAPTIVE);
    }

    private FastPathClassifier classifier(boolean enabled, String answer) {
        return new FastPathClassifier((system, user) -> {
            calls.incrementAndGet();
            return answer;
        }, new FastPathProperties(enabled), contextHolder);
    }
}
