package io.mrkuhne.mezo.feature.companion.profile.service;

import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.feedback.config.FeedbackLearningProperties;
import io.mrkuhne.mezo.feature.companion.feedback.entity.FeedbackRollupEntity;
import io.mrkuhne.mezo.feature.companion.feedback.entity.FeedbackRollupStatsEnvelope;
import io.mrkuhne.mezo.feature.companion.feedback.repository.FeedbackRollupRepository;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphNodeEntity;
import io.mrkuhne.mezo.feature.companion.graph.service.GraphPromotionService;
import io.mrkuhne.mezo.feature.companion.graph.service.GraphService;
import io.mrkuhne.mezo.feature.companion.profile.config.ProfileProperties;
import io.mrkuhne.mezo.feature.companion.profile.entity.ProfileMetaEnvelope;
import io.mrkuhne.mezo.feature.companion.quarterly.service.Quarters;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.data.domain.Limit;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * W4.3 (mezo-b3pp.17, spec §8.3) — the pragmatic profile: one weekly smart-tier synthesis of
 * "hogyan érdemes Daniellel beszélni", distilled from the W4.2 feedback rollups (per-surface
 * effectiveness + 👎-reason histogram) and the graph's PREFERENCE titles. The signal strength is
 * stated in code (mezo-r36n9.573). PATTERN nodes, reviewed decisions and the memory block are NOT
 * fed any more: the model retold them as facts about him instead of how to talk to him.
 *
 * <p><b>Storage:</b> the singleton {@code knowledge_node(kind=INSIGHT, source_kind='profile',
 * source_id=userId)} — spec §4.2 ("not a separate table"). The user id as {@code source_id} is
 * load-bearing: {@code uq_knowledge_node_source} is a PARTIAL index ({@code where source_id is not
 * null}), so a null source id would silently drop the DB-level singleton guarantee.
 *
 * <p><b>Honest absence:</b> with no feedback verdicts and no preference nodes
 * there is nothing to learn from — no LLM call, no node, and any existing profile is left exactly
 * as it is rather than overwritten with an invention.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(
    name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.KNOWLEDGE_GRAPH_SWITCH},
    havingValue = "true")
public class ProfileAssembler {

    /** The {@code source_kind} of the singleton (spec §4.2). */
    public static final String SOURCE_PROFILE = "profile";

    /** Fixed node title — the prose lives in {@code summary}; the title is the Tudástár label. */
    public static final String PROFILE_TITLE = "Rólad tanultam";

    /** First line of the prompt — the fake LLM dispatches on it (FakeCompanionLlm). */
    public static final String PROFILE_MARKER = "ROLAD-TANULTAM";

    /** Same chars-per-token estimate as the [Emlékek]/[Összefüggések] blocks. */
    static final int CHARS_PER_TOKEN = 3;

    private static final LlmCallContext CONTEXT =
            new LlmCallContext("companion_profile", "assemble", null, null);

    /** Below this many verdicts a surface says nothing about him. */
    private static final int PATTERN_MIN_VERDICTS = 3;

    private static final Map<String, String> SURFACE_NAMES = Map.ofEntries(
            Map.entry("chat_message", "csevegős válasz"), Map.entry("feed_message", "hírfolyam-üzenet"),
            Map.entry("weekly_suggestion", "heti javaslat"), Map.entry("weekly_review", "heti értékelés"),
            Map.entry("memoir", "memoár"), Map.entry("prediction", "előrejelzés"),
            Map.entry("day_review", "napi értékelés"), Map.entry("meal_coach", "étkezés-visszajelzés"),
            Map.entry("recipe_breakdown", "recept-elemzés"), Map.entry("team_chat_line", "csapatfal-üzenet"));

    private static final Map<String, String> FEED_NAMES = Map.of(
            "morning", "reggeli üzenet", "sleep", "alvásról szóló üzenet", "weight", "súlyról szóló üzenet",
            "midday", "déli üzenet", "evening", "esti üzenet");

    private static final String PROMPT = PROFILE_MARKER + """

            Te {{NÉV}} személyes társának a tanuló rétege vagy. A lenti nyers jelekből írj EGYETLEN
            tömör, magyar bekezdést arról, HOGYAN érdemes vele beszélni: milyen üzenet válik be
            nála, mikor, milyen hosszban, mit utasít el. Csak abból dolgozz, amit a jelek mutatnak —
            ha valamire nincs jel, hallgass róla. Ne szólítsd meg, ne adj tanácsot, ne sorold fel a
            számokat: a megfigyelést fogalmazd meg. Legfeljebb 5 mondat.""";

    private final FeedbackRollupRepository rollupRepository;
    private final GraphService graphService;
    private final CompanionLlm companionLlm;
    private final LlmCallContextHolder llmCallContextHolder;
    private final ProfileProperties properties;
    /** The SAME source {@code FeedbackLearningService} writes {@code feedback_rollup.window_days}
     *  with (mezo-b3pp.35, item 3) — {@code ProfileProperties} owns no window knob of its own. A
     *  retired window (after a config change) leaves its rows behind forever (nothing prunes
     *  them; see {@code FeedbackRollupRepository}), so reading unfiltered would surface BOTH the
     *  live window's numbers and the stale ones as separate, contradictory lines per scope. Filter
     *  on this same property, or the filter and the data disagree. */
    private final FeedbackLearningProperties feedbackLearningProperties;
    private final PromptPersona promptPersona;
    // Self-injected proxy (the LifeEventExtractionService/QuarterlyReviewService idiom): `rebuild`
    // carries no @Transactional (the HAZARD in task-10-codebase-notes.md §4 — the memory
    // retrieval's own connection fan-out must never compete with an outer transaction's held
    // connection for the pooled 5), so the LLM call + graph write are pulled into `persist` and
    // invoked through this proxy — plain `this.persist(...)` would bypass Spring AOP and get no
    // transactional advice at all.
    private final ObjectProvider<ProfileAssembler> self;

    /**
     * Rebuilds the profile for one user. Returns the node id, or empty when there was no signal
     * to learn from or the model came back blank (both honest no-ops, not failures).
     *
     * <p>{@code anchorQuarter} no longer shapes the payload (the decision trend left with mezo-r36n9.573); the
     * three callers still state it.
     */
    public Optional<UUID> rebuild(UUID userId, LocalDate anchorQuarter) {
        List<FeedbackRollupEntity> rollups = rollupRepository.findByCreatedByAndWindowDaysAndDeletedFalseOrderByScopeAsc(
                userId, feedbackLearningProperties.windowDays());
        List<GraphNodeEntity> preferences = preferenceNodes(userId);
        int signals = feedbackSignals(rollups);
        if (signals == 0 && preferences.isEmpty()) {
            log.debug("Profile skipped for user {} — no feedback, no preference nodes", userId);
            return Optional.empty();
        }
        String payload = renderPayload(rollups, preferences);
        return self.getObject().persist(userId, payload, signals, preferences.size());
    }

    /** The LLM call + graph write, in ONE transaction — called only through {@link #self}. */
    // Package-private, unlike the house precedent LifeEventExtractionService.persistCandidates
    // (public): that is safe ONLY because Spring proxies this bean with CGLIB (class-based),
    // which can override a package-private method in the same package. Were proxyTargetClass
    // ever turned off, or this class given an interface, @Transactional here would silently
    // stop applying — the retrieval above would then run inside the caller's transaction and
    // hit the pool-exhaustion hazard. Widen to public if that ever changes (mezo-eq85.10).
    @Transactional
    Optional<UUID> persist(UUID userId, String payload, int signals, int nodesCount) {
        String prose = llmCallContextHolder.runWith(CONTEXT,
                () -> companionLlm.completeSmart(promptPersona.render(userId, PROMPT), payload));
        if (prose == null || prose.isBlank()) {
            log.warn("Profile skipped for user {} — the model returned nothing", userId);
            return Optional.empty();
        }
        GraphNodeEntity node = graphService.upsertNode(userId, GraphNodeEntity.KIND_INSIGHT, PROFILE_TITLE,
                cap(prose.strip(), properties.renderMaxTokens()), SOURCE_PROFILE, userId, null,
                new ProfileMetaEnvelope(Instant.now().truncatedTo(ChronoUnit.MICROS),
                        signals, 0, nodesCount).toMeta());
        // upsertNode deliberately does not touch status (W2.2 owns its own status rules); the
        // weekly run is exactly the "reset what you think of me" recovery path spec §8.3
        // promises, so a MACHINE-archived profile comes back ACTIVE here. Routed through the
        // shared choke point (mezo-06o0.5, code review finding) rather than a bare
        // node.setStatus(ACTIVE): the profile singleton is a fifth writer of this node's status,
        // and GraphPromotionService.raiseStatus is the one place that knows a user-archived node
        // (GraphService.archive's userArchivedAt marker) must NOT be raised back to active — a
        // bare set here would have silently un-done a hand-archive of "Rólad tanultam" on every
        // Monday 03:45 run, exactly the bug this branch exists to fix.
        GraphPromotionService.raiseStatus(node, GraphNodeEntity.STATUS_ACTIVE);
        return Optional.of(node.getId());
    }

    /** Active PREFERENCE nodes, newest first, capped — never the profile node itself. */
    private List<GraphNodeEntity> preferenceNodes(UUID userId) {
        return graphService.listActive(userId).stream()
                .filter(n -> GraphNodeEntity.KIND_PREFERENCE.equals(n.getKind()))
                .filter(n -> !SOURCE_PROFILE.equals(n.getSourceKind()))
                .limit(properties.maxGraphNodes())
                .toList();
    }

    /**
     * Sums ONLY {@code surface:}-prefixed rows (mezo-b3pp.35, item 4). The scope taxonomy is
     * {@code style}, {@code surface:<artifact_kind>}, {@code feed:<feed_kind>},
     * {@code intervention:<key>} — {@code surface:*} is the complete, non-overlapping partition
     * (exactly one row per artifact kind ever verdicted), while {@code feed:*} and
     * {@code intervention:*} are REFINEMENTS of a subset of it (a {@code feed_message} verdict
     * also lands in {@code surface:feed_message}). Summing every scope therefore double- (or
     * triple-) counts every feed/intervention verdict. Do not "fix" this back to all-scopes —
     * {@code surface:*} alone is the canonical count; only the meta number and the
     * {@code signals == 0} skip gate's magnitude depend on it, never which rows render.
     */
    private static int feedbackSignals(List<FeedbackRollupEntity> rollups) {
        return rollups.stream()
                .filter(r -> r.getScope() != null && r.getScope().startsWith(FeedbackRollupEntity.SCOPE_SURFACE_PREFIX))
                .map(FeedbackRollupEntity::getStats)
                .filter(Objects::nonNull)
                .map(FeedbackRollupStatsEnvelope::total)
                .filter(Objects::nonNull)
                .mapToInt(Integer::intValue)
                .sum();
    }

    /**
     * The LLM payload: no model is consulted here — the counts and their verdicts are arithmetic this method does
     * itself (NFR-M-4). A section with nothing behind it stays out.
     */
    String renderPayload(List<FeedbackRollupEntity> rollups, List<GraphNodeEntity> preferences) {
        StringBuilder out = new StringBuilder();
        List<String> feedbackLines = rollups.stream()
                .filter(r -> r.getStats() != null && r.getStats().total() != null && r.getStats().total() > 0)
                .map(r -> "- " + scopeName(r.getScope()) + ": "
                        + verdict(r.getStats().total(), r.getStats().up(), r.getStats().down()))
                .toList();
        if (!feedbackLines.isEmpty()) {
            out.append("VISSZAJELZÉSEK (utolsó ").append(feedbackLearningProperties.windowDays())
                    .append(" nap):\n").append(String.join("\n", feedbackLines)).append('\n');
        }
        List<String> reasonLines = rollups.stream()
                .filter(r -> FeedbackRollupEntity.SCOPE_STYLE.equals(r.getScope()))
                .filter(r -> r.getStats() != null && r.getStats().bySurface() != null)
                .flatMap(r -> r.getStats().bySurface().entrySet().stream())
                .map(e -> reasonLine(e.getKey(), e.getValue()))
                .filter(line -> !line.isEmpty())
                .toList();
        if (!reasonLines.isEmpty()) {
            out.append("\nELUTASÍTÁS OKAI:\n").append(String.join("\n", reasonLines)).append('\n');
        }
        if (!preferences.isEmpty()) {
            out.append("\nAMIT A BESZÉLGETÉSRŐL MONDOTT:\n");
            for (GraphNodeEntity n : preferences) {
                out.append("- ").append(n.getTitle()).append('\n');
            }
        }
        return out.toString();
    }

    private static String scopeName(String scope) {
        if (scope.startsWith(FeedbackRollupEntity.SCOPE_SURFACE_PREFIX)) {
            return SURFACE_NAMES.getOrDefault(
                    scope.substring(FeedbackRollupEntity.SCOPE_SURFACE_PREFIX.length()), "egyéb üzenet");
        }
        if (scope.startsWith(FeedbackRollupEntity.SCOPE_FEED_PREFIX)) {
            return "ebből " + FEED_NAMES.getOrDefault(
                    scope.substring(FeedbackRollupEntity.SCOPE_FEED_PREFIX.length()), "egyéb üzenet");
        }
        return "célzott javaslat";
    }

    private static String verdict(int total, int up, int down) {
        if (total < PATTERN_MIN_VERDICTS) {
            return total + " értékelés (" + up + " tetszett): ennyiből nem vonható le minta";
        }
        String conclusion = up * 10 >= total * 7 ? "jól fogadja"
                : down * 10 >= total * 7 ? "többnyire elutasítja" : "vegyes a fogadtatás";
        return total + " értékelésből " + up + " tetszett: " + conclusion;
    }

    /** Only the reasons that occurred; "" when the surface was never rejected with one. */
    private static String reasonLine(String surface, FeedbackRollupStatsEnvelope.ReasonHistogram reasons) {
        List<String> parts = new ArrayList<>();
        int total = 0;
        total += addReason(parts, "pontatlan", reasons.inaccurate());
        total += addReason(parts, "túl sok", reasons.tooMuch());
        total += addReason(parts, "rossz időzítés", reasons.badTiming());
        total += addReason(parts, "nem róla szólt", reasons.notAboutMe());
        return parts.isEmpty() ? "" : "- " + SURFACE_NAMES.getOrDefault(surface, "egyéb üzenet") + ": "
                + String.join(", ", parts) + (total == 1 ? " — egyetlen eset" : "");
    }

    private static int addReason(List<String> parts, String label, int count) {
        if (count == 0) {
            return 0;
        }
        parts.add(label + " (" + count + ")");
        return count;
    }

    /** Hard cap at the injection budget, cut on a word boundary — Tudástár must never show more
     *  than the model is given. */
    static String cap(String text, int maxTokens) {
        int maxChars = maxTokens * CHARS_PER_TOKEN;
        if (text.length() <= maxChars) {
            return text;
        }
        String head = text.substring(0, maxChars - 1);
        int lastSpace = head.lastIndexOf(' ');
        return (lastSpace > 0 ? head.substring(0, lastSpace) : head) + "…";
    }
}
