package io.mrkuhne.mezo.feature.companion.eval;

import java.util.List;
import java.util.Map;
import java.util.Set;
import org.springframework.test.context.DynamicPropertyRegistry;

/**
 * One arm of the per-feature model comparison (mezo-r36n9.466): which OpenAI model, which reasoning effort, and which
 * eval features it runs. Selected with {@code -Dmezo.eval.arm=<id>}; one arm per JVM, because the model is wired
 * through Spring properties.
 *
 * <p>The trap this class exists for: production pins ten features to {@code gpt-5.6-luna} through
 * {@code mezo.companion.llm.openai.feature-models}, and {@code LlmModelRouter} resolves feature-models BEFORE the tier
 * models. An eval that only sets chat-model/smart-model therefore measures luna on those features in every arm.
 * {@link #register} overrides every key in {@link #PRODUCTION_FEATURE_MODEL_KEYS}, and {@code EvalArmTest} fails
 * when production grows a key this list does not know.
 */
public record EvalArm(String id, String model, String effort, Set<String> features) {

    public static final String ARM_PROPERTY = "mezo.eval.arm";

    /** Every eval feature id, in report order. {@code chat_deep}/{@code chat_actions} are eval names, not llm keys. */
    public static final List<String> ALL_FEATURES = List.of(
        "chat_deep", "chat_actions", "proactive_feed", "proactive_weekly_review", "proactive_memoir", "character",
        "companion_fact_merge", "companion_profile", "companion_hypothesis", "meal_draft");

    static final Set<String> BACKGROUND = Set.of(
        "proactive_feed", "proactive_weekly_review", "proactive_memoir", "character", "companion_fact_merge",
        "companion_profile", "companion_hypothesis");

    static final Set<String> PRODUCTION_FEATURE_MODEL_KEYS = Set.of(
        "character/integrate", "character/integrate-complex",
        "proactive_feed", "proactive_weekly_review", "proactive_memoir", "proactive_prediction", "proactive_challenge",
        "proactive_weekly", "character", "character_edition", "companion_fact_merge", "companion_profile",
        "companion_hypothesis");

    /** The production arm (mezo-r36n9.534): no model override, production's switches. See {@link EvalProductionArm}. */
    public static final String PRODUCTION_ARM = "PC";

    private static final Map<String, EvalArm> ARMS = Map.ofEntries(
        // model() is only the anchor for the API-key check and the provider; no model key is registered for this arm
        Map.entry(PRODUCTION_ARM, new EvalArm(PRODUCTION_ARM, "claude-sonnet-5-5", null, Set.copyOf(ALL_FEATURES))),
        Map.entry("L56", new EvalArm("L56", "gpt-5.6-luna", null, Set.copyOf(ALL_FEATURES))),
        Map.entry("L6", new EvalArm("L6", "gpt-6-luna", null, Set.copyOf(ALL_FEATURES))),
        Map.entry("T56", new EvalArm("T56", "gpt-5.6-terra", null, Set.copyOf(ALL_FEATURES))),
        Map.entry("T61", new EvalArm("T61", "gpt-6.1-terra", null, Set.copyOf(ALL_FEATURES))),
        Map.entry("L6-low", new EvalArm("L6-low", "gpt-6-luna", "low", BACKGROUND)),
        Map.entry("S62", new EvalArm("S62", "gpt-6.2-sol", null, Set.of("proactive_weekly_review", "companion_hypothesis"))),
        // Use the proposed production effort routing (medium chat, high smart, low on short operations),
        // so the comparison measures a deployable configuration rather than an artificial effort extreme.
        Map.entry("CH55", new EvalArm("CH55", "claude-haiku-5-5", null, Set.copyOf(ALL_FEATURES))),
        Map.entry("CS55", new EvalArm("CS55", "claude-sonnet-5-5", null, Set.copyOf(ALL_FEATURES))),
        Map.entry("CO55", new EvalArm("CO55", "claude-opus-5-5", null, Set.copyOf(ALL_FEATURES))));

    public static EvalArm of(String id) {
        EvalArm arm = ARMS.get(id);
        if (arm == null) {
            throw new IllegalArgumentException("Unknown eval arm '" + id + "' — one of " + ARMS.keySet());
        }
        return arm;
    }

    /** The arm named by {@link #ARM_PROPERTY}, or null when the property is absent (the IT is then disabled). */
    public static EvalArm fromSystemProperties() {
        String raw = System.getProperty(ARM_PROPERTY);
        if (raw == null || raw.isBlank()) {
            return null;
        }
        EvalArm arm = of(raw.trim());
        // mezo-r36n9.503: a tuning variant of an arm keeps its model and gets its own name and output folder
        String variant = System.getProperty("mezo.eval.variant");
        return variant == null || variant.isBlank() ? arm
            : new EvalArm(arm.id() + "-" + variant.trim(), arm.model(), arm.effort(), arm.features());
    }

    /** True for the production arm and its tuning variants ({@code PC-<variant>}). */
    public boolean production() {
        return id.equals(PRODUCTION_ARM) || id.startsWith(PRODUCTION_ARM + "-");
    }

    public boolean covers(String feature) {
        return features.contains(feature);
    }

    /** Real keys, OpenAI as provider, this model on both tiers and every production feature-models key, and the effort. */
    public void register(DynamicPropertyRegistry registry) {
        EvalTarget.registerRealApiKeys(registry);
        // Match production retrieval. Gemini's prepaid balance is exhausted, and its
        // failed embed call would silently remove dense context from every eval arm.
        registry.add("mezo.companion.embedding.provider", () -> "openai");
        registry.add("mezo.companion.embedding.model", () -> "text-embedding-3-small");
        String provider = EvalTarget.of(model, true).providerKey();
        String prefix = "mezo.companion.llm." + provider + ".";
        registry.add("mezo.companion.llm.provider", () -> provider);
        if (production()) {
            // production's own routing and effort from application.yml: no model or effort key is touched
            EvalProductionArm.properties(EvalProductionArm.DEPLOYMENT)
                .forEach((key, value) -> registry.add(key, () -> value));
        } else {
            registry.add(prefix + "chat-model", this::model);
            registry.add(prefix + "smart-model", this::model);
            for (String key : PRODUCTION_FEATURE_MODEL_KEYS) {
                registry.add(prefix + "feature-models.[" + key + "]", this::model);
            }
            if (effort != null) {
                registry.add(prefix + "reasoning-effort.chat", this::effort);
                registry.add(prefix + "reasoning-effort.smart", this::effort);
            }
        }
        // mezo-r36n9.503: a variant's own settings, read last so they win (a UTF-8 .properties file)
        String overrides = System.getProperty("mezo.eval.overrides-file");
        if (overrides != null && !overrides.isBlank()) {
            java.util.Properties extra = new java.util.Properties();
            try (var reader = java.nio.file.Files.newBufferedReader(java.nio.file.Path.of(overrides))) {
                extra.load(reader);
            } catch (java.io.IOException e) {
                throw new IllegalStateException("Cannot read " + overrides, e);
            }
            extra.forEach((key, value) -> registry.add(key.toString(), () -> value));
        }
    }
}
