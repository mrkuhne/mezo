package io.mrkuhne.mezo.feature.llmlog.context;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.ConversationResponse;
import io.mrkuhne.mezo.api.dto.CreateConversationRequest;
import io.mrkuhne.mezo.api.dto.CreateConversationRequestContext;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryCandidate;
import io.mrkuhne.mezo.feature.companion.memory.dto.ScoreBreakdown;
import io.mrkuhne.mezo.feature.companion.memory.service.LlmMemoryReranker;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryCandidateFusion.FusedCandidate;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryQueryEmbedder;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryQueryRewriter;
import io.mrkuhne.mezo.feature.companion.service.ConversationService;
import io.mrkuhne.mezo.feature.companion.tools.CompanionToolRegistry;
import io.mrkuhne.mezo.feature.companion.tools.ToolCallAudit;
import io.mrkuhne.mezo.feature.companion.tools.ToolContexts;
import io.mrkuhne.mezo.feature.meal.entity.MealEntity;
import io.mrkuhne.mezo.feature.meal.repository.MealRepository;
import io.mrkuhne.mezo.feature.meal.service.MealCoachService;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEntity;
import io.mrkuhne.mezo.feature.proactive.service.CompanionMessageGenerator;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.DailySummaryPopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.ai.tool.ToolCallback;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.test.context.ActiveProfiles;
import reactor.core.publisher.Flux;

/**
 * Caller-side tagging (mezo-2zyu, task 6): every LLM entry point wraps its port call in
 * {@link LlmCallContextHolder#runWith}, so the ambient {@link LlmCallContext} the adapter reads at
 * call time carries the feature/operation/entity attribution instead of {@link LlmCallContext#UNBOUND}.
 *
 * <p>The assertion is made where it belongs — at the {@link CompanionLlm} port, on the SAME thread
 * and the SAME instant the real {@code GeminiCompanionLlm} reads the holder. A {@code @Primary}
 * capturing double stands in for the adapter; an end-to-end "one llm_log_history row" assertion is
 * impossible here because {@code FakeCompanionLlm} (profile {@code companion-fake}) never reaches
 * the recorder — only the real Gemini adapter does. The record → row mapping is covered by
 * {@code LlmLogWriterIT}.
 *
 * <p>Two representative sites are proven: one WITH an entity id ({@link MealCoachService}) and one
 * feature-only ({@link CompanionMessageGenerator}). Every other tagged site applies the identical
 * mechanical wrapper.
 */
@ActiveProfiles("companion-fake")
@Import(LlmCallContextTaggingIT.CapturingLlmConfiguration.class)
class LlmCallContextTaggingIT extends AbstractIntegrationTest {

    /**
     * Stands in for the terminal adapter: reads the holder DURING the call, exactly where
     * {@code GeminiCompanionLlm} does.
     */
    static class CapturingCompanionLlm implements CompanionLlm {

        private final LlmCallContextHolder contextHolder;
        private LlmCallContext captured;
        private String answer = "Rendben, marad a tempó.";

        CapturingCompanionLlm(LlmCallContextHolder contextHolder) {
            this.contextHolder = contextHolder;
        }

        LlmCallContext captured() {
            return captured;
        }

        void answerWith(String answer) {
            this.answer = answer;
        }

        void reset() {
            this.captured = null;
        }

        @Override
        public String complete(String systemPrompt, List<CompanionLlm.Turn> history, String userMessage,
            List<ToolCallback> tools, Map<String, Object> toolContext) {
            captured = contextHolder.get();
            return answer;
        }

        @Override
        public Flux<String> stream(String systemPrompt, List<CompanionLlm.Turn> history, String userMessage,
            List<ToolCallback> tools, Map<String, Object> toolContext) {
            captured = contextHolder.get();
            return Flux.just(answer);
        }

        @Override
        public String complete(String systemPrompt, String userMessage, List<InlineImage> images) {
            captured = contextHolder.get();
            return answer;
        }

        @Override
        public String complete(String systemPrompt, String userMessage, InlineAudio audio) {
            captured = contextHolder.get();
            return answer;
        }
    }


    /**
     * mezo-1qfzu: the embed-side twin of {@link CapturingCompanionLlm} — reads the holder DURING
     * the call, exactly where {@code GeminiEmbeddingAdapter} does.
     */
    static class CapturingEmbeddingPort implements EmbeddingPort {

        private final LlmCallContextHolder contextHolder;
        private LlmCallContext captured;

        CapturingEmbeddingPort(LlmCallContextHolder contextHolder) {
            this.contextHolder = contextHolder;
        }

        LlmCallContext captured() {
            return captured;
        }

        void reset() {
            this.captured = null;
        }

        @Override
        public List<float[]> embedDocuments(List<String> texts) {
            captured = contextHolder.get();
            return texts.stream().map(text -> unitVector()).toList();
        }

        @Override
        public float[] embedQuery(String text) {
            captured = contextHolder.get();
            return unitVector();
        }

        private static float[] unitVector() {
            float[] vector = new float[EmbeddingPort.DIMENSIONS];
            vector[0] = 1f;
            return vector;
        }
    }

    @TestConfiguration
    static class CapturingLlmConfiguration {

        @Bean
        @Primary
        CapturingCompanionLlm capturingCompanionLlm(LlmCallContextHolder contextHolder) {
            return new CapturingCompanionLlm(contextHolder);
        }

        @Bean
        @Primary
        CapturingEmbeddingPort capturingEmbeddingPort(LlmCallContextHolder contextHolder) {
            return new CapturingEmbeddingPort(contextHolder);
        }
    }

    @Autowired private CapturingCompanionLlm capturingCompanionLlm;
    @Autowired private MealCoachService mealCoachService;
    @Autowired private CompanionMessageGenerator companionMessageGenerator;
    @Autowired private MealPopulator mealPopulator;
    @Autowired private PantryItemPopulator pantryItemPopulator;
    @Autowired private MealRepository mealRepository;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private OwnerProperties ownerProperties;
    @Autowired private UserPopulator userPopulator;
    @Autowired private DailySummaryPopulator dailySummaryPopulator;
    @Autowired private MemoryQueryRewriter memoryQueryRewriter;
    @Autowired private LlmMemoryReranker llmMemoryReranker;
    @Autowired private ConversationService conversationService;
    @Autowired private CapturingEmbeddingPort capturingEmbeddingPort;
    @Autowired private MemoryQueryEmbedder memoryQueryEmbedder;
    @Autowired private LlmCallContextHolder taggingContextHolder;
    @Autowired private CompanionToolRegistry toolRegistry;

    @BeforeEach
    void resetCapture() {
        capturingCompanionLlm.reset();
        capturingEmbeddingPort.reset();
    }

    @Test
    void testGenerateForMeal_shouldTagTheCallWithTheMealCoachContext_whenTheLlmIsCalled() {
        UUID owner = databasePopulator.populateUser(ownerProperties.ownerEmail());
        LocalDate today = LocalDate.now();
        PantryItemEntity item = pantryItemPopulator.createFood(owner, "Zabpehely", today.plusMonths(6));
        MealEntity meal = mealPopulator.createScoredMeal(owner, item, today, "Zabkása",
            today.atTime(6, 15).toInstant(ZoneOffset.UTC));
        capturingCompanionLlm.answerWith("""
            {"meals":[{"mealId":"%s","tagline":"Jó reggeli","summary":"Rendben indul a nap.",
            "improve":[]}]}""".formatted(meal.getId()));

        mealCoachService.generateForMeal(owner, meal.getId());

        LlmCallContext captured = capturingCompanionLlm.captured();
        assertThat(captured).isNotNull().isNotEqualTo(LlmCallContext.UNBOUND);
        assertThat(captured.feature()).isEqualTo("meal_coach");
        assertThat(captured.operation()).isEqualTo("verdict");
        assertThat(captured.entityKind()).isEqualTo("meal");
        assertThat(captured.entityId()).isEqualTo(meal.getId());
    }

    @Test
    void testGenerateWindow_shouldTagTheCallWithTheProactiveFeedFeature_whenNoEntityIsTheSubject() {
        UUID user = userPopulator.createUser("llm-tagging-heartbeat@test.local").getId();
        LocalDate day = LocalDate.now();
        dailySummaryPopulator.summary(user, day.minusDays(1), "Tegnapi nap összefoglaló.");
        capturingCompanionLlm.answerWith("Szép tempó, tartsd a vizet.");

        companionMessageGenerator.generateWindow(user, day, CompanionMessageEntity.KIND_MIDDAY);

        LlmCallContext captured = capturingCompanionLlm.captured();
        assertThat(captured).isNotNull().isNotEqualTo(LlmCallContext.UNBOUND);
        assertThat(captured.feature()).isEqualTo("proactive_feed");
        assertThat(captured.operation()).isEqualTo(CompanionMessageEntity.KIND_MIDDAY);
        assertThat(captured.entityKind()).isNull();
        assertThat(captured.entityId()).isNull();
    }

    @Test
    void testRewrite_shouldTagTheCallWithTheRecallContext_whenTheQueryIsRewritten() {
        capturingCompanionLlm.answerWith("Mennyit aludtam a héten?");

        memoryQueryRewriter.rewrite("és azelőtt?", List.of(
            new CompanionLlm.Turn(CompanionLlm.Role.USER, "Mennyit aludtam tegnap?")));

        LlmCallContext captured = capturingCompanionLlm.captured();
        assertThat(captured).isNotNull().isNotEqualTo(LlmCallContext.UNBOUND);
        assertThat(captured.feature()).isEqualTo("companion_recall");
        assertThat(captured.operation()).isEqualTo("query_rewrite");
        assertThat(captured.entityKind()).isNull();
        assertThat(captured.entityId()).isNull();
    }

    @Test
    void testRerank_shouldTagTheCallWithTheRecallContext_whenTheRerankRunsOnAPooledThread() {
        // The context holder is thread-bound and the reranker submits to applicationTaskExecutor:
        // this asserts the runWith sits INSIDE the submitted task, where the call actually happens.
        FusedCandidate first = fusedCandidate(UUID.randomUUID());
        FusedCandidate second = fusedCandidate(UUID.randomUUID());
        capturingCompanionLlm.answerWith(
            "[\"%s\",\"%s\"]".formatted(second.candidate().stableId(), first.candidate().stableId()));

        llmMemoryReranker.rerank(List.of(first, second));

        LlmCallContext captured = capturingCompanionLlm.captured();
        assertThat(captured).isNotNull().isNotEqualTo(LlmCallContext.UNBOUND);
        assertThat(captured.feature()).isEqualTo("companion_recall");
        assertThat(captured.operation()).isEqualTo("rerank");
    }

    /**
     * mezo-ozri.8: the server-generated opening turn is the third untagged call site the S1 sweep
     * found. It matters twice over — the row lands under {@code unknown} in every cost report, AND,
     * since mezo-ozri.6, it is the one chat call that never passes the per-user budget gate (the
     * gate lives inside {@code runWith}).
     */
    @Test
    void testOpeningTurn_shouldTagTheCallWithTheChatContext_whenTheServerSpeaksFirst() {
        UUID user = userPopulator.createUser("llm-tagging-opening@test.local").getId();
        capturingCompanionLlm.answerWith("Szia! Nézzük meg a tegnapi napodat.");

        ConversationResponse conversation = conversationService.create(user,
            CreateConversationRequest.builder()
                .context(CreateConversationRequestContext.builder()
                    .kind("day").date(LocalDate.now().minusDays(1)).build())
                .build());

        LlmCallContext captured = capturingCompanionLlm.captured();
        assertThat(captured).isNotNull().isNotEqualTo(LlmCallContext.UNBOUND);
        assertThat(captured.feature()).isEqualTo("companion_chat");
        assertThat(captured.operation()).isEqualTo("opening_turn");
        assertThat(captured.entityKind()).isEqualTo("conversation");
        assertThat(captured.entityId()).isEqualTo(conversation.getId());
    }

    private static FusedCandidate fusedCandidate(UUID stableId) {
        MemoryCandidate candidate = new MemoryCandidate("dense", "memory_item", stableId, stableId, stableId,
                "journal_entry", "Napló", "tartalom", LocalDate.of(2026, 9, 1), 0.9,
                false, false, 0.5, null, null);
        return new FusedCandidate(candidate, new ScoreBreakdown(0.5, 0, 0, 0, 0, 0, 0.5), Map.of("dense", 1));
    }

    /**
     * mezo-1qfzu: the query-embedding hop is a PAID provider call and must be attributable. It used
     * to land as {@link LlmCallContext#UNBOUND} — observed live on 2026-09-17, where the platform's own
     * embed logged {@code unknown}, so chat attribution got worse, not better.
     */
    @Test
    void testEmbed_shouldTagTheCallWithTheRecallContext_whenTheQueryIsEmbedded() {
        memoryQueryEmbedder.embed("Mennyit aludtam a héten?");

        LlmCallContext captured = capturingEmbeddingPort.captured();
        assertThat(captured).isNotNull().isNotEqualTo(LlmCallContext.UNBOUND);
        assertThat(captured.feature()).isEqualTo("companion_recall");
        assertThat(captured.operation()).isEqualTo("recall_embed");
    }

    @Test
    void testEmbedInBackground_shouldStayInTheRecallFeatureUnderItsOwnOperation() {
        memoryQueryEmbedder.embedInBackground("Mennyit aludtam a héten?");

        LlmCallContext captured = capturingEmbeddingPort.captured();
        assertThat(captured).isNotNull();
        assertThat(captured.feature()).isEqualTo("companion_recall");
        assertThat(captured.operation()).isEqualTo("recall_embed_background");
    }

    /**
     * The invariant {@code LlmMemoryQueryRewriter} already protects, now also for the embed: a chat
     * turn's ambient {@code companion_chat} is live on this thread, and inheriting it would move
     * every chat recall embed out of {@code companion_recall} and corrupt the shipped cost matrix.
     */
    @Test
    void testEmbed_shouldKeepTheRecallFeature_whenAChatTurnsAmbientContextIsLive() {
        taggingContextHolder.runWith(
                CallLabels.label("companion_chat", "answer", null, null),
                () -> memoryQueryEmbedder.embed("Mennyit aludtam a héten?"));

        LlmCallContext captured = capturingEmbeddingPort.captured();
        assertThat(captured).isNotNull();
        assertThat(captured.feature()).isEqualTo("companion_recall");
        assertThat(captured.operation()).isEqualTo("recall_embed");
    }

    /** mezo-r36n9.485.51: the same memory tools serve a conversation and a message Atlas writes; only in the first does
     *  someone wait for them. */
    @ParameterizedTest
    @CsvSource({"search_personal_memory, query", "find_similar_past_days, description"})
    void testMemoryTool_shouldEmbedInTheBackground_onlyWhileAtlasWritesAMessageOfItsOwn(String tool, String argument) {
        UUID owner = databasePopulator.populateUser(tool + "@test.local");
        ToolCallAudit audit = new ToolCallAudit(6, 12);
        Map<String, Object> asked = toolRegistry.toolContext(owner, audit);
        Map<String, Object> startedByAtlas = new HashMap<>(asked);
        startedByAtlas.put(ToolContexts.STARTED_BY_ATLAS, true);

        call(toolRegistry.feedCallbacks(audit), tool, argument, startedByAtlas);
        assertThat(capturingEmbeddingPort.captured().operation()).isEqualTo("recall_embed_background");

        capturingEmbeddingPort.reset();
        call(toolRegistry.conversationCallbacks(audit), tool, argument, asked);
        assertThat(capturingEmbeddingPort.captured().operation()).isEqualTo("recall_embed");
    }

    private static void call(List<ToolCallback> tools, String tool, String argument, Map<String, Object> context) {
        tools.stream().filter(t -> t.getToolDefinition().name().equals(tool)).findFirst().orElseThrow()
                .call("{\"" + argument + "\":\"Mi történt Boglárkával?\"}", new ToolContext(context));
    }
}
