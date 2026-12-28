package io.mrkuhne.mezo.feature.companion.llm;

import io.mrkuhne.mezo.feature.auth.service.UserLanguage;
import io.mrkuhne.mezo.feature.companion.ChatHistory;
import io.mrkuhne.mezo.feature.companion.config.LlmProvider;
import io.mrkuhne.mezo.feature.companion.config.ModelTier;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.CompanionLlm.Role;
import io.mrkuhne.mezo.feature.companion.CompanionLlm.Turn;
import io.mrkuhne.mezo.feature.companion.llm.LlmUsageExtractor.UsageInfo;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.llmlog.entity.CallKind;
import io.mrkuhne.mezo.feature.llmlog.entity.CallStatus;
import io.mrkuhne.mezo.feature.llmlog.service.LlmCallRecord;
import io.mrkuhne.mezo.feature.llmlog.service.LlmCallRecorder;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import lombok.extern.slf4j.Slf4j;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.messages.AssistantMessage;
import org.springframework.ai.chat.messages.Message;
import org.springframework.ai.chat.messages.UserMessage;
import org.springframework.ai.chat.model.ChatModel;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.model.Generation;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.ai.content.Media;
import org.springframework.ai.tool.ToolCallback;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.util.MimeTypeUtils;
import org.springframework.util.StringUtils;
import reactor.core.publisher.Flux;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicReference;
import java.util.function.Supplier;

/**
 * Everything a Spring AI {@link CompanionLlm} adapter does that is NOT provider-specific
 * (mezo-ozri.2): the two tier-bound {@link ChatClient}s, the tool-loop round tally, and the audit
 * record emitted on every terminal — success, failure, and a mid-stream cancel. Tools ride the
 * ChatClient request spec; Spring AI runs the tool-execution loop internally (V0.5).
 *
 * <p>A subclass supplies three things and nothing else: the provider's {@link ChatModel}, the
 * provider's {@link LlmUsageExtractor}, and {@link #optionsFor} — the hook that turns one RESOLVED
 * model id into that provider's options. Anything a provider must do DIFFERENTLY —
 * {@code OpenAiCompanionLlm} routing audio and vision back to Gemini, for instance — is an override
 * of the matching {@code complete} overload.
 *
 * <p><b>The model is per CALL, not per boot (mezo-ozri.4).</b> Until {@link LlmModelRouter} existed
 * this class built one ChatClient per tier with the tier's model baked into its defaults; now there
 * is ONE client and every request states its own options, so moving a feature to another model is a
 * YAML edit. The resolved id is what the audit row records, or every cost report would name the
 * tier default instead of what was actually asked for.
 *
 * <p><b>Audit logging (mezo-2zyu).</b> Every call path here is the LAST place that still sees the
 * provider's raw metadata, so every path reports one {@link LlmCallRecord} — SUCCESS with the token
 * breakdown, or ERROR with the exception's identity, always rethrowing unchanged. The adapter never
 * checks whether logging is on: with the switch off the injected {@link LlmCallRecorder} is the
 * no-op, so the audit trail can never fail (or slow) a user's call.
 */
@Slf4j
public abstract class SpringAiCompanionLlm implements CompanionLlm {

    private final ChatClient chatClient;
    /** Resolves WHICH model serves each call; also read by {@link #optionsFor} for the effort. */
    protected final LlmModelRouter llmModelRouter;
    private final LlmProvider provider;
    private final LlmCallRecorder llmCallRecorder;
    private final LlmCallContextHolder llmCallContextHolder;
    private final LlmUsageExtractor llmUsageExtractor;
    private final UserLanguage userLanguage;

    /**
     * @param chatModel         the provider's ChatModel. Subclasses MUST inject it with a
     *                          {@code @Qualifier} (mezo-ozri.1): each Spring AI starter contributes
     *                          its own, so an unqualified injection point turns every context
     *                          ambiguous. Guarded by {@code ChatModelQualifierIT}.
     * @param llmUsageExtractor the provider's usage extractor — qualified for the same reason, the
     *                          port has one implementation per provider.
     * @param llmModelRouter    resolves the model id of each call from config (mezo-ozri.4).
     * @param provider          which provider's config block the router reads for this adapter — a
     *                          Gemini call may never resolve an OpenAI model id (spec §A1).
     */
    protected SpringAiCompanionLlm(ChatModel chatModel, LlmUsageExtractor llmUsageExtractor,
                                   LlmModelRouter llmModelRouter, LlmProvider provider,
                                   LlmCallRecorder llmCallRecorder,
                                   LlmCallContextHolder llmCallContextHolder,
                                   UserLanguage userLanguage) {
        this.userLanguage = userLanguage;
        this.llmCallRecorder = llmCallRecorder;
        this.llmCallContextHolder = llmCallContextHolder;
        this.llmUsageExtractor = llmUsageExtractor;
        this.llmModelRouter = llmModelRouter;
        this.provider = provider;
        // mezo-58ig: the per-round usage observer — stateless; the per-call state is the
        // LlmRoundUsage tally each call plants in the request context.
        this.chatClient = ChatClient.builder(chatModel)
            .defaultAdvisors(new LlmRoundUsageAdvisor(llmUsageExtractor))
            .build();
    }

    /**
     * The provider's options for ONE resolved call. Replaces both the tier options that used to be
     * constructor arguments and the old {@code toolCallOptions()} hook (mezo-ozri.4): since the
     * model is chosen per call, the options must be built per call too, and the only two things
     * that vary besides the id are the tier — which reasoning effort applies — and whether the
     * request carries function tools, which on OpenAI forces that effort to {@code none}
     * (mezo-ozri.3).
     *
     * <p>A BUILDER, because that is what the 2.0 request spec's {@code options(..)} takes.
     */
    protected abstract ChatOptions.Builder<?> optionsFor(String model, ModelTier tier, boolean carriesTools);


    /**
     * Everything the adapter itself appends to {@code prompt}: this provider's instructions for the
     * calling function (mezo-r36n9.534), then the acting account's output-language directive
     * (mezo-n4wf5.11), so the directive stays the very last thing the model reads. {@code prompt}
     * itself when neither applies. Called exactly once per call, on the CALLER's thread, at the entry
     * point that first receives the prompt — the result is both what is sent and what is audited.
     * Never applied by a method that merely delegates to another entry point (the 5-arg overloads,
     * the media hand-off to Gemini), and never by transcription.
     */
    private String withAdditions(String prompt) {
        return OutputLanguageDirective.apply(withFeatureStyle(prompt), userLanguage.current(),
            llmCallContextHolder.get().feature());
    }

    /** Appended, never prepended: the fake LLM dispatches on the start of the prompt and the cache keys on it. */
    private String withFeatureStyle(String prompt) {
        String style = llmModelRouter.featureStyleFor(provider);
        return prompt == null || style.isEmpty() ? prompt : prompt + "\n" + style + "\n";
    }

    /**
     * The two instruction halves with the additions on the very end of what the model reads: on the
     * turn context when there is one (it is the later of the two system messages and the cacheable
     * system prefix stays untouched), else on the system prompt.
     */
    private Instructions withAdditions(String systemPrompt, String turnContext) {
        if (turnContext == null || turnContext.isBlank()) {
            return new Instructions(withAdditions(systemPrompt), turnContext);
        }
        return new Instructions(systemPrompt, withAdditions(turnContext));
    }

    private record Instructions(String systemPrompt, String turnContext) {
        String joined() {
            return CompanionLlm.joinInstructions(systemPrompt, turnContext);
        }
    }

    /** The model this call resolves to — sent to the provider AND recorded on the audit row. */
    private String route(ModelTier tier, CallKind kind) {
        return llmModelRouter.modelFor(provider, tier, kind);
    }

    /**
     * The smart tier, overridden ON PURPOSE (spec §8.3): the {@link CompanionLlm} interface default
     * routes this straight to the cheap tier, so an adapter that inherits it sends all 19
     * smart-tier call sites to the wrong model — silently, with no error anywhere.
     */
    @Override
    public String completeSmart(String basePrompt, String userMessage) {
        String systemPrompt = withAdditions(basePrompt);
        String model = route(ModelTier.SMART, CallKind.SMART);
        CallSpec spec = CallSpec.of(CallKind.SMART, model, systemPrompt, userMessage);
        LlmRoundUsage tally = new LlmRoundUsage();
        String text = recorded(spec, tally,
            () -> chatClient.prompt().system(systemPrompt).user(userMessage)
                .options(optionsFor(model, ModelTier.SMART, false))
                .advisors(a -> a.param(LlmRoundUsage.CONTEXT_KEY, tally))
                .call().chatResponse());
        return secondLook(text, spec, ModelTier.SMART);
    }

    /**
     * The smart tier for a whole conversational turn (spec 2026-09-16). Overridden ON PURPOSE for
     * the same reason as {@link #completeSmart(String, String)}: the interface default drops to the
     * cheap tier, silently, with no error anywhere.
     */
    @Override
    public String completeSmart(String basePrompt, String baseContext, List<Turn> history,
                                String userMessage) {
        Instructions in = withAdditions(basePrompt, baseContext);
        String systemPrompt = in.systemPrompt();
        String turnContext = in.turnContext();
        String model = route(ModelTier.SMART, CallKind.SMART);
        CallSpec spec = new CallSpec(CallKind.SMART, model,
            in.joined(), userMessage,
            ChatHistory.render(history), null, null, null, false);
        LlmRoundUsage tally = new LlmRoundUsage();
        return recorded(spec, tally,
            () -> request(systemPrompt, turnContext, history, userMessage, List.of(), Map.of(),
                model, ModelTier.SMART, tally)
                .call().chatResponse());
    }

    /** Streamed twin of {@link #completeSmart(String, String, List, String)}. Also tool-free. */
    @Override
    public Flux<String> streamSmart(String basePrompt, String baseContext, List<Turn> history,
                                    String userMessage) {
        // Resolved HERE, on the submitting thread: the stream itself runs on a pool thread.
        Instructions in = withAdditions(basePrompt, baseContext);
        String systemPrompt = in.systemPrompt();
        String turnContext = in.turnContext();
        String model = route(ModelTier.SMART, CallKind.SMART);
        CallSpec spec = new CallSpec(CallKind.SMART, model,
            in.joined(), userMessage,
            ChatHistory.render(history), null, null, null, true);
        return streamRecorded(spec, model, ModelTier.SMART, systemPrompt, turnContext, history,
            userMessage, List.of(), Map.of());
    }

    @Override
    public String complete(String systemPrompt, List<Turn> history, String userMessage,
                           List<ToolCallback> tools, Map<String, Object> toolContext) {
        return complete(systemPrompt, null, history, userMessage, tools, toolContext);
    }

    @Override
    public String complete(String basePrompt, String baseContext, List<Turn> history, String userMessage,
                           List<ToolCallback> tools, Map<String, Object> toolContext) {
        Instructions in = withAdditions(basePrompt, baseContext);
        String systemPrompt = in.systemPrompt();
        String turnContext = in.turnContext();
        // TOOL vs CHAT is the only kind distinction observable at call time; the executed round
        // count arrives per-call via the LlmRoundUsage tally (mezo-58ig).
        CallKind kind = tools.isEmpty() ? CallKind.CHAT : CallKind.TOOL;
        String model = route(ModelTier.CHEAP, kind);
        CallSpec spec = new CallSpec(kind, model,
            in.joined(), userMessage,
            ChatHistory.render(history), null, null, null, false);
        LlmRoundUsage tally = new LlmRoundUsage();
        String text = recorded(spec, tally,
            () -> request(systemPrompt, turnContext, history, userMessage, tools, toolContext, model,
                ModelTier.CHEAP, tally)
                .call().chatResponse());
        // what a tool returned or an earlier turn said is not in this call's own input, so it cannot be checked
        return tools.isEmpty() && history.isEmpty() ? secondLook(text, spec, ModelTier.CHEAP) : text;
    }

    /**
     * The finished text read once more against its own input (mezo-r36n9.573), by the model the provider's
     * {@code second-look} names for the function. It can only take out or correct a passage, and it can never cost
     * the caller the answer: any failure hands back the text as it was. Audited as its own row, on the caller's
     * feature with the operation marked, so its price stays visible.
     */
    private String secondLook(String text, CallSpec checked, ModelTier tier) {
        String model = llmModelRouter.secondLookModelFor(provider);
        if (model == null || text == null || text.isBlank()) {
            return text;
        }
        String question = SecondLook.question(checked.systemPrompt(), checked.userMessage(), text);
        CallSpec spec = CallSpec.of(checked.kind(), model, SecondLook.PROMPT, question);
        LlmRoundUsage tally = new LlmRoundUsage();
        LlmCallContext caller = llmCallContextHolder.get();
        LlmCallContext context = new LlmCallContext(caller.feature(),
            (caller.operation() == null ? "" : caller.operation() + "+") + SecondLook.FEATURE,
            caller.entityKind(), caller.entityId());
        try {
            ChatOptions.Builder<?> options = checkerOptions(model, tier, caller);
            return SecondLook.apply(text, recorded(spec, tally, context,
                () -> chatClient.prompt().system(SecondLook.PROMPT).user(question)
                    .options(options)
                    .advisors(a -> a.param(LlmRoundUsage.CONTEXT_KEY, tally))
                    .call().chatResponse()));
        } catch (RuntimeException ex) {
            log.warn("Second look failed for {}, keeping the text as written: {}", context.feature(),
                ex.getClass().getSimpleName());
            return text;
        }
    }

    /** The checker's own effort and timeout, not the writer's: both are read off the bound feature. */
    private ChatOptions.Builder<?> checkerOptions(String model, ModelTier tier, LlmCallContext caller) {
        llmCallContextHolder.set(new LlmCallContext(SecondLook.FEATURE, null, null, null));
        try {
            return optionsFor(model, tier, false);
        } finally {
            llmCallContextHolder.set(caller);
        }
    }

    @Override
    public String complete(String basePrompt, String userMessage, List<InlineImage> images) {
        String systemPrompt = withAdditions(basePrompt);
        // Image MARKERS only — the bytes are ephemeral by contract and must never reach the log.
        String model = route(ModelTier.CHEAP, CallKind.VISION);
        CallSpec spec = new CallSpec(CallKind.VISION, model, systemPrompt, userMessage, null,
            images.size(), totalBytes(images), firstMimeType(images), false);
        LlmRoundUsage tally = new LlmRoundUsage();
        return recorded(spec, tally, () -> chatClient.prompt()
            .options(optionsFor(model, ModelTier.CHEAP, false))
            .system(systemPrompt)
            .user(u -> {
                u.text(userMessage == null || userMessage.isBlank() ? "(no text)" : userMessage);
                for (InlineImage img : images) {
                    u.media(Media.builder()
                        .mimeType(MimeTypeUtils.parseMimeType(img.mimeType()))
                        .data(new ByteArrayResource(img.bytes()))
                        .build());
                }
            })
            .advisors(a -> a.param(LlmRoundUsage.CONTEXT_KEY, tally))
            .call()
            .chatResponse());
    }

    @Override
    public String complete(String systemPrompt, String userMessage, InlineAudio audio) {
        // Nothing is appended here, neither a function's instructions nor the output-language directive: a
        // transcript is the user's own words, verbatim (mezo-n4wf5.11). The call site's slug is the generic
        // "companion", so the exemption is the overload itself.
        // Audio MARKERS only — like the vision path, the bytes are ephemeral and never logged.
        // They ride the same image_* columns (count/bytes/mime), which are the generic media block.
        String model = route(ModelTier.CHEAP, CallKind.TRANSCRIBE);
        CallSpec spec = new CallSpec(CallKind.TRANSCRIBE, model, systemPrompt, userMessage, null,
            1, (long) (audio.bytes() == null ? 0 : audio.bytes().length), audio.mimeType(), false);
        LlmRoundUsage tally = new LlmRoundUsage();
        return recorded(spec, tally, () -> chatClient.prompt()
            .options(optionsFor(model, ModelTier.CHEAP, false))
            .system(systemPrompt)
            .user(u -> {
                u.text(userMessage == null || userMessage.isBlank() ? "(no text)" : userMessage);
                u.media(Media.builder()
                    .mimeType(MimeTypeUtils.parseMimeType(audio.mimeType()))
                    .data(new ByteArrayResource(audio.bytes()))
                    .build());
            })
            .advisors(a -> a.param(LlmRoundUsage.CONTEXT_KEY, tally))
            .call()
            .chatResponse());
    }

    @Override
    public Flux<String> stream(String systemPrompt, List<Turn> history, String userMessage,
                               List<ToolCallback> tools, Map<String, Object> toolContext) {
        return stream(systemPrompt, null, history, userMessage, tools, toolContext);
    }

    @Override
    public Flux<String> stream(String basePrompt, String baseContext, List<Turn> history, String userMessage,
                               List<ToolCallback> tools, Map<String, Object> toolContext) {
        // Resolved HERE, on the submitting thread: the stream itself runs on a pool thread.
        Instructions in = withAdditions(basePrompt, baseContext);
        String systemPrompt = in.systemPrompt();
        String turnContext = in.turnContext();
        // Both the context and the routing decision are read HERE, on the caller's thread: a
        // re-subscription runs the defer elsewhere, where the feature slug is no longer bound.
        String model = route(ModelTier.CHEAP, CallKind.CHAT_STREAM);
        CallSpec spec = new CallSpec(CallKind.CHAT_STREAM, model,
            in.joined(), userMessage,
            ChatHistory.render(history), null, null, null, true);
        return streamRecorded(spec, model, ModelTier.CHEAP, systemPrompt, turnContext, history, userMessage,
            tools, toolContext);
    }

    /**
     * The streamed twin of {@link #recorded}: the outcome is only known when the Flux terminates, so
     * the record is emitted from the terminal signals instead of a try/catch.
     *
     * <p>The context is read HERE (the caller's thread still owns it); everything per-subscription
     * lives inside the {@code defer} so a re-subscribed stream is timed and recorded on its own. The
     * provider attaches the usage block to the LAST chunk only — hence the running reference; if the
     * stream ends without one, the token columns stay null rather than fabricated.
     *
     * <p>Three mutually exclusive terminals, each recording exactly once (the CAS guard): complete
     * ⇒ SUCCESS, error ⇒ ERROR, and — mezo-1rz9 — a downstream cancel (the SSE client
     * disconnected) ⇒ CANCELLED with the partial answer, because the provider billed the tokens
     * generated up to that point even though neither complete nor error will ever fire.
     *
     * <p>Shared by every streamed entry point (the cheap-tier {@link #stream} and the smart-tier
     * {@link #streamSmart}) so there is exactly one CAS-guarded recorder (mezo-1rz9) to keep correct.
     */
    private Flux<String> streamRecorded(CallSpec spec, String model, ModelTier tier, String systemPrompt,
                                        String turnContext, List<Turn> history, String userMessage,
                                        List<ToolCallback> tools, Map<String, Object> toolContext) {
        LlmCallContext context = llmCallContextHolder.get();
        var actor = LlmActorContext.capture();
        // mezo-r36n9.18: the defer body runs on subscribe, after the caller's AnswerMode.bind has unwound - capture
        // the mode now and re-bind it there, or thinking/fast lose their reasoning level on the streamed path.
        AnswerMode mode = AnswerMode.current();
        // mezo-r36n9.313: the same for the turn's photos — the request is built inside the defer.
        TurnImages photos = TurnImages.current();

        return Flux.defer(() -> mode.bind(() -> photos.bind(() -> LlmActorContext.runAsCaptured(actor, () -> {
            long startedAt = System.nanoTime();
            AtomicReference<ChatResponse> lastChunk = new AtomicReference<>();
            AtomicBoolean recordedOnce = new AtomicBoolean(false);
            LlmRoundUsage tally = new LlmRoundUsage();
            StringBuilder answer = new StringBuilder();
            return request(systemPrompt, turnContext, history, userMessage, tools, toolContext, model,
                tier, tally)
                .stream().chatResponse()
                .doOnNext(response -> {
                    lastChunk.set(response);
                    String text = textOf(response);
                    if (text != null) {
                        answer.append(text);
                    }
                })
                .doOnError(ex -> {
                    if (recordedOnce.compareAndSet(false, true)) {
                        LlmActorContext.runAsCaptured(actor, () ->
                            llmCallRecorder.record(failureRecord(spec, ex, startedAt, context)));
                    }
                })
                .doOnComplete(() -> {
                    if (recordedOnce.compareAndSet(false, true)) {
                        LlmActorContext.runAsCaptured(actor, () -> llmCallRecorder.record(
                            successRecord(spec, lastChunk.get(), answer.toString(), startedAt, context, tally)));
                    }
                })
                .doOnCancel(() -> {
                    if (recordedOnce.compareAndSet(false, true)) {
                        LlmActorContext.runAsCaptured(actor, () -> llmCallRecorder.record(
                            cancelRecord(spec, lastChunk.get(), answer.toString(), startedAt, context, tally)));
                    }
                });
        })))).handle((response, sink) -> {
            // Same emission shape as ChatClient's own stream().content(): null AND empty chunks are
            // dropped (the final usage-only chunk carries no text) — the SSE contract is unchanged.
            String text = textOf(response);
            if (StringUtils.hasLength(text)) {
                sink.next(text);
            }
        });
    }

    /** Times one blocking call, reports it either way, and hands the caller exactly what it had before. */
    private String recorded(CallSpec spec, LlmRoundUsage tally, Supplier<ChatResponse> call) {
        return recorded(spec, tally, llmCallContextHolder.get(), call);
    }

    private String recorded(CallSpec spec, LlmRoundUsage tally, LlmCallContext context, Supplier<ChatResponse> call) {
        long startedAt = System.nanoTime();
        try {
            ChatResponse response = call.get();
            String text = textOf(response);
            llmCallRecorder.record(successRecord(spec, response, text, startedAt, context, tally));
            return text;
        } catch (RuntimeException ex) {
            llmCallRecorder.record(failureRecord(spec, ex, startedAt, context));
            throw ex;
        }
    }

    private LlmCallRecord successRecord(CallSpec spec, ChatResponse response, String responseText,
                                        long startedAt, LlmCallContext context, LlmRoundUsage tally) {
        return usageRecord(spec, response, startedAt, context, tally)
            .status(CallStatus.SUCCESS)
            .responseText(responseText)
            .build();
    }

    /**
     * mezo-1rz9: the subscriber cancelled mid-stream. What the provider revealed up to that point IS
     * recorded — the partial answer and any usage the tally caught from completed rounds — because
     * those tokens were billed; what never arrived (usually the final usage chunk) stays null.
     */
    private LlmCallRecord cancelRecord(CallSpec spec, ChatResponse lastChunk, String partialAnswer,
                                       long startedAt, LlmCallContext context, LlmRoundUsage tally) {
        return usageRecord(spec, lastChunk, startedAt, context, tally)
            .status(CallStatus.CANCELLED)
            .responseText(partialAnswer.isEmpty() ? null : partialAnswer)
            .build();
    }

    /**
     * The shared usage resolution (mezo-58ig): the per-round tally WINS whenever it saw a round,
     * because Spring AI 2.0's tool loop returns the last round's response as the final one — its
     * usage covers one round, not the turn — while the tally holds every billed round's own counts
     * (on a single-round call the two are the same numbers). The observed round count also makes
     * {@code tool_rounds} recordable at last: N usage-reporting rounds ⇒ N-1 tool-execution rounds.
     */
    private LlmCallRecord.LlmCallRecordBuilder usageRecord(CallSpec spec, ChatResponse response,
                                                           long startedAt, LlmCallContext context,
                                                           LlmRoundUsage tally) {
        UsageInfo usage = llmUsageExtractor.extract(response);
        boolean tallied = tally.hasRounds();
        return baseRecord(spec, startedAt, context)
            .servedModel(usage.servedModel())
            .serviceTier(usage.serviceTier())
            // mezo-8z79: read from the SAME response the usage came from — on a streamed call that
            // is the last chunk, which is where the finish reason lives.
            .finishReason(llmUsageExtractor.finishReason(response))
            .tokens(tallied ? tally.toTokenUsage() : usage.tokens())
            .toolRounds(tallied ? tally.rounds() - 1 : null);
    }

    private LlmCallRecord failureRecord(CallSpec spec, Throwable failure, long startedAt, LlmCallContext context) {
        return baseRecord(spec, startedAt, context)
            .status(CallStatus.ERROR)
            .errorClass(failure.getClass().getSimpleName())
            .errorCode(errorCodeOf(failure))
            .build();
    }

    private LlmCallRecord.LlmCallRecordBuilder baseRecord(CallSpec spec, long startedAt, LlmCallContext context) {
        return LlmCallRecord.builder()
            .callKind(spec.kind())
            .requestedModel(spec.requestedModel())
            .latencyMs(elapsedMillis(startedAt))
            .streamed(spec.streamed())
            .systemPrompt(spec.systemPrompt())
            .conversationHistory(spec.conversationHistory())
            .userMessage(spec.userMessage())
            .imageCount(spec.imageCount())
            .imageBytesTotal(spec.imageBytesTotal())
            .imageMime(spec.imageMime())
            .context(context);
    }

    /**
     * <b>Where the volatile half goes, and why (mezo-ozri.5).</b> Spring AI lays a request out as
     * {@code [system] + messages + [user]}, so appending the turn context to the message list puts it
     * after the history and immediately before the user's turn — BEHIND the provider's cacheable
     * prefix rather than inside it. OpenAI renders that prefix as instructions → tool definitions →
     * conversation (verified 2026-09-07 against the prompt-caching guide), so while the volatile
     * blocks lived in the leading system message they changed the prefix on every single turn and
     * re-billed all 46 tool schemas at the full input rate.
     */
    private ChatClient.ChatClientRequestSpec request(String systemPrompt, String turnContext,
                                                     List<Turn> history,
                                                     String userMessage, List<ToolCallback> tools,
                                                     Map<String, Object> toolContext, String model,
                                                     ModelTier tier,
                                                     LlmRoundUsage tally) {
        List<Message> messages = new ArrayList<>(toMessages(history));
        boolean hasContext = turnContext != null && !turnContext.isBlank();
        // FULLY QUALIFIED: this file already imports the app's own SystemMessage (the error envelope) — two
        // unrelated types, one simple name.
        if (hasContext && history.isEmpty()) {
            // mezo-renhu: no history — the context closes the leading system block, a reusable cache boundary
            messages.add(new org.springframework.ai.chat.messages.SystemMessage(turnContext));
        }
        messages.add(userMessage(userMessage));
        if (hasContext && !history.isEmpty()) {
            // mezo-r36n9.391: with history the volatile half goes AFTER the user's message. GPT-5.6 writes the
            // cache at the end of the last user message, so this request's [system + history + question] is
            // exactly the prefix of the next question's request — the whole conversation reads from cache.
            // Before, the context sat between history and question and the history never matched.
            messages.add(new org.springframework.ai.chat.messages.SystemMessage(turnContext));
        }
        ChatClient.ChatClientRequestSpec spec = chatClient.prompt()
            .options(optionsFor(model, tier, !tools.isEmpty()))
            .system(systemPrompt)
            .messages(messages)
            .advisors(a -> a.param(LlmRoundUsage.CONTEXT_KEY, tally));
        if (!tools.isEmpty()) {
            // tools(Object...) is the unified 2.0 registration API (toolCallbacks(..) is deprecated)
            spec = spec.tools((Object[]) tools.toArray(ToolCallback[]::new)).toolContext(toolContext);
        }
        return spec;
    }

    /** The user's turn: its text plus the photos and the newest file of the conversation riding it. */
    private static UserMessage userMessage(String userMessage) {
        // mezo-r36n9.313: the photos sent with this turn's question ride its user message
        List<InlineImage> turnPhotos = TurnImages.current().imagesFor(userMessage);
        // mezo-r36n9.314: the conversation's newest file rides every answering call (PDF part or text)
        TurnImages.TurnDocument document = TurnImages.current().documentFor(userMessage);
        String text = turnPhotos.isEmpty() ? userMessage : TurnImages.instruction(turnPhotos.size()) + userMessage;
        List<Media> media = new ArrayList<>();
        if (document != null && document.pdf() != null) {
            media.add(Media.builder()
                .mimeType(MimeTypeUtils.parseMimeType("application/pdf"))
                .data(new ByteArrayResource(document.pdf()))
                .name(document.name())
                .build());
        }
        for (InlineImage img : turnPhotos) {
            media.add(Media.builder()
                .mimeType(MimeTypeUtils.parseMimeType(img.mimeType()))
                .data(new ByteArrayResource(img.bytes()))
                .build());
        }
        return UserMessage.builder().text(document == null ? text : document.prefix() + text).media(media).build();
    }

    /** A port provider-független Turn-jei -> spring-ai üzenetek. Üres history -> üres lista. */
    private static List<Message> toMessages(List<Turn> history) {
        return history.stream()
            .map(turn -> turn.role() == Role.USER
                ? (Message) new UserMessage(turn.content())
                : new AssistantMessage(turn.content()))
            .toList();
    }

    /** An app-level failure carries its SystemMessage code; a provider/transport failure has none. */
    private static String errorCodeOf(Throwable failure) {
        if (failure instanceof SystemRuntimeErrorException system && !system.getMessages().isEmpty()) {
            SystemMessage first = system.getMessages().get(0);
            return first != null ? first.getCode() : null;
        }
        return null;
    }

    protected String textOf(ChatResponse response) {
        if (response == null) {
            return null;
        }
        Generation generation = response.getResult();
        return generation == null || generation.getOutput() == null ? null : generation.getOutput().getText();
    }

    private static long elapsedMillis(long startedAtNanos) {
        return (System.nanoTime() - startedAtNanos) / 1_000_000L;
    }

    private static long totalBytes(List<InlineImage> images) {
        return images.stream().mapToLong(img -> img.bytes() == null ? 0L : img.bytes().length).sum();
    }

    private static String firstMimeType(List<InlineImage> images) {
        return images.isEmpty() ? null : images.get(0).mimeType();
    }

    /**
     * Everything about a call that is known BEFORE it runs — kept as one value so each path states
     * its identity once and the record builders stay uniform across success, failure and stream.
     */
    private record CallSpec(CallKind kind, String requestedModel, String systemPrompt, String userMessage,
                            String conversationHistory, Integer imageCount, Long imageBytesTotal,
                            String imageMime, boolean streamed) {

        static CallSpec of(CallKind kind, String requestedModel, String systemPrompt, String userMessage) {
            return new CallSpec(kind, requestedModel, systemPrompt, userMessage, null, null, null, null, false);
        }
    }
}
