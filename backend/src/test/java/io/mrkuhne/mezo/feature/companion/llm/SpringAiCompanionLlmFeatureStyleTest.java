package io.mrkuhne.mezo.feature.companion.llm;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.auth.service.UserLanguage;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.CompanionLlm.Role;
import io.mrkuhne.mezo.feature.companion.CompanionLlm.Turn;
import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.config.LlmProvider;
import io.mrkuhne.mezo.feature.companion.config.ModelTier;
import io.mrkuhne.mezo.feature.llmlog.context.CallLabels;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.llmlog.service.LlmCallRecord;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Deque;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Supplier;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.messages.AssistantMessage;
import org.springframework.ai.chat.messages.Message;
import org.springframework.ai.chat.messages.MessageType;
import org.springframework.ai.chat.model.ChatModel;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.model.Generation;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.ai.chat.prompt.Prompt;
import org.springframework.ai.model.tool.ToolCallingChatOptions;
import org.springframework.ai.tool.ToolCallback;
import org.springframework.ai.tool.definition.ToolDefinition;
import reactor.core.publisher.Flux;
import reactor.core.scheduler.Schedulers;

/**
 * The per-function instruction block at the shared adapter (mezo-r36n9.534): appended once, before the
 * output-language directive, into the turn half when there is one, and only for the provider that has it. With
 * no block configured every call shape sends exactly what it sent before.
 */
class SpringAiCompanionLlmFeatureStyleTest {

    private static final UUID EN_USER = UUID.fromString("00000000-0000-0000-0000-0000000000e1");
    private static final String SYS = "RENDSZER";
    private static final String CTX = "KONTEXTUS";
    private static final String Q = "kérdés";
    private static final String STYLE = "[Szabály]\nSzámolj pontosan.";
    private static final String BLOCK = "\n" + STYLE + "\n";
    private static final String EN = OutputLanguageDirective.EN;
    private static final LlmCallContext NARRATE = CallLabels.label("day_review", "narrate", null, null);
    private static final Map<String, String> STYLED = Map.of("day_review/narrate", STYLE);
    private static final List<Turn> HISTORY = List.of(new Turn(Role.USER, "előbb"), new Turn(Role.ASSISTANT, "igen"));
    private static final List<CompanionLlm.InlineImage> IMAGES =
        List.of(new CompanionLlm.InlineImage(new byte[] {1, 2}, "image/png"));
    private static final CompanionLlm.InlineAudio AUDIO = new CompanionLlm.InlineAudio(new byte[] {1, 2}, "audio/webm");

    private final List<Prompt> prompts = new ArrayList<>();
    private final List<LlmCallRecord> records = new ArrayList<>();
    private final LlmCallContextHolder contextHolder = new LlmCallContextHolder();
    /** When true the fake model asks for one tool before answering — a two-round turn. */
    private boolean askForTool;
    /** Scripted answers in order; "ok" once they run out. */
    private final Deque<String> answers = new ArrayDeque<>();
    private static final String FAIL = "<hiba>";
    private Map<String, String> secondLook = Map.of();

    @Test
    void testComplete_shouldSendTheSameBytes_whenNoStyleIsSet() {
        CompanionLlm llm = adapter(LlmProvider.CLAUDE, Map.of());

        inNarrate(() -> {
            assertSent(() -> llm.complete(SYS, Q), SYS);
            assertSent(() -> llm.complete(SYS, Q, List.of(), Map.of()), SYS);
            assertSent(() -> llm.complete(SYS, HISTORY, Q, List.of(), Map.of()), SYS);
            assertSent(() -> llm.complete(SYS, CTX, HISTORY, Q, List.of(), Map.of()), SYS, CTX);
            assertSent(() -> llm.complete(SYS, null, List.of(), Q, List.of(), Map.of()), SYS);
            assertSent(() -> llm.completeSmart(SYS, Q), SYS);
            assertSent(() -> llm.completeSmart(SYS, CTX, HISTORY, Q), SYS, CTX);
            assertSent(() -> llm.stream(SYS, Q).collectList().block(), SYS);
            assertSent(() -> llm.stream(SYS, Q, List.of(), Map.of()).collectList().block(), SYS);
            assertSent(() -> llm.stream(SYS, HISTORY, Q, List.of(), Map.of()).collectList().block(), SYS);
            assertSent(() -> llm.stream(SYS, CTX, HISTORY, Q, List.of(), Map.of()).collectList().block(), SYS, CTX);
            assertSent(() -> llm.streamSmart(SYS, CTX, HISTORY, Q).collectList().block(), SYS, CTX);
            assertSent(() -> llm.complete(SYS, Q, IMAGES), SYS);
            assertSent(() -> llm.complete(SYS, Q, new byte[] {1, 2}, "image/png"), SYS);
            assertSent(() -> llm.complete(SYS, Q, AUDIO), SYS);
            return null;
        });
    }

    @Test
    void testComplete_shouldAppendTheStyleOnce_beforeTheLanguageDirective() {
        CompanionLlm llm = adapter(LlmProvider.CLAUDE, STYLED);

        english(() -> inNarrate(() -> {
            assertSent(() -> llm.complete(SYS, Q), SYS + BLOCK + EN);
            assertSent(() -> llm.complete(SYS, HISTORY, Q, List.of(), Map.of()), SYS + BLOCK + EN);
            assertSent(() -> llm.completeSmart(SYS, Q), SYS + BLOCK + EN);
            assertSent(() -> llm.complete(SYS, Q, IMAGES), SYS + BLOCK + EN);
            // a transcript is the user's own words: neither the block nor the directive
            assertSent(() -> llm.complete(SYS, Q, AUDIO), SYS);
            return null;
        }));
    }

    @Test
    void testComplete_shouldLeaveTheSystemHeadUnchanged_whenThereIsTurnContext() {
        CompanionLlm llm = adapter(LlmProvider.CLAUDE, STYLED);

        inNarrate(() -> {
            assertSent(() -> llm.complete(SYS, CTX, HISTORY, Q, List.of(), Map.of()), SYS, CTX + BLOCK);
            assertSent(() -> llm.complete(SYS, CTX, List.of(), Q, List.of(), Map.of()), SYS, CTX + BLOCK);
            assertSent(() -> llm.completeSmart(SYS, CTX, HISTORY, Q), SYS, CTX + BLOCK);
            assertSent(() -> llm.stream(SYS, CTX, HISTORY, Q, List.of(), Map.of()).collectList().block(),
                SYS, CTX + BLOCK);
            assertSent(() -> llm.streamSmart(SYS, CTX, HISTORY, Q).collectList().block(), SYS, CTX + BLOCK);
            // a blank turn context is no turn context
            assertSent(() -> llm.complete(SYS, "  ", List.of(), Q, List.of(), Map.of()), SYS + BLOCK);
            return null;
        });
    }

    @Test
    void testComplete_shouldSendTheStyleOnEveryToolRound_whenTheModelCallsATool() {
        CompanionLlm llm = adapter(LlmProvider.CLAUDE, STYLED);
        askForTool = true;

        inNarrate(() -> llm.complete(SYS, CTX, List.of(), Q, List.of(pingTool()), Map.of()));

        assertThat(prompts).hasSize(2);
        assertThat(prompts).allSatisfy(prompt -> assertThat(systemTexts(prompt)).containsExactly(SYS, CTX + BLOCK));
    }

    @Test
    void testStream_shouldAppendTheStyle_whenSubscribedOnAnotherThread() {
        CompanionLlm llm = adapter(LlmProvider.CLAUDE, STYLED);
        Flux<String> cheap = inNarrate(() -> llm.stream(SYS, List.of(), Q, List.of(), Map.of()));
        Flux<String> smart = inNarrate(() -> llm.streamSmart(SYS, CTX, List.of(), Q));

        cheap.subscribeOn(Schedulers.boundedElastic()).collectList().block();
        smart.subscribeOn(Schedulers.boundedElastic()).collectList().block();

        assertThat(systemTexts()).containsExactly(SYS + BLOCK, SYS, CTX + BLOCK);
    }

    @Test
    void testRecord_shouldLogTheAppendedStyle() {
        CompanionLlm llm = adapter(LlmProvider.CLAUDE, STYLED);

        inNarrate(() -> {
            llm.complete(SYS, Q);
            llm.complete(SYS, CTX, List.of(), Q, List.of(), Map.of());
            return llm.stream(SYS, Q).collectList().block();
        });

        assertThat(records).extracting(LlmCallRecord::systemPrompt)
            .containsExactly(SYS + BLOCK, SYS + CTX + BLOCK, SYS + BLOCK);
    }

    @Test
    void testComplete_shouldIgnoreClaudesStyle_whenTheProviderIsOpenAi() {
        CompanionLlm llm = adapter(LlmProvider.OPENAI, STYLED);

        inNarrate(() -> {
            assertSent(() -> llm.complete(SYS, Q), SYS);
            assertSent(() -> llm.completeSmart(SYS, CTX, HISTORY, Q), SYS, CTX);
            return null;
        });
    }

    // ── the second look (mezo-r36n9.573) ────────────────────────────────────────

    @Test
    void testSecondLook_shouldSwapThePassage_andBeAuditedAsItsOwnCall() {
        secondLook = Map.of("day_review/narrate", "checker");
        answers.addAll(List.of("A bal vállad fájt. Pihenj.",
            "{\"cserek\":[{\"regi\":\"A bal vállad\",\"uj\":\"A vállad\"}]}"));

        String text = inNarrate(() -> adapter(LlmProvider.CLAUDE, STYLED).complete(SYS, Q));

        assertThat(text).isEqualTo("A vállad fájt. Pihenj.");
        assertThat(systemTexts()).containsExactly(SYS + BLOCK, SecondLook.PROMPT);
        assertThat(prompts.get(1).getContents()).contains(SYS, STYLE, Q, "A bal vállad fájt.");
        assertThat(records).extracting(r -> r.context().operation()).containsExactly("narrate", "narrate+second_look");
        assertThat(records).extracting(r -> r.context().feature()).containsOnly("day_review");
    }

    @Test
    void testSecondLook_shouldRunOnTheSmartTierToo() {
        secondLook = Map.of("day_review", "checker");
        answers.addAll(List.of("Jó nap volt.", "{\"cserek\":[]}"));

        assertThat(inNarrate(() -> adapter(LlmProvider.CLAUDE, Map.of()).completeSmart(SYS, Q))).isEqualTo("Jó nap volt.");
        assertThat(records).extracting(LlmCallRecord::requestedModel).containsExactly("smart", "checker");
    }

    @Test
    void testSecondLook_shouldKeepTheText_whenTheCheckFails() {
        secondLook = Map.of("day_review/narrate", "checker");
        CompanionLlm llm = adapter(LlmProvider.CLAUDE, Map.of());

        answers.addAll(List.of("Jó nap volt.", "nem JSON"));
        assertThat(inNarrate(() -> llm.complete(SYS, Q))).isEqualTo("Jó nap volt.");
        answers.addAll(List.of("Jó nap volt.", FAIL));
        assertThat(inNarrate(() -> llm.complete(SYS, Q))).isEqualTo("Jó nap volt.");
    }

    @Test
    void testSecondLook_shouldNotRun_whenTheInputIsNotTheWholeSource_orTheProviderHasNone() {
        secondLook = Map.of("day_review/narrate", "checker");
        CompanionLlm llm = adapter(LlmProvider.CLAUDE, Map.of());

        inNarrate(() -> {
            assertSent(() -> llm.complete(SYS, HISTORY, Q, List.of(), Map.of()), SYS);
            assertSent(() -> llm.complete(SYS, null, List.of(), Q, List.of(pingTool()), Map.of()), SYS);
            assertSent(() -> llm.stream(SYS, Q).collectList().block(), SYS);
            assertSent(() -> adapter(LlmProvider.OPENAI, Map.of()).complete(SYS, Q), SYS);
            return null;
        });
        contextHolder.runWith(CallLabels.label("day_review", "other", null, null), () -> {
            assertSent(() -> llm.complete(SYS, Q), SYS);
            return null;
        });
    }

    // ── fixtures ────────────────────────────────────────────────────────────────

    /** Runs one call and compares every system message it sent, byte for byte. */
    private void assertSent(Runnable call, String... expected) {
        prompts.clear();
        call.run();
        assertThat(prompts).hasSize(1);
        assertThat(systemTexts()).containsExactly(expected);
    }

    private <T> T inNarrate(Supplier<T> body) {
        return contextHolder.runWith(NARRATE, body);
    }

    private <T> T english(Supplier<T> body) {
        Object[] out = new Object[1];
        LlmActorContext.runAs(EN_USER, () -> out[0] = body.get());
        @SuppressWarnings("unchecked")
        T result = (T) out[0];
        return result;
    }

    private List<String> systemTexts() {
        return prompts.stream().flatMap(prompt -> systemTexts(prompt).stream()).toList();
    }

    private static List<String> systemTexts(Prompt prompt) {
        return prompt.getInstructions().stream()
            .filter(m -> m.getMessageType() == MessageType.SYSTEM)
            .map(Message::getText)
            .toList();
    }

    private static ToolCallback pingTool() {
        return new ToolCallback() {
            @Override
            public ToolDefinition getToolDefinition() {
                return ToolDefinition.builder()
                    .name("ping")
                    .description("ping")
                    .inputSchema("{\"type\":\"object\",\"properties\":{}}")
                    .build();
            }

            @Override
            public String call(String toolInput) {
                return "pong";
            }
        };
    }

    /**
     * The shared adapter itself, with only the three things a provider supplies. Claude's styles sit in the
     * claude block; the other two providers have none, as in the shipped settings.
     */
    private SpringAiCompanionLlm adapter(LlmProvider provider, Map<String, String> claudeStyles) {
        ChatModel model = new ChatModel() {
            @Override
            public ChatResponse call(Prompt prompt) {
                prompts.add(prompt);
                AssistantMessage answer = askForTool && prompts.size() == 1
                    ? AssistantMessage.builder()
                        .content("")
                        .toolCalls(List.of(new AssistantMessage.ToolCall("t1", "function", "ping", "{}")))
                        .build()
                    : new AssistantMessage(answers.isEmpty() ? "ok" : answers.poll());
                if (FAIL.equals(answer.getText())) {
                    throw new IllegalStateException("provider down");
                }
                return new ChatResponse(List.of(new Generation(answer)));
            }

            @Override
            public Flux<ChatResponse> stream(Prompt prompt) {
                return Flux.just(call(prompt));
            }

            /** Tool-calling options like the real models': without them the tool loop never runs. */
            @Override
            public ChatOptions getOptions() {
                return ToolCallingChatOptions.builder().build();
            }
        };
        UserLanguage language = new UserLanguage(null) {
            @Override
            public String of(UUID userId) {
                return EN_USER.equals(userId) ? "en" : DEFAULT;
            }
        };
        LlmModelRouter router = new LlmModelRouter(tier(Map.of()), tier(Map.of()),
            tier(claudeStyles, secondLook), contextHolder);
        return new SpringAiCompanionLlm(model, new GoogleGenAiUsageExtractor(), router, provider, records::add,
            contextHolder, language) {
            @Override
            protected ChatOptions.Builder<?> optionsFor(String modelId, ModelTier tier, boolean carriesTools) {
                return ToolCallingChatOptions.builder().model(modelId);
            }
        };
    }

    private static CompanionProperties.Llm.Tier tier(Map<String, String> featureStyles) {
        return tier(featureStyles, Map.of());
    }

    private static CompanionProperties.Llm.Tier tier(Map<String, String> featureStyles,
                                                     Map<String, String> secondLook) {
        return new CompanionProperties.Llm.Tier("cheap", "smart", null, Map.of(), Map.of(), null, null, null, null,
            featureStyles, secondLook);
    }
}
