package io.mrkuhne.mezo.feature.companion.llm;

import java.time.Duration;
import java.util.Map;
import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.config.LlmProvider;
import io.mrkuhne.mezo.feature.companion.config.ModelTier;
import io.mrkuhne.mezo.feature.llmlog.context.LlmBudgetLevel;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.llmlog.entity.CallKind;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;

/**
 * Which model id serves THIS call (mezo-ozri.4, spec §R1). Until this bean existed the answer was
 * frozen at wiring time — {@code SpringAiCompanionLlm} built one ChatClient per tier — so moving a
 * single feature onto a different model meant a code change and a deploy.
 *
 * <p>It needs no new plumbing at any call site: the feature slug is already ambient in
 * {@link LlmCallContextHolder} (the first constructor argument of all 56 tagged calls) and the
 * {@link CallKind} is already computed on the adapter's method heads. The router reads the slug
 * itself, so no adapter has to remember to pass it.
 *
 * <p><b>Precedence:</b> call-kind override, then — since mezo-ozri.6 — the budget degrade target,
 * then fast mode, operation override, feature override and the tier default. A kind
 * states a capability the model must HAVE (an audio route, an image input); a feature only states a
 * preference, so capability wins — otherwise "run this feature on the text model" would silently
 * break that feature's vision turn. Anything unmatched, unknown or blank falls through to the tier
 * default: configuration may never be the reason a user's call fails.
 *
 * <p><b>Provider-scoped by construction.</b> Overrides live inside a provider's own config block, so
 * a Gemini call can never resolve a GPT id — which matters because {@code OpenAiCompanionLlm}
 * delegates audio and vision to the Gemini adapter (spec §A1).
 */
@Component
public class LlmModelRouter {

    private final CompanionProperties.Llm.Tier gemini;
    private final CompanionProperties.Llm.Tier openai;
    private final CompanionProperties.Llm.Tier claude;
    private final LlmCallContextHolder llmCallContextHolder;

    /** {@code @Autowired} because the second constructor — the one the unit tests build tables with
     *  — makes the choice ambiguous otherwise. */
    @Autowired
    public LlmModelRouter(CompanionProperties companionProperties, LlmCallContextHolder llmCallContextHolder) {
        this(companionProperties.llm().gemini(), companionProperties.llm().openai(),
            companionProperties.llm().claude(), llmCallContextHolder);
    }

    LlmModelRouter(CompanionProperties.Llm.Tier gemini, CompanionProperties.Llm.Tier openai,
                   LlmCallContextHolder llmCallContextHolder) {
        this(gemini, openai, openai, llmCallContextHolder);
    }

    LlmModelRouter(CompanionProperties.Llm.Tier gemini, CompanionProperties.Llm.Tier openai,
                   CompanionProperties.Llm.Tier claude, LlmCallContextHolder llmCallContextHolder) {
        this.gemini = gemini;
        this.openai = openai;
        this.claude = claude;
        this.llmCallContextHolder = llmCallContextHolder;
    }

    /** Never null and never blank: the tier default is the floor. */
    public String modelFor(LlmProvider provider, ModelTier tier, CallKind kind) {
        CompanionProperties.Llm.Tier config = configOf(provider);
        String byKind = config.callKindModels().get(kind);
        if (StringUtils.hasText(byKind)) {
            return byKind.trim();
        }
        // mezo-ozri.6: past the degrade threshold the cheap tier is the ONLY answer. Feature
        // overrides are skipped deliberately — a feature entry is a preference, and honouring one
        // here would let a single yml line turn the degrade step into a no-op. The call-kind branch
        // above still wins, because that one states a capability the model must HAVE.
        if (llmCallContextHolder.budgetLevel().atLeast(LlmBudgetLevel.DEGRADED)) {
            return StringUtils.hasText(config.degradeModel())
                ? config.degradeModel().trim() : config.chatModel();
        }
        // mezo-r36n9.18: the chat's fast mode answers on the cheap tier whatever the call site asked for
        if (AnswerMode.current() == AnswerMode.FAST) {
            return config.chatModel();
        }
        LlmCallContext context = llmCallContextHolder.get();
        if (context.operation() != null) {
            String byOperation = config.featureModels().get(context.feature() + "/" + context.operation());
            if (StringUtils.hasText(byOperation)) {
                return byOperation.trim();
            }
        }
        String byFeature = config.featureModels().get(context.feature());
        if (StringUtils.hasText(byFeature)) {
            return byFeature.trim();
        }
        return tier == ModelTier.SMART ? config.smartModel() : config.chatModel();
    }

    /** {@code null} = send no reasoning effort at all, leaving the provider's own default in place. */
    public String reasoningEffortFor(LlmProvider provider, ModelTier tier) {
        CompanionProperties.Llm.Tier.ReasoningEffort effort = configOf(provider).reasoningEffort();
        // mezo-r36n9.18: the chat's answer mode states the level outright (thinking only lifts the smart tier)
        AnswerMode mode = AnswerMode.current();
        if (mode == AnswerMode.FAST) {
            return "low";
        }
        if (mode == AnswerMode.THINKING && tier == ModelTier.SMART) {
            return "xhigh";
        }
        // A feature may state its own level (mezo-r36n9.225); blank or unmatched = the tier's.
        // mezo-r36n9.486: a "feature/operation" key wins over the bare feature, so one short call of a
        // feature (the chat's follow-ups) can think less without touching its siblings (the chat answer).
        LlmCallContext context = llmCallContextHolder.get();
        if (context.operation() != null) {
            String byOperation = effort.features().get(context.feature() + "/" + context.operation());
            if (StringUtils.hasText(byOperation)) {
                return byOperation.trim();
            }
        }
        String byFeature = effort.features().get(context.feature());
        if (StringUtils.hasText(byFeature)) {
            return byFeature.trim();
        }
        String value = tier == ModelTier.SMART ? effort.smart() : effort.chat();
        return StringUtils.hasText(value) ? value.trim() : null;
    }

    /**
     * This provider's extra instructions for the AI function making the call (mezo-r36n9.534):
     * {@code feature/operation} first, then {@code feature}, else {@code ""} — a blank value counts as unset.
     * Read on the caller's thread like every other routing answer. Neither the budget level nor the answer mode
     * drops it: those pick a cheaper model, and the function's rules hold on whichever model answers.
     */
    public String featureStyleFor(LlmProvider provider) {
        Map<String, String> styles = configOf(provider).featureStyles();
        if (styles.isEmpty()) {
            // nothing set: no lookup at all, so an empty map changes nothing whatever the call context holds
            return "";
        }
        LlmCallContext context = llmCallContextHolder.get();
        if (context.operation() != null) {
            String byOperation = styles.get(context.feature() + "/" + context.operation());
            if (StringUtils.hasText(byOperation)) {
                return byOperation.strip();
            }
        }
        String byFeature = styles.get(context.feature());
        return StringUtils.hasText(byFeature) ? byFeature.strip() : "";
    }

    /**
     * The model that reads the calling function's finished text once more against its input (mezo-r36n9.573);
     * {@code null} = no second look. Skipped too once the budget is tight: it improves an answer that already exists.
     */
    public String secondLookModelFor(LlmProvider provider) {
        Map<String, String> listed = configOf(provider).secondLook();
        if (listed.isEmpty() || llmCallContextHolder.budgetLevel().atLeast(LlmBudgetLevel.DEGRADED)) {
            return null;
        }
        LlmCallContext context = llmCallContextHolder.get();
        String model = context.operation() == null ? null : listed.get(context.feature() + "/" + context.operation());
        if (!StringUtils.hasText(model)) {
            model = listed.get(context.feature());
        }
        return StringUtils.hasText(model) ? model.trim() : null;
    }

    /** How long one attempt of this feature's call may take; {@code null} = the client's own default. */
    public Duration requestTimeoutFor(LlmProvider provider) {
        String feature = llmCallContextHolder.get().feature();
        return feature == null ? null : configOf(provider).requestTimeouts().get(feature);
    }

    private CompanionProperties.Llm.Tier configOf(LlmProvider provider) {
        return switch (provider) {
            case GEMINI -> gemini;
            case OPENAI -> openai;
            case CLAUDE -> claude;
        };
    }
}
