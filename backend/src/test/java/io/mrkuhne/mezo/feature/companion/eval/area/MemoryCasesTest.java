package io.mrkuhne.mezo.feature.companion.eval.area;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.anyMap;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.doAnswer;

import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.eval.EvalCase;
import io.mrkuhne.mezo.feature.companion.eval.EvalClock;
import io.mrkuhne.mezo.feature.companion.eval.ModelComparePersonas;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

/**
 * Every memory function is reached by its own case (mezo-r36n9.534): a seed that lets a generator return early would
 * otherwise bill nothing and measure nothing. Against the fake model: no key, no money.
 *
 * <p>The fake never writes to the call recorder, so the call's key is read from the ambient
 * {@link LlmCallContextHolder} at the model port instead: every {@code CompanionLlm} default chains down to the
 * five-argument {@code complete}, which is the one method watched here. Served memory mode NEW and the sensitivity
 * gate (without it the labeller sweep does nothing) as in production.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {"mezo.companion.memory-platform.serving-mode=NEW",
    "mezo.companion.atlas.sensitivity-gate=true"})
@Import({MemoryCases.class, ModelComparePersonas.class})
class MemoryCasesTest extends AbstractIntegrationTest {

    /** The base commit logs the portrait call untagged; the tagging fix lands on its own branch (bdf52e1592). */
    private static final String PORTRAIT_UNTAGGED = "unknown";

    @Autowired private MemoryCases memory;
    @Autowired private ModelComparePersonas personas;
    @Autowired private LlmCallContextHolder holder;
    @MockitoSpyBean private CompanionLlm llm;

    @Test
    void memoryCases_shouldReachTheirModelCall_whenTheFakeLlmAnswers() {
        List<String> keys = new ArrayList<>();
        doAnswer(invocation -> {
            LlmCallContext context = holder.get();
            keys.add(context.operation() == null ? context.feature()
                : context.feature() + "/" + context.operation());
            return invocation.callRealMethod();
        }).when(llm).complete(anyString(), anyList(), anyString(), anyList(), anyMap());

        List<EvalCase> cases = EvalCase.load("memory");
        List<String> allKeys = new ArrayList<>(memory.features());
        allKeys.addAll(memory.stages());
        for (String key : allKeys.stream().sorted().toList()) {
            EvalCase c = cases.stream().filter(each -> each.feature().equals(key)).findFirst().orElseThrow();
            EvalClock.at(c.asOf());
            try {
                UUID user = personas.seed(c.persona(), c.asOf());
                LlmActorContext.runAsCaptured(user, () -> memory.prepare(c, user));
                keys.clear();

                Object out = LlmActorContext.runAsCaptured(user, () -> memory.run(c, user));

                if (MemoryCases.PORTRAIT.equals(key)) {
                    assertThat(keys).as(key).containsAnyOf(key, PORTRAIT_UNTAGGED);
                } else {
                    assertThat(keys).as(key).contains(key);
                }
                assertThat(out).as(key).isNotNull();
            } finally {
                EvalClock.reset();
            }
        }
    }

    @Test
    void caseFile_shouldLoadAndNameOnlyKnownKeys() {
        List<EvalCase> cases = EvalCase.load("memory");

        assertThat(cases).isNotEmpty();
        assertThat(cases).allSatisfy(c -> {
            assertThat(memory.features()).contains(c.feature());
            assertThat(c.id()).startsWith("memory-");
            ModelComparePersonas.persona(c.persona());
        });
        for (String key : memory.features()) {
            assertThat(cases.stream().filter(c -> c.feature().equals(key)).map(EvalCase::half)
                .collect(Collectors.toSet())).as(key).containsExactlyInAnyOrder(EvalCase.TUNING, EvalCase.HELD);
        }
    }
}
