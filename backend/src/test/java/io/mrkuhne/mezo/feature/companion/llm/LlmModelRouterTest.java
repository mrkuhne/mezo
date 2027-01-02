package io.mrkuhne.mezo.feature.companion.llm;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.config.CompanionProperties.Llm.Tier;
import io.mrkuhne.mezo.feature.companion.config.LlmProvider;
import io.mrkuhne.mezo.feature.companion.config.ModelTier;
import io.mrkuhne.mezo.feature.llmlog.context.CallLabels;
import io.mrkuhne.mezo.feature.llmlog.context.LlmBudgetGate;
import io.mrkuhne.mezo.feature.llmlog.context.LlmBudgetLevel;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.llmlog.entity.CallKind;
import java.util.Map;
import org.junit.jupiter.api.Test;

/**
 * The routing table's whole contract (mezo-ozri.4). Pure unit: the router never calls a provider,
 * it answers "which model id" from config plus the ambient feature slug.
 */
class LlmModelRouterTest {

    private final LlmCallContextHolder contextHolder = new LlmCallContextHolder();

    @Test
    void testModelFor_shouldReturnTheTierDefault_whenNothingIsOverridden() {
        LlmModelRouter router = router(tier(Map.of(), Map.of()));

        assertThat(router.modelFor(LlmProvider.OPENAI, ModelTier.CHEAP, CallKind.CHAT)).isEqualTo("luna");
        assertThat(router.modelFor(LlmProvider.OPENAI, ModelTier.SMART, CallKind.SMART)).isEqualTo("terra");
    }

    @Test
    void testModelFor_shouldUseTheFeatureOverride_whenTheAmbientFeatureMatches() {
        LlmModelRouter router = router(tier(Map.of("companion_weekly_review", "terra"), Map.of()));

        String model = contextHolder.runWith(CallLabels.label("companion_weekly_review", null, null, null),
            () -> router.modelFor(LlmProvider.OPENAI, ModelTier.CHEAP, CallKind.CHAT));

        assertThat(model).isEqualTo("terra");
    }

    @Test
    void testModelFor_shouldFallBackToTheTierDefault_whenTheFeatureIsUnknownOrUntagged() {
        LlmModelRouter router = router(tier(Map.of("companion_weekly_review", "terra"), Map.of()));

        assertThat(router.modelFor(LlmProvider.OPENAI, ModelTier.CHEAP, CallKind.CHAT)).isEqualTo("luna");
        assertThat(contextHolder.runWith(CallLabels.label("fuel_meal_ai", null, null, null),
            () -> router.modelFor(LlmProvider.OPENAI, ModelTier.CHEAP, CallKind.CHAT))).isEqualTo("luna");
    }

    @Test
    void testModelFor_shouldLetTheCallKindWin_whenBothOverridesMatch() {
        // A call-kind entry states a capability the model must HAVE; a feature entry states a
        // preference. Capability beats preference, or a feature override could send a vision turn
        // to a text-only model.
        LlmModelRouter router = router(tier(Map.of("companion_chat", "terra"), Map.of(CallKind.VISION, "luna-vision")));

        String model = contextHolder.runWith(CallLabels.label("companion_chat", null, null, null),
            () -> router.modelFor(LlmProvider.OPENAI, ModelTier.CHEAP, CallKind.VISION));

        assertThat(model).isEqualTo("luna-vision");
    }

    @Test
    void testModelFor_shouldNeverCrossProviders_soAGeminiCallCannotAskForAGptModel() {
        LlmModelRouter router = router(tier(Map.of("companion_chat", "terra"), Map.of()));

        String model = contextHolder.runWith(CallLabels.label("companion_chat", null, null, null),
            () -> router.modelFor(LlmProvider.GEMINI, ModelTier.CHEAP, CallKind.CHAT));

        assertThat(model).isEqualTo("flash");
    }

    @Test
    void testModelFor_shouldIgnoreABlankOverride_becauseConfigMayNeverFailACall() {
        LlmModelRouter router = router(tier(Map.of("companion_chat", "  "), Map.of()));

        String model = contextHolder.runWith(CallLabels.label("companion_chat", null, null, null),
            () -> router.modelFor(LlmProvider.OPENAI, ModelTier.CHEAP, CallKind.CHAT));

        assertThat(model).isEqualTo("luna");
    }

    @Test
    void testReasoningEffortFor_shouldReturnThePerTierValue_orNullWhenUnset() {
        LlmModelRouter router = router(tier(Map.of(), Map.of()));

        assertThat(router.reasoningEffortFor(LlmProvider.OPENAI, ModelTier.CHEAP)).isEqualTo("low");
        assertThat(router.reasoningEffortFor(LlmProvider.OPENAI, ModelTier.SMART)).isEqualTo("medium");
        assertThat(router.reasoningEffortFor(LlmProvider.GEMINI, ModelTier.CHEAP)).isNull();
    }

    @Test
    void testReasoningEffortFor_shouldUseTheFeatureOverride_onlyForThatFeature() {
        LlmModelRouter router = router(new Tier("luna", "terra", null, Map.of(), Map.of(),
            new Tier.ReasoningEffort("high", "high", Map.of("recipe_breakdown", "low", "blank_one", " ")), null));

        assertThat(effortFor(router, "recipe_breakdown")).isEqualTo("low");
        assertThat(effortFor(router, "meal_coach")).isEqualTo("high");
        assertThat(effortFor(router, "blank_one")).isEqualTo("high");
        assertThat(router.reasoningEffortFor(LlmProvider.OPENAI, ModelTier.CHEAP)).isEqualTo("high");
    }

    @Test
    void testReasoningEffortFor_shouldPreferTheOperationKey_overTheBareFeature() {
        LlmModelRouter router = router(new Tier("luna", "terra", null, Map.of(), Map.of(),
            new Tier.ReasoningEffort("high", "high",
                Map.of("companion_chat/follow_ups", "low", "character", "medium", "character/propose", "none",
                    "day_review/narrate", " ")), null));

        assertThat(effortFor(router, "companion_chat", "follow_ups")).isEqualTo("low");
        assertThat(effortFor(router, "companion_chat", "stream")).isEqualTo("high");
        assertThat(effortFor(router, "companion_chat", null)).isEqualTo("high");
        assertThat(effortFor(router, "character", "propose")).isEqualTo("none");
        assertThat(effortFor(router, "character", "skeptic")).isEqualTo("medium");
        assertThat(effortFor(router, "day_review", "narrate")).isEqualTo("high");
    }

    // mezo-r36n9.534: the per-function instruction map
    @Test
    void featureStyleFor_shouldPreferTheOperation_whenBothAreSet() {
        LlmModelRouter router = styledRouter(Map.of("day_review", "whole feature", "day_review/narrate", " one call "));

        assertThat(styleFor(router, "day_review", "narrate")).isEqualTo("one call");
    }

    @Test
    void featureStyleFor_shouldFallBackToTheFeature() {
        LlmModelRouter router = styledRouter(
            Map.of("day_review", "whole feature", "day_review/narrate", "  ", "day_review/verdict", "one call"));

        assertThat(styleFor(router, "day_review", "narrate")).isEqualTo("whole feature");
        assertThat(styleFor(router, "day_review", "other")).isEqualTo("whole feature");
        assertThat(styleFor(router, "day_review", null)).isEqualTo("whole feature");
    }

    @Test
    void featureStyleFor_shouldBeEmpty_whenNothingIsSetOrThereIsNoContext() {
        LlmModelRouter router = styledRouter(Map.of("day_review", "whole feature", "blank_one", "  "));

        assertThat(styleFor(router, "meal_coach", "verdict")).isEmpty();
        assertThat(styleFor(router, "blank_one", null)).isEmpty();
        assertThat(router.featureStyleFor(LlmProvider.CLAUDE)).isEmpty();
        // the map belongs to one provider: the same feature asked of another one carries nothing
        assertThat(contextHolder.runWith(CallLabels.label("day_review", null, null, null),
            () -> router.featureStyleFor(LlmProvider.OPENAI))).isEmpty();
    }

    private String styleFor(LlmModelRouter router, String feature, String operation) {
        return contextHolder.runWith(CallLabels.label(feature, operation, null, null),
            () -> router.featureStyleFor(LlmProvider.CLAUDE));
    }

    private LlmModelRouter styledRouter(Map<String, String> claudeStyles) {
        Tier claude = new Tier("haiku", "sonnet", null, Map.of(), Map.of(), null, null, null, null, claudeStyles);
        return new LlmModelRouter(gemini(), tier(Map.of(), Map.of()), claude, contextHolder);
    }

    // mezo-r36n9.573
    @Test
    void testSecondLookModelFor_shouldPreferTheOperation_andStopWhenTheBudgetIsTight() {
        Tier claude = new Tier("haiku", "sonnet", null, Map.of(), Map.of(), null, null, null, null, Map.of(),
            Map.of("day_review", "opus", "day_review/narrate", "checker", "meal_coach", " "));
        LlmModelRouter router = new LlmModelRouter(gemini(), tier(Map.of(), Map.of()), claude, contextHolder);

        assertThat(checkerFor(router, contextHolder, "day_review", "narrate")).isEqualTo("checker");
        assertThat(checkerFor(router, contextHolder, "day_review", null)).isEqualTo("opus");
        assertThat(checkerFor(router, contextHolder, "meal_coach", "verdict")).isNull();
        assertThat(contextHolder.runWith(CallLabels.label("day_review", "narrate", null, null),
            () -> router.secondLookModelFor(LlmProvider.OPENAI))).isNull();

        LlmCallContextHolder tight = holderAt(LlmBudgetLevel.DEGRADED);
        LlmModelRouter degraded = new LlmModelRouter(gemini(), tier(Map.of(), Map.of()), claude, tight);
        assertThat(checkerFor(degraded, tight, "day_review", "narrate")).isNull();
    }

    private static String checkerFor(LlmModelRouter router, LlmCallContextHolder holder, String feature, String op) {
        return holder.runWith(CallLabels.label(feature, op, null, null),
            () -> router.secondLookModelFor(LlmProvider.CLAUDE));
    }

    private String effortFor(LlmModelRouter router, String feature, String operation) {
        return contextHolder.runWith(CallLabels.label(feature, operation, null, null),
            () -> router.reasoningEffortFor(LlmProvider.OPENAI, ModelTier.CHEAP));
    }

    private String effortFor(LlmModelRouter router, String feature) {
        return contextHolder.runWith(CallLabels.label(feature, null, null, null),
            () -> router.reasoningEffortFor(LlmProvider.OPENAI, ModelTier.CHEAP));
    }

    private LlmModelRouter router(Tier openai) {
        return new LlmModelRouter(gemini(), openai, contextHolder);
    }

    private static Tier gemini() {
        return new Tier("flash", "pro", null, Map.of(), Map.of(), new Tier.ReasoningEffort(null, null, null), null);
    }

    private static Tier tier(Map<String, String> featureModels, Map<CallKind, String> callKindModels) {
        return tier(null, featureModels, callKindModels);
    }

    private static Tier tier(String degradeModel, Map<String, String> featureModels,
                             Map<CallKind, String> callKindModels) {
        return new Tier("luna", "terra", degradeModel, featureModels, callKindModels,
            new Tier.ReasoningEffort("low", "medium", null), null);
    }

    /** A holder whose gate reports one fixed level — the router only ever reads the bound level. */
    private static LlmCallContextHolder holderAt(LlmBudgetLevel level) {
        return new LlmCallContextHolder(new LlmBudgetGate() {
            @Override
            public LlmBudgetLevel levelFor(String feature) {
                return level;
            }
        });
    }

    /**
     * The 70% step (mezo-ozri.6): a degraded call drops onto the provider's cheap tier even when it
     * asked for the smart one. Same price per token, an order of magnitude fewer dollars.
     */
    @Test
    void testModelFor_shouldFallToTheCheapTier_whenTheBudgetIsDegraded() {
        LlmCallContextHolder degraded = holderAt(LlmBudgetLevel.DEGRADED);
        LlmModelRouter router = new LlmModelRouter(gemini(), tier(Map.of(), Map.of()), degraded);

        String model = degraded.runWith(CallLabels.label("companion_weekly_review", null, null, null),
            () -> router.modelFor(LlmProvider.OPENAI, ModelTier.SMART, CallKind.SMART));

        assertThat(model).isEqualTo("luna");
    }

    /**
     * A feature override states a PREFERENCE and is dropped under budget pressure — honouring it
     * would let one yml line turn the degrade step into a no-op. A call-kind override states a
     * CAPABILITY and survives: dropping the vision model on a degraded turn breaks the turn, it does
     * not save money.
     */
    @Test
    void testModelFor_shouldDropFeatureOverridesButKeepCallKindOnes_whenDegraded() {
        LlmCallContextHolder degraded = holderAt(LlmBudgetLevel.DEGRADED);
        LlmModelRouter router = new LlmModelRouter(gemini(),
            tier(Map.of("companion_chat", "terra"), Map.of(CallKind.VISION, "luna-vision")), degraded);
        LlmCallContext chat = CallLabels.label("companion_chat", null, null, null);

        assertThat(degraded.runWith(chat,
            () -> router.modelFor(LlmProvider.OPENAI, ModelTier.CHEAP, CallKind.CHAT))).isEqualTo("luna");
        assertThat(degraded.runWith(chat,
            () -> router.modelFor(LlmProvider.OPENAI, ModelTier.CHEAP, CallKind.VISION))).isEqualTo("luna-vision");
    }

    /** An explicit degrade-model beats the cheap-tier default — provider-scoped, per spec §7. */
    @Test
    void testModelFor_shouldUseTheDegradeModel_whenOneIsConfigured() {
        LlmCallContextHolder degraded = holderAt(LlmBudgetLevel.DEGRADED);
        LlmModelRouter router = new LlmModelRouter(gemini(),
            tier("luna-mini", Map.of(), Map.of()), degraded);

        assertThat(degraded.runWith(CallLabels.label("companion_chat", null, null, null),
            () -> router.modelFor(LlmProvider.OPENAI, ModelTier.SMART, CallKind.SMART))).isEqualTo("luna-mini");
    }

    /** Below the threshold nothing changes — the smart tier still answers a smart-tier call. */
    @Test
    void testModelFor_shouldLeaveRoutingAlone_whenTheBudgetIsOk() {
        LlmCallContextHolder ok = holderAt(LlmBudgetLevel.OK);
        LlmModelRouter router = new LlmModelRouter(gemini(),
            tier("luna-mini", Map.of(), Map.of()), ok);

        assertThat(ok.runWith(CallLabels.label("companion_chat", null, null, null),
            () -> router.modelFor(LlmProvider.OPENAI, ModelTier.SMART, CallKind.SMART))).isEqualTo("terra");
    }

    // mezo-r36n9.18: the chat's answer mode
    @Test
    void testAnswerMode_shouldUseCheapModelAndLowEffort_whenFast() {
        LlmModelRouter router = router(tier(Map.of(), Map.of()));

        assertThat(AnswerMode.FAST.bind(() -> router.modelFor(LlmProvider.OPENAI, ModelTier.SMART, CallKind.SMART)))
            .isEqualTo("luna");
        assertThat(AnswerMode.FAST.bind(() -> router.reasoningEffortFor(LlmProvider.OPENAI, ModelTier.SMART)))
            .isEqualTo("low");
    }

    @Test
    void testAnswerMode_shouldLiftOnlySmartEffort_whenThinking() {
        LlmModelRouter router = router(tier(Map.of(), Map.of()));

        assertThat(AnswerMode.THINKING.bind(() -> router.modelFor(LlmProvider.OPENAI, ModelTier.SMART, CallKind.SMART)))
            .isEqualTo("terra");
        assertThat(AnswerMode.THINKING.bind(() -> router.reasoningEffortFor(LlmProvider.OPENAI, ModelTier.SMART)))
            .isEqualTo("xhigh");
        assertThat(router.modelFor(LlmProvider.OPENAI, ModelTier.SMART, CallKind.SMART)).isEqualTo("terra");
        assertThat(AnswerMode.current()).isEqualTo(AnswerMode.ADAPTIVE);
    }
}
