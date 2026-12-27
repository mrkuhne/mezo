package io.mrkuhne.mezo.feature.companion.eval.area;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.eval.CapturingLlmCallRecorder;
import io.mrkuhne.mezo.feature.companion.eval.EvalCase;
import io.mrkuhne.mezo.feature.companion.eval.EvalClock;
import io.mrkuhne.mezo.feature.companion.eval.ModelComparePersonas;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Proxy;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.CopyOnWriteArrayList;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.config.BeanPostProcessor;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * The internal decisions area reaches its model calls (mezo-r36n9.534), with the memory switches set as production
 * sets them. The fake model never reports to the call recorder, so the test notes the call context at the
 * {@link CompanionLlm} port instead: that is the key the real adapter would record.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.atlas.current-rule=true", "mezo.companion.atlas.supersede-on-correction=true",
    "mezo.companion.atlas.user-only-evidence=true", "mezo.companion.atlas.structured-extraction=true",
    "mezo.companion.atlas.decision-engine=true", "mezo.companion.atlas.explicit-remember=true",
    "mezo.companion.atlas.auto-learn=true", "mezo.companion.atlas.sensitivity-gate=true"})
@Import({DecisionCases.class, ModelComparePersonas.class, CapturingLlmCallRecorder.Wiring.class,
    DecisionCasesTest.KeyNotingLlm.class})
class DecisionCasesTest extends AbstractIntegrationTest {

    @Autowired private DecisionCases decision;
    @Autowired private ModelComparePersonas personas;

    private static final List<String> CALLED = new CopyOnWriteArrayList<>();

    @TestConfiguration
    static class KeyNotingLlm {

        @Bean
        static BeanPostProcessor noteLlmKeys() {
            return new BeanPostProcessor() {
                @Override
                public Object postProcessAfterInitialization(Object bean, String name) {
                    if (!(bean instanceof CompanionLlm)) {
                        return bean;
                    }
                    return Proxy.newProxyInstance(CompanionLlm.class.getClassLoader(),
                        new Class<?>[] {CompanionLlm.class}, (proxy, method, args) -> {
                            if (method.getDeclaringClass() != Object.class) {
                                LlmCallContext context = new LlmCallContextHolder().get();
                                CALLED.add(context.feature() + "/" + context.operation());
                            }
                            try {
                                return method.invoke(bean, args);
                            } catch (InvocationTargetException e) {
                                throw e.getCause();
                            }
                        });
                }
            };
        }
    }

    @Test
    void decisionCases_shouldReachTheirModelCall_whenTheFakeLlmAnswers() {
        Set<String> keys = new LinkedHashSet<>(decision.features());
        keys.addAll(decision.stages());
        List<EvalCase> cases = EvalCase.load(decision.area());

        for (String key : keys) {
            EvalCase c = cases.stream().filter(x -> x.feature().equals(key)).findFirst()
                .orElseThrow(() -> new AssertionError("no case for " + key));
            EvalClock.install();
            EvalClock.at(c.asOf());
            try {
                UUID user = personas.seed(c.persona(), c.asOf());
                LlmActorContext.runAsCaptured(user, () -> {
                    decision.prepare(c, user);
                    return null;
                });
                CALLED.clear();
                LlmActorContext.runAsCaptured(user, () -> decision.run(c, user));
                assertThat(CALLED).as("model calls of %s", c.id()).contains(key);
            } finally {
                EvalClock.reset();
            }
        }
    }

    @Test
    void caseFile_shouldLoadAndNameOnlyKnownKeys() {
        List<EvalCase> cases = EvalCase.load(decision.area());

        assertThat(cases).isNotEmpty();
        assertThat(cases).allSatisfy(c -> {
            assertThat(decision.features()).contains(c.feature());
            assertThat(ModelComparePersonas.persona(c.persona())).isNotNull();
        });
        for (String key : decision.features()) {
            assertThat(cases.stream().filter(c -> c.feature().equals(key)).map(EvalCase::half).distinct())
                .as("halves of %s", key).containsExactlyInAnyOrder(EvalCase.TUNING, EvalCase.HELD);
        }
    }
}
