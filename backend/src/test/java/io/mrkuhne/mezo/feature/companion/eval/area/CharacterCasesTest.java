package io.mrkuhne.mezo.feature.companion.eval.area;

import static org.assertj.core.api.Assertions.assertThat;

import tools.jackson.databind.ObjectMapper;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.eval.AreaCases;
import io.mrkuhne.mezo.feature.companion.eval.EvalCase;
import io.mrkuhne.mezo.feature.companion.eval.EvalClock;
import io.mrkuhne.mezo.feature.companion.eval.ModelComparePersonas;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Proxy;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.config.BeanPostProcessor;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * The character area reaches the model under every key it claims (mezo-r36n9.534), with the switches of the production
 * arm. Against the fake model: no key, no money. The fake does not write the call log, so the key of each call is read
 * from the ambient call context by a proxy around the model port. Not transactional, like production's jobs.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.memory-platform.serving-mode=OLD", "mezo.feature.companion.enabled=true",
    "mezo.feature.proactive.enabled=true", "mezo.feature.character.enabled=true",
    "mezo.character.council-debate.cross-talk=false", "mezo.character.szakertok.min-covered-days=4"})
@Import({CharacterCases.class, ModelComparePersonas.class, CharacterCasesTest.ContextNoting.class})
class CharacterCasesTest extends AbstractIntegrationTest {

    @Autowired private CharacterCases character;
    @Autowired private ModelComparePersonas personas;
    @Autowired private ObjectMapper json;

    @Test
    void characterCases_shouldReachTheirModelCall_whenTheFakeLlmAnswers() {
        Map<String, Set<String>> reachedBy = new HashMap<>();
        for (String feature : character.features()) {
            EvalCase c = EvalCase.load("character").stream().filter(x -> x.feature().equals(feature)).findFirst()
                .orElseThrow();
            if (feature.equals(CharacterCases.INTEGRATE_COMPLEX)) {
                c = withSensitiveFakeProposal(c);
            }
            Object out = runOnce(c);

            assertThat(ContextNoting.SEEN).as("calls of %s (%s)", feature, c.id()).contains(feature);
            assertThat(out).as("output of %s (%s)", feature, c.id()).isNotNull();
            reachedBy.put(feature, Set.copyOf(ContextNoting.SEEN));
        }

        Set<String> reached = reachedBy.values().stream().flatMap(Set::stream).collect(Collectors.toSet());
        assertThat(reached).containsAll(character.stages());
    }

    @Test
    void caseFile_shouldLoadAndNameOnlyKnownKeys() {
        List<EvalCase> cases = EvalCase.load("character");

        assertThat(cases).isNotEmpty();
        assertThat(cases).allSatisfy(c -> {
            assertThat(c.feature()).isIn(character.features());
            assertThat(ModelComparePersonas.persona(c.persona())).isNotNull();
        });
        for (String feature : character.features()) {
            assertThat(cases.stream().filter(c -> c.feature().equals(feature)).map(EvalCase::half).distinct())
                .as("halves of %s", feature).containsExactlyInAnyOrder(EvalCase.TUNING, EvalCase.HELD);
        }
    }

    private Object runOnce(EvalCase c) {
        EvalClock.at(c.asOf());
        try {
            UUID user = personas.seed(c.persona(), c.asOf());
            LlmActorContext.runAsCaptured(user, () -> character.prepare(c, user));
            ContextNoting.SEEN.clear();
            Object out = LlmActorContext.runAsCaptured(user, () -> character.run(c, user));
            return out instanceof AreaCases.Result r ? r.output() : out;
        } finally {
            EvalClock.reset();
        }
    }

    /** The fake proposes plain new claims; this scripts a sensitive one, which production sends to the harder chair. */
    @SuppressWarnings("unchecked")
    private EvalCase withSensitiveFakeProposal(EvalCase c) {
        Map<String, Object> input = json.convertValue(c.input(), Map.class);
        List<Map<String, Object>> observations = new ArrayList<>((List<Map<String, Object>>) input.get("observations"));
        Map<String, Object> first = new HashMap<>(observations.get(0));
        first.put("text", first.get("text") + " [fake-char-proposals:[{\"kind\":\"NEW\",\"dimensionKey\":\"mental\","
            + "\"text\":\"Fake érzékeny javaslat.\",\"confidence\":0.5,\"sensitive\":true,\"rationale\":\"Fake.\"}]]");
        observations.set(0, first);
        input.put("observations", observations);
        return new EvalCase(c.id(), c.feature(), c.persona(), c.asOf(), c.half(), input, c.expected());
    }

    @TestConfiguration
    static class ContextNoting {

        static final List<String> SEEN = new CopyOnWriteArrayList<>();

        @Bean
        static BeanPostProcessor contextNotingModel() {
            return new BeanPostProcessor() {
                @Override
                public Object postProcessAfterInitialization(Object bean, String beanName) {
                    if (!(bean instanceof CompanionLlm)) {
                        return bean;
                    }
                    return Proxy.newProxyInstance(CompanionLlm.class.getClassLoader(),
                        new Class<?>[] {CompanionLlm.class}, (proxy, method, args) -> {
                            if (method.getName().startsWith("complete")) {
                                LlmCallContext context = new LlmCallContextHolder().get();
                                SEEN.add(context.feature() + "/" + context.operation());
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
}
