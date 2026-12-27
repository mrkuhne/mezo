package io.mrkuhne.mezo.feature.companion.eval.area;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.eval.AreaCases;
import io.mrkuhne.mezo.feature.companion.eval.EvalCase;
import io.mrkuhne.mezo.feature.companion.eval.EvalClock;
import io.mrkuhne.mezo.feature.companion.eval.ModelComparePersonas;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.time.Duration;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.stream.Collectors;
import org.aopalliance.intercept.MethodInterceptor;
import org.junit.jupiter.api.Test;
import org.springframework.aop.framework.ProxyFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.config.BeanPostProcessor;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * The chat area drives the streaming path and hands back the stored answer (mezo-r36n9.534). Against the fake model:
 * no key, no money. Not transactional, because the streamed turn commits in two transactions of its own.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.memory-platform.serving-mode=OLD",
    // as production and the measuring arm run the turn: the fast-path verdict and the conversation-first planner
    "mezo.companion.conversation.enabled=true",
    "mezo.companion.conversation.fast-path.enabled=true"
})
@Import({ChatCases.class, ModelComparePersonas.class, ChatCasesTest.CalledKeys.class})
class ChatCasesTest extends AbstractIntegrationTest {

    @Autowired private ChatCases chat;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private ModelComparePersonas personas;

    /** {@code feature/operation} of every model call, per acting user. */
    private static final Map<UUID, Set<String>> CALLED = new ConcurrentHashMap<>();

    /**
     * The fake model writes no call record, so the key is read where the real adapters read it: the
     * {@link LlmCallContext} bound at the moment the {@link CompanionLlm} is called.
     */
    @TestConfiguration
    static class CalledKeys {

        @Bean
        static BeanPostProcessor calledKeys(org.springframework.beans.factory.ObjectProvider<LlmCallContextHolder> holder) {
            return new BeanPostProcessor() {
                @Override
                public Object postProcessAfterInitialization(Object bean, String beanName) {
                    if (!(bean instanceof CompanionLlm)) {
                        return bean;
                    }
                    ProxyFactory proxy = new ProxyFactory(bean);
                    proxy.setProxyTargetClass(true);
                    proxy.addAdvice((MethodInterceptor) invocation -> {
                        UUID actor = LlmActorContext.capture();
                        LlmCallContext context = holder.getObject().get();
                        if (actor != null && context.feature() != null) {
                            CALLED.computeIfAbsent(actor, k -> ConcurrentHashMap.newKeySet())
                                .add(context.feature() + "/" + context.operation());
                        }
                        return invocation.proceed();
                    });
                    return proxy.getProxy();
                }
            };
        }
    }

    private static EvalCase aCase(String message) {
        return new EvalCase("chat-test-1", ChatCases.STREAM, null, LocalDate.now(), EvalCase.TUNING,
            Map.of("message", message, "mustMention", List.of("nincs ilyen szó|terv")), null);
    }

    @Test
    void run_shouldReturnTheStoredAnswer_whenTheStreamIsDone() {
        UUID user = databasePopulator.populateUser("chat-cases-done@test.local");

        Object out = LlmActorContext.runAsCaptured(user, () -> chat.run(aCase("mi a terv ma?"), user));

        assertThat(out).isInstanceOf(AreaCases.Result.class);
        AreaCases.Result result = (AreaCases.Result) out;
        assertThat(result.output()).isInstanceOf(String.class);
        assertThat((String) result.output()).isNotBlank();
        assertThat(result.lookups()).isNotNull();
        assertThat(result.context()).isNotBlank();
        assertThat(result.check()).containsKeys("mode", "degraded", "hits").containsEntry("total", 1);
    }

    @Test
    void run_shouldFail_whenTheStreamEndsWithAnError() {
        UUID user = databasePopulator.populateUser("chat-cases-error@test.local");

        // "aludtam" keeps the turn on the branch where the fake's scripted stream failure is wired in
        assertThatThrownBy(() -> LlmActorContext.runAsCaptured(user,
            () -> chat.run(aCase("aludtam jól, szállj el " + FakeCompanionLlm.FAIL_STREAM), user)))
            .isInstanceOf(IllegalStateException.class).hasMessageContaining("COMPANION_STREAM_FAILED");
    }

    @Test
    void chatCases_shouldReachTheirModelCall_whenTheFakeLlmAnswers() throws InterruptedException {
        List<EvalCase> cases = EvalCase.load("chat");
        EvalCase turn = cases.stream().filter(c -> "chat-gabor-kevert-muszak".equals(c.id())).findFirst().orElseThrow();
        EvalCase verdict = cases.stream().filter(c -> ChatCases.CLASSIFY.equals(c.feature())).findFirst().orElseThrow();

        // companion_chat/answer is not in the list: only the pre-conversation gear pipeline (conversation.enabled=false,
        // and a planner the fake answers only for a scripted message) reaches it, which no real case can
        assertThat(keysOf(turn, Set.of(ChatCases.STREAM, ChatCases.CLASSIFY, "companion_chat/conversation_plan",
            "companion_chat/follow_ups", "companion_chat/answer_attribution", "companion_chat/council_attribution")))
            .contains(ChatCases.STREAM, ChatCases.CLASSIFY, "companion_chat/conversation_plan",
                "companion_chat/follow_ups", "companion_chat/answer_attribution",
                "companion_chat/council_attribution");
        assertThat(keysOf(verdict, Set.of(ChatCases.CLASSIFY))).contains(ChatCases.CLASSIFY);
    }

    /** Runs one case as the measuring run does and waits for the after-answer calls of the wanted keys. */
    private Set<String> keysOf(EvalCase c, Set<String> wanted) throws InterruptedException {
        EvalClock.install();
        EvalClock.at(c.asOf());
        try {
            UUID user = c.persona() == null ? databasePopulator.populateUser("chat-cases-" + c.id() + "@test.local")
                : personas.seed(c.persona(), c.asOf());
            LlmActorContext.runAsCaptured(user, () -> {
                chat.prepare(c, user);
                return chat.run(c, user);
            });
            long deadline = System.nanoTime() + Duration.ofSeconds(30).toNanos();
            while (!CALLED.getOrDefault(user, Set.of()).containsAll(wanted) && System.nanoTime() < deadline) {
                Thread.sleep(100);
            }
            return CALLED.getOrDefault(user, Set.of());
        } finally {
            EvalClock.reset();
        }
    }

    @Test
    void caseFile_shouldLoadAndNameOnlyKnownKeys() {
        List<EvalCase> cases = EvalCase.load("chat");

        assertThat(cases).isNotEmpty().allSatisfy(c -> {
            assertThat(chat.features()).contains(c.feature());
            assertThat(c.id()).startsWith("chat-");
            if (c.persona() != null) {
                assertThat(ModelComparePersonas.persona(c.persona())).isNotNull();
            }
        });
        Map<String, Set<String>> halves = cases.stream().collect(Collectors.groupingBy(EvalCase::feature,
            Collectors.mapping(EvalCase::half, Collectors.toSet())));
        chat.features().forEach(feature -> assertThat(halves.get(feature)).as(feature)
            .containsExactlyInAnyOrder(EvalCase.TUNING, EvalCase.HELD));
    }

    @Test
    void right_shouldCompareTheVerdictWithTheLabel() {
        EvalCase labelled = EvalCase.load("chat").stream().filter(c -> ChatCases.CLASSIFY.equals(c.feature()))
            .findFirst().orElseThrow();

        assertThat(chat.right(labelled, labelled.expected().asString())).isTrue();
        assertThat(chat.right(labelled, "nem ez")).isFalse();
    }

    @Test
    void mentions_shouldAcceptAnyAlternative_ignoringCase() {
        assertThat(ChatCases.mentions("Ma 7,4 órát aludtál.", "7.4|7,4")).isTrue();
        assertThat(ChatCases.mentions("Ma keveset aludtál.", "7.4|7,4")).isFalse();
        assertThat(ChatCases.mentions(null, "bármi")).isFalse();
    }
}
