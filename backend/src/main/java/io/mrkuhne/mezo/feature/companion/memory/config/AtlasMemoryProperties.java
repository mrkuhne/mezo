package io.mrkuhne.mezo.feature.companion.memory.config;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

/**
 * Atlas memória switch catalogue (mezo-r36n9.485, plans docs/superpowers/plans/2026-12-14-atlas-phase-1.md and
 * 2026-12-17-atlas-phase-2.md).
 *
 * <p>Every Atlas behaviour change ships dark: each switch defaults to {@code false} in application.yml and production
 * flips one only with the owner's named OK. A slice adds readers of its switch; it never changes the default.
 */
@ConfigurationProperties(prefix = "mezo.companion.atlas")
public record AtlasMemoryProperties(
        /** 1.2 — one current-fact rule (not deleted, not superseded, valid on the owner's today) in every reader. */
        boolean currentRule,
        /** 1.2 — the extractor may propose which current fact a correction replaces; acceptance supersedes it. */
        boolean supersedeOnCorrection,
        /** 1.3 — EN/quote-aware forget, scope question, propagation to derived copies, semantic veto, history hiding. */
        boolean forgetV2,
        /** 1.4 — memory-derived prompt blocks rendered inside one data fence with provenance labels. */
        boolean trustFence,
        /** 1.4 — fact and person extraction see only the user's own words, never Boop's reply. */
        boolean userOnlyEvidence,
        /** 1.4 — personal-record and conversation tools apply the prompt's visibility rules. */
        boolean toolParity,
        /** 2.1 — schema'd extraction (subject, modality, quote, time, sensitivity, topic, confidence) gated in code. */
        boolean structuredExtraction,
        /** 1.3 — cosine from which a new memory counts as a paraphrase of a forgotten one (read only with forget-v2). */
        @DefaultValue("0.88") double forgetVetoSimilarity) {
}
