package io.mrkuhne.mezo.feature.companion.llm;

import io.mrkuhne.mezo.feature.companion.ChatHistory;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.advisor.AdvisorRetry;
import io.mrkuhne.mezo.feature.companion.advisor.TurnVerdictCheck;
import io.mrkuhne.mezo.feature.companion.graph.service.GraphEdgeStructurer;
import io.mrkuhne.mezo.feature.companion.graph.service.LifeEventExtractionService;
import io.mrkuhne.mezo.feature.companion.memory.service.LlmMemoryQueryRewriter;
import io.mrkuhne.mezo.feature.companion.memory.service.LlmMemoryReranker;
import io.mrkuhne.mezo.feature.companion.quarterly.service.QuarterlyReviewService;
import io.mrkuhne.mezo.feature.companion.reflection.service.KnowledgeRecheckService;
import io.mrkuhne.mezo.feature.companion.reflection.service.QuickNoticeService;
import io.mrkuhne.mezo.feature.companion.reflection.service.TextSignalExtractor;
import io.mrkuhne.mezo.feature.companion.service.FactExtractionService;
import io.mrkuhne.mezo.feature.companion.service.PersonFactExtractionService;
import io.mrkuhne.mezo.feature.companion.service.DailySummaryService;
import io.mrkuhne.mezo.feature.companion.service.GearClassifier;
import io.mrkuhne.mezo.feature.companion.service.PeriodSummaryService;
import io.mrkuhne.mezo.feature.companion.reflection.service.HypothesisCardWordingService;
import io.mrkuhne.mezo.feature.companion.service.HypothesisPipelineService;
import io.mrkuhne.mezo.feature.companion.service.MesoReviewGenerator;
import io.mrkuhne.mezo.feature.companion.service.merge.FactMergeJudge;
import io.mrkuhne.mezo.feature.companion.service.PersonExtractionService;
import io.mrkuhne.mezo.feature.companion.service.TurnGear;
import io.mrkuhne.mezo.feature.companion.service.TurnGearAnalyzer;
import io.mrkuhne.mezo.feature.companion.service.TurnPlanner;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Base64;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.ai.tool.ToolCallback;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;
import reactor.core.publisher.Flux;

/**
 * Deterministic in-process {@link CompanionLlm} for integration tests (spec §6: profile-gated
 * fake bean, not a Mockito mock — the network is never touched in tests). Echoes both prompt
 * halves so tests can assert exactly what the caller assembled; streams in fixed chunks so the
 * streaming path is exercised end to end.
 *
 * <p>V0.5 — scripted tool execution: every {@code [fake-tool:name {json}]} sentinel in the user
 * message invokes the matching REAL callback (registry decorator included), so ITs exercise the
 * audit/budget/refs pipeline deterministically without a model.
 */
@Component
@Profile("companion-fake")
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class FakeCompanionLlm implements CompanionLlm {

    /** Null when a test builds the fake by hand: such a fake does not look at the caller's label. */
    private final LlmCallContextHolder llmCallContextHolder;

    @Autowired
    public FakeCompanionLlm(LlmCallContextHolder llmCallContextHolder) {
        this.llmCallContextHolder = llmCallContextHolder;
    }

    public FakeCompanionLlm() {
        this(null);
    }

    /** The real adapters report a call nobody named; so does this one, which is how the suite notices. */
    private void named(String what) {
        if (llmCallContextHolder != null) {
            llmCallContextHolder.forCall(what);
        }
    }

    public static final String PREFIX = "FAKE-LLM";

    /** Proves a turn took the tool-free smart branch — asserted by the gear ITs (mezo-rj214.7). */
    public static final String CHAT_GEAR_SENTINEL = "FAKE-CHAT-GEAR";

    /** Scripts the planner's reply: [fake-plan:{...json...}] anywhere in the user message. */
    private static final Pattern FAKE_PLAN =
            Pattern.compile("\\[fake-plan:(\\{.*})]", Pattern.DOTALL);

    /** The planner branch's UNSCRIPTED default (mezo-rj214.7): deliberately UNPARSEABLE (no
     *  '{') so {@code TurnPlanner.plan(...)} returns {@code Optional.empty()} and the pipeline
     *  wiring falls back to the legacy path. A parseable default (the old {@code
     *  {"needsData":false,"steps":[]}}) would silently reroute every existing IT that never
     *  scripts a plan through the new pipeline the moment it goes live. */
    public static final String PLANNER_NO_SCRIPT = "FAKE-PLANNER: nincs szkriptelt terv";

    /** Proves a turn took the answerer branch (mezo-rj214.7): the volatile half carries an
     *  {@code ESZKÖZHÍVÁSOK} digest (present on every answerer call — {@code
     *  ToolOutcomeDigest.NONE}/{@code HEADER} both start with it — and never on a CHAT-gear
     *  call). Echoes exactly like the CHAT-gear branch so prompt-order ITs read the same way. */
    public static final String ANSWER_SENTINEL = "FAKE-ANSWER";

    /** Mirror of {@code ToolOutcomeDigest}'s {@code NONE}/{@code HEADER} shared prefix — LITERAL,
     *  not an import: this fake reads the digest by CONTENT the way a real model would, it does
     *  not need the producing class. Routes the answerer branch. */
    private static final String ANSWERER_DIGEST_PREFIX = "ESZKÖZHÍVÁSOK";

    /** Mirror of {@code ToolOutcomeDigest.NONE}, LITERAL for the same reason: the conversation planner's
     *  context ends with it while no tool has run in the turn. */
    private static final String PLANNER_NO_OUTCOMES = "ESZKÖZHÍVÁSOK: nincs";

    /** Scripts a lap-1 data-gap reply from the answerer: [fake-datagap:<reason>] in the user
     *  message. Fires ONLY when the volatile half ALSO carries the DATA-GAP OFFER block ({@code
     *  "[Adathiány]"} — present only on ANALYSIS lap 1, Task 4's literal) — the honest
     *  simulation of a real model that can only use the marker when the offer was made. */
    private static final Pattern FAKE_DATAGAP = Pattern.compile("\\[fake-datagap:([^\\]]+)]");

    /** Mirrors the real router's deterministic pre-classifier so scripted questions classify the
     *  same way a reader expects, without paying for a fake model round-trip. */
    private static final TurnGearAnalyzer GEAR_ANALYZER = new TurnGearAnalyzer();

    /** Content markers that force a deterministic failure — lets ITs exercise error paths. */
    public static final String FAIL_COMPLETE = "[fake-fail]";
    public static final String FAIL_STREAM = "[fake-stream-fail]";

    /** S9.7 Task 4 fix round 2: fails ONLY the pipeline's ANSWERER call, never the PLANNER call —
     *  {@link #FAIL_COMPLETE} cannot serve this: it is checked unconditionally against the raw
     *  {@code userMessage} before the planner/answerer branches even diverge, and {@code
     *  ChatService.pipelineAnswer} passes the SAME {@code content} string as {@code userMessage}
     *  to both {@code TurnPlanner.plan} and {@code TurnAnswerer.answer} — so planting
     *  {@code FAIL_COMPLETE} anywhere in the turn's content fails the PLANNER first, before any
     *  tool ever executes, which can only reproduce the already-vacuous "planner never scripted"
     *  fallback. This sentinel is checked ONLY inside the {@code ANSWERER_DIGEST_PREFIX} branch
     *  below, so a scripted plan's tools still execute normally and the failure fires strictly
     *  AFTER lap 1 has run — the shape needed to prove a tools-ran turn still falls back to
     *  LEGACY provenance end to end. */
    public static final String FAIL_ANSWERER = "[fake-fail-answerer]";

    /** Scripted memory-query rewrite: {@code [fake-memory-rewrite:…]} returns the payload. */
    public static final Pattern MEMORY_REWRITE_SENTINEL =
            Pattern.compile("\\[fake-memory-rewrite:([^\\]]*)]", Pattern.DOTALL);
    public static final String MEMORY_REWRITE_EXACT_LIMIT = "[fake-memory-rewrite-exact-limit]";
    public static final String MEMORY_REWRITE_OVERLONG = "[fake-memory-rewrite-overlong]";

    /** Scripted memory reranking: the payload is returned as the UUID JSON array. */
    public static final Pattern MEMORY_RERANK_SENTINEL =
            Pattern.compile("\\[fake-memory-rerank:(\\[.*?])]");
    public static final String MEMORY_RERANK_BROKEN = "[fake-memory-rerank-broken]";

    /** mezo-8z79: the provider answered with NO text at all — a candidate with zero text parts (the
     *  2026-08-23 live incident). Streams as an empty Flux and completes as "", so ITs can drive the
     *  blank-answer guard without a model. Deliberately NOT an exception: the whole point is that
     *  the turn succeeds technically and yields nothing. */
    public static final String EMPTY_ANSWER = "[fake-empty]";

    /** mezo-qw37.6: proves a system-prompt render (e.g. {@code PromptPersona} substitution)
     *  actually reached the LLM call. Checked BEFORE all marker-specific dispatch, so it works for
     *  any generator regardless of which prompt it carries — when planted in the userMessage (e.g.
     *  via a seeded daily-summary narrative that flows into a generator's payload), the RAW
     *  systemPrompt is echoed back verbatim as the answer instead of a scripted/default reply. */
    public static final String SYSTEM_ECHO_SENTINEL = "[fake-system-echo]";

    /**
     * Scripted action-claim fabrication (S9.8, mezo-rj214.7, mezo-rj214.5): the FIRST round
     * fabricates a write claim ("Felírtam…") the deterministic {@code ActionClaimCheck} catches;
     * the corrective retry self-heals into a clean answer, stateless, the same shape
     * {@link #VIOLATE_ONCE} used for the now-offline LLM verdict — except this one is detected by
     * checking directly for {@link AdvisorRetry#RETRY_MARKER} in the prompt half the retry round
     * actually changes (the joined systemPrompt for {@link #complete}, {@code turnContext} for
     * {@link #completeSmart}), since {@code ActionClaimCheck} never sees a judge payload to embed
     * the marker in.
     */
    public static final String ACTION_CLAIM_ONCE = "[fake-action-claim-once]";

    /** Scripted verdicts (V1.3): violate only until the retry header appears in the checked answer. */
    public static final String VIOLATE_ONCE = "[fake-violate]";
    /** Scripted verdicts (V1.3): violate every round — exercises the degraded path. */
    public static final String VIOLATE_ALWAYS = "[fake-violate-always]";
    /** Scripted verdicts (V1.3): answer with non-JSON — exercises the fail-open path. */
    public static final String VERDICT_BROKEN = "[fake-verdict-broken]";

    /** Scripted verdicts (mezo-q71s): proves the judge's payload carries the RENDERED history, not
     *  just the checked answer/userMessage — planted in a history {@code Turn}'s content, this
     *  string reaches the verdict payload ONLY through {@code ChatHistory.render(history)} inside
     *  {@code TurnVerdictCheck.check(...)}. If that render call is ever dropped, the sentinel
     *  disappears from the payload and this scripted verdict goes back to clean. */
    public static final String HISTORY_SEEN_SENTINEL = "[fake-verdict-saw-history]";

    /** Scripted verdicts (mezo-q71s): a MARKED speculation is clean — the policy's IT anchor.
     *  Proves the fake keeps the "jelölt sejtés" clean-verdict rule in sync with the real judge's
     *  VERDICT_PROMPT criterion #2, so the retry chain never fires on a linguistically hedged hunch. */
    public static final String MARKED_SPECULATION = "[fake-marked-spec]";

    /** Scripted verdicts (mezo-q71s): pins the renamed {@code unmarkedClaim} JSON key / {@code
     *  TurnVerdict} record component against the {@code "unmarked"} {@code AdvisorViolation} check
     *  name — the whole point of the {@code ungroundedClaim} -> {@code unmarkedClaim} / {@code
     *  "grounding"} -> {@code "unmarked"} rename. If the VERDICT_PROMPT's JSON key and the
     *  TurnVerdict record component ever diverge (a prompt reword, a partial revert), Jackson
     *  silently defaults the field to false — no violation, no retry, no degrade — and this
     *  scripted verdict goes back to clean. */
    public static final String UNMARKED_CLAIM_SENTINEL = "[fake-unmarked-claim]";

    /** Scripted verdicts (mezo-indo): proves the judge's payload carries the tool RESULTS, not just
     *  the tool NAMES. Planted in a recorded tool outcome's result text, this string reaches the
     *  payload ONLY through the tool-outcome digest inside {@code TurnVerdictCheck.check(...)} —
     *  drop that render (the v1 behaviour this ticket fixed) and the sentinel disappears, the
     *  scripted verdict goes back to clean, and every tool-derived number is structurally suspect
     *  to the judge again. */
    public static final String TOOL_RESULT_SEEN_SENTINEL = "[fake-verdict-saw-tool-result]";

    /** Scripted tool execution: {@code [fake-tool:get_recovery {"scope":"sleep","days":3}]} runs the real callback. */
    public static final Pattern TOOL_SENTINEL = Pattern.compile("\\[fake-tool:([a-z_]+)(?: (\\{.*?\\}))?]");

    /** Scripted transcript (mezo-at8x.4): {@code [fake-transcript:…]} decoded from AUDIO BYTES. */
    public static final Pattern TRANSCRIPT_SENTINEL =
            Pattern.compile("\\[fake-transcript:([^\\]]*)]", Pattern.DOTALL);

    /**
     * Atlas 2.2 (mezo-r36n9.485.6): the relation call's label for a pair is the {@code [rel:LABEL]} sentinel in its
     * ÚJ (new) line; a pair without one is COEXISTS. {@link #RELATION_BROKEN} anywhere = an unreadable answer.
     */
    public static final Pattern RELATION_SENTINEL = Pattern.compile("\\[rel:([A-Z_]+)]");
    public static final String RELATION_BROKEN = "[rel-broken]";
    private final java.util.concurrent.atomic.AtomicInteger relationCallCount = new java.util.concurrent.atomic.AtomicInteger();

    /** How many relation calls this fake answered (Atlas 2.2: at most one per turn, none without an ambiguous pair). */
    public int relationCallCount() {
        return relationCallCount.get();
    }

    /** Atlas 4.2: {@code [label:special/munka]} in a line is its label ({@code [label:-]}: left out); else none/egyeb. */
    private static final Pattern LABEL_SENTINEL = Pattern.compile("\\[label:([^\\]/]*)(?:/([^\\]]*))?]");
    private final java.util.concurrent.atomic.AtomicInteger labelCallCount = new java.util.concurrent.atomic.AtomicInteger();

    public int labelCallCount() {
        return labelCallCount.get();
    }

    private static String labelAnswer(String userMessage) {
        java.util.List<String> labels = new java.util.ArrayList<>();
        Matcher line = Pattern.compile("(?m)^(\\d+)\\. (.*)$").matcher(userMessage);
        while (line.find()) {
            Matcher label = LABEL_SENTINEL.matcher(line.group(2));
            boolean scripted = label.find();
            if (scripted && "-".equals(label.group(1))) {
                continue;
            }
            labels.add("{\"n\":" + line.group(1) + ",\"sensitivity\":\"" + (scripted ? label.group(1) : "none")
                    + "\",\"topic\":\"" + (scripted && label.group(2) != null ? label.group(2) : "egyeb") + "\"}");
        }
        return "[" + String.join(",", labels) + "]";
    }

    private static String relationAnswer(String userMessage) {
        StringBuilder out = new StringBuilder("[");
        Matcher pair = Pattern.compile("(?m)^(P\\d+)\\n(?:ÚJ|UJ): (.*)$").matcher(userMessage);
        while (pair.find()) {
            Matcher rel = RELATION_SENTINEL.matcher(pair.group(2));
            if (out.length() > 1) {
                out.append(',');
            }
            out.append("{\"pair\":\"").append(pair.group(1)).append("\",\"relation\":\"")
                    .append(rel.find() ? rel.group(1) : "COEXISTS").append("\"}");
        }
        return out.append(']').toString();
    }

    /** Scripted extraction (V1.2): {@code [fake-facts:<json-array>]} is returned verbatim to extraction calls. */
    public static final Pattern FACTS_SENTINEL =
            Pattern.compile("\\[fake-facts:(\\[.*?]|[^\\]]*)]", Pattern.DOTALL);

    /** Scripted person-fact extraction (S3, mezo-d6ivw.3): {@code [fake-person-facts:<json-array>]}. */
    public static final Pattern PERSON_FACTS_SENTINEL =
            Pattern.compile("\\[fake-person-facts:(\\[.*?]|[^\\]]*)]", Pattern.DOTALL);

    /** Mirror of CharacterObservationService.OBSERVATION_MARKER (feature/character) — a LITERAL,
     *  not an import: character already depends on companion via the CompanionLlm port, so a
     *  companion -> character import here would be a NEW package cycle
     *  (feature_slices_are_cycle_free). Drift is caught by CharacterObservationServiceIT's
     *  equality assertion against the real constant. */
    public static final String OBSERVATION_MARKER_MIRROR = "KARAKTER-MEGFIGYELÉS-FELADAT";

    /** Scripted observation pass (mezo-1gim.3): {@code [fake-char-obs:<json-array>]} planted in
     *  the gathered signal text (e.g. a journal entry) is returned verbatim; otherwise a canned
     *  single-observation array keeps the pipeline deterministic. */
    public static final Pattern CHAR_OBS_SENTINEL =
            Pattern.compile("\\[fake-char-obs:(\\[.*?])]", Pattern.DOTALL);

    /** Mirror of KonziliumProposalRound.PROPOSAL_MARKER (feature/character) — LITERAL, cycle rule
     *  (see {@link #OBSERVATION_MARKER_MIRROR} for the full rationale). Drift is caught by an IT's
     *  equality assertion against the real constant. */
    public static final String PROPOSAL_MARKER_MIRROR = "KARAKTER-JAVASLAT-FELADAT";

    /** Mirror of CharacterBootstrapService.BOOTSTRAP_MARKER (feature/character) — LITERAL, cycle
     *  rule (see {@link #OBSERVATION_MARKER_MIRROR}). The bootstrap konzílium's proposal round
     *  asks for the SAME proposal JSON shape as the weekly round, so it shares the proposal
     *  branch's answer logic below — same canned fallback, same sentinel. Drift is caught by an
     *  IT's equality assertion against the real constant. */
    public static final String BOOTSTRAP_MARKER_MIRROR = "KARAKTER-BOOTSTRAP-FELADAT";

    /** Mirror of CharacterMonthlyService.MONTHLY_MARKER (feature/character) — LITERAL, cycle rule
     *  (see {@link #OBSERVATION_MARKER_MIRROR}). The monthly deep-read konzílium's proposal round
     *  asks for the SAME proposal JSON shape as the weekly/bootstrap rounds, so it shares that
     *  branch's answer logic below — same canned fallback, same sentinel. The marker is a
     *  MULTI-LINE block (the monthly drift/staleness contract rides along after the routing
     *  line) — {@code startsWith} still matches it as a literal prefix. Drift is caught by an
     *  IT's equality assertion against the real constant. */
    public static final String MONTHLY_MARKER_MIRROR = "KARAKTER-HAVI-FELADAT\n"
            + "Ez egy HAVI mélyolvasás: ne friss mintát keress, hanem a hónapok óta lassan alakuló "
            + "ELMOZDULÁST és az adatok által már nem alátámasztott, elavult állításokat figyeld. "
            + "UP/DOWN/RETIRE javaslatot részesíts előnyben NEW helyett, és javasolj RETIRE-t "
            + "mindenre, amit a jelenlegi adatok már nem támasztanak alá.";

    /** Scripted konzílium proposals (mezo-1gim.5): {@code [fake-char-proposals:[…]]} planted in an
     *  observation's TEXT (the user message renders it) is returned verbatim; otherwise a canned
     *  single-proposal array keeps the pipeline deterministic, keyed on the expert's own
     *  "Alapértelmezett dimenzió: <key>" line KonziliumProposalRound always appends. */
    public static final Pattern CHAR_PROPOSALS_SENTINEL =
            Pattern.compile("\\[fake-char-proposals:(\\[.*])]", Pattern.DOTALL);

    /** Resolves KonziliumProposalRound's trailing "Alapértelmezett dimenzió: <key>" line so the
     *  canned proposal always names a dimension the round's own validation will accept.
     *  {@code [a-z-]+} — hyphenated keys (self-audit, round 4). */
    private static final Pattern PROPOSAL_DEFAULT_DIMENSION =
            Pattern.compile("Alapértelmezett dimenzió: ([a-z-]+)");

    /** Scripted proposal ECHO (mezo-1gim.10): {@code [fake-char-proposals-echo]} planted in an
     *  observation's TEXT returns the FULL assembled user message (JSON-escaped) as a single NEW
     *  proposal's {@code rationale} — the "prompt assembly is assertable" idiom (see
     *  {@link #MESO_REVIEW_ECHO}), applied here so an IT can prove a server-side prompt-assembly
     *  detail (e.g. the routed user-feedback observation's "DANIEL VÁLASZA —" prefix) actually
     *  reached the expert's prompt, without the fake needing to keep a prompt recorder. */
    public static final String CHAR_PROPOSALS_ECHO = "[fake-char-proposals-echo]";

    /** Mirror of KonziliumVerdictRound.SKEPTIC_MARKER (feature/character) — LITERAL, cycle rule. */
    public static final String SKEPTIC_MARKER_MIRROR = "KARAKTER-SZKEPTIKUS-FELADAT";
    /** Mirror of KonziliumVerdictRound.INTEGRATOR_MARKER (feature/character) — LITERAL, cycle rule. */
    public static final String INTEGRATOR_MARKER_MIRROR = "KARAKTER-INTEGRATOR-FELADAT";

    /** Mirror of KonziliumCrossTalkRound.CROSS_TALK_MARKER (feature/character) — LITERAL, cycle
     *  rule (see OBSERVATION_MARKER_MIRROR). Drift is caught by KonziliumCrossTalkRoundIT. */
    public static final String CROSS_TALK_MARKER_MIRROR = "KARAKTER-KERESZTVITA-FELADAT";

    /** Scripted cross-talk answer: {@code [fake-char-crosstalk:<payload>]} planted in a proposal's
     *  TEXT (the user message renders every peer proposal's text) is returned verbatim — a
     *  non-JSON payload drills the unparseable path. A payload that IS a JSON array is matched by
     *  the same {@code [ … ]} shape the skeptic/integrator sentinels use, so a test can script the
     *  exact stances an expert answers with (mezo-xlvr final review, M1). */
    public static final Pattern CHAR_CROSS_TALK_SENTINEL =
            Pattern.compile("\\[fake-char-crosstalk:(\\[.*]|[^\\]]*)]", Pattern.DOTALL);

    public static final Pattern CHAR_SKEPTIC_SENTINEL =
            Pattern.compile("\\[fake-char-skeptic:(\\[.*])]", Pattern.DOTALL);
    public static final Pattern CHAR_INTEGRATOR_SENTINEL =
            Pattern.compile("\\[fake-char-integrator:(\\{.*})]", Pattern.DOTALL);
    /** The proposal numbering the konzílium user messages carry — the canned answers count these. */
    private static final Pattern CHAR_PROPOSAL_INDEX = Pattern.compile("(?m)^P(\\d+)\\. ");

    /** Mirror of PortraitWriter.PORTRAIT_MARKER (feature/character) — LITERAL, cycle rule. */
    public static final String PORTRAIT_MARKER_MIRROR = "KARAKTER-PORTRE-FELADAT";

    /** Scripted portrait rewrite (mezo-1gim.5): {@code [fake-char-portrait:<text>]} planted in a
     *  claim's TEXT (the user message renders every active claim's text) is returned verbatim —
     *  including an EMPTY payload ({@code [fake-char-portrait:]}), which surfaces as a blank
     *  answer so tests can drill the portrait-failure-isolation path; otherwise a canned portrait
     *  sentence keeps the pipeline deterministic. */
    public static final Pattern CHAR_PORTRAIT_SENTINEL =
            Pattern.compile("\\[fake-char-portrait:([^\\]]*)]", Pattern.DOTALL);
    private static final String CHAR_PORTRAIT_CANNED_ANSWER =
            "Ezen a héten a fegyelem képe formálódik. Figyeljük tovább.";

    /** Mirror of EditionVoiceWriter.EDITION_MARKER (feature/character) — LITERAL, cycle rule
     *  (see {@link #OBSERVATION_MARKER_MIRROR}). Drift is caught by EditionVoiceWriterIT's
     *  equality assertion against the real constant. */
    public static final String EDITION_MARKER_MIRROR = "CSAPATFAL-ESTI-KIADAS";

    /** Makes the edition answer unparseable JSON — plant it in any candidate's record text. */
    public static final String EDITION_MALFORMED = "[fake-edition-malformed]";

    /** Scripts the WHOLE edition answer: {@code [fake-edition-json:<base64 of the JSON array>]}
     *  planted in a candidate's record text is returned decoded, so an IT can drive the fact-guard
     *  (an invented number, a foreign emoji) without a model. */
    private static final Pattern EDITION_JSON_SENTINEL =
            Pattern.compile("\\[fake-edition-json:([A-Za-z0-9+/=]+)]");

    /** The edition prompt's post blocks, as {@link #editionUserPosts} reads them back. */
    private static final Pattern EDITION_POST_HEAD = Pattern.compile("^\\[poszt (\\d+)]$");
    private static final String EDITION_RECORD_PREFIX = "rekord: ";
    private static final String EDITION_GUESTS_PREFIX = "vendégek: ";

    /** The unscripted guest line (csapatfal H4, mezo-a9bo7.15): one sentence, no number, no emoji —
     *  it passes {@code EditionVoiceGuard.checkGuest} for every character, the Szkeptikus included. */
    public static final String EDITION_GUEST_BODY = "Én is figyelek erre.";

    /** displayName -> key. Mirrors {@code feature.character...TeamCharacter} LITERALLY: companion must
     *  not import character (cycle rule, see {@link #OBSERVATION_MARKER_MIRROR}). A drift shows up as
     *  a missing guest line in EditionVoiceWriterIT / TeamEditionServiceIT. */
    private static final Map<String, String> EDITION_GUEST_KEYS = Map.of(
            "Szunya", "szunya", "Mocor", "mocor", "Falat", "falat",
            "Derű", "deru", "Mezo", "mezo", "Szkeptikus", "szkeptikus");

    /**
     * The unscripted edition answer for one post: the record's own text plus a second sentence, so
     * the result passes {@code EditionVoiceGuard} (2-4 sentences, no number that is not already in
     * the record). Public so an IT can state the expected body without re-deriving the rule.
     */
    public static String editionBody(String recordText) {
        return recordText.replaceAll("[.!?…]+$", "") + ". Ez egy második mondat.";
    }

    /** Mirror of TeamChatReplyVoiceWriter.MARKER (feature/character) — LITERAL, cycle rule (see
     *  {@link #OBSERVATION_MARKER_MIRROR}). Drift is caught by TeamChatReplyVoiceWriterTest's
     *  equality assertion against the real constant. Placed BEFORE {@link #TEAM_CHAT_MARKER_MIRROR}
     *  below since the two prefixes ("CSAPATFAL-VALASZ" vs. "CSAPATFAL-ELO-BESZELGETES") differ. */
    public static final String TEAM_CHAT_REPLY_MARKER_MIRROR = "CSAPATFAL-VALASZ";

    /** The unscripted team chat reply body — one honest sentence, no number, no emoji. */
    public static final String TEAM_CHAT_REPLY_BODY = "Értem, köszönöm, hogy elmondtad.";

    /** Makes the reply answer unparseable JSON. */
    public static final String TEAM_CHAT_REPLY_MALFORMED = "[fake-team-chat-reply-malformed]";

    /** Scripts a whole reply answer from a test: plant the result in the user's reply text. */
    private static final Pattern TEAM_CHAT_REPLY_SCRIPT = Pattern.compile("\\[fake-team-chat-reply:([A-Za-z0-9+/=]+)]");

    /** Scripts a whole reply answer from a test: plant the result in the user's reply text. */
    public static String teamChatReplyScript(String json) {
        return "[fake-team-chat-reply:" + Base64.getEncoder().encodeToString(json.getBytes(StandardCharsets.UTF_8)) + "]";
    }

    /** Mirror of TeamChatVoiceWriter.MARKER (feature/character) — LITERAL, cycle rule (see
     *  {@link #OBSERVATION_MARKER_MIRROR}). Drift is caught by TeamChatVoiceWriterTest's equality
     *  assertion against the real constant. */
    public static final String TEAM_CHAT_MARKER_MIRROR = "CSAPATFAL-ELO-BESZELGETES";

    /** The unscripted team chat guest line: one sentence, no number, no emoji — it passes
     *  {@code EditionVoiceGuard.checkGuest} for every character. */
    public static final String TEAM_CHAT_GUEST_BODY = "Én is figyelek erre a saját területemen.";

    /** The unscripted Szkeptikus line: one dry sentence, no number, no emoji. */
    public static final String TEAM_CHAT_SKEPTIC_BODY = "Ebben az adatban hiány van, óvatosan kezelném.";

    /** Makes the team chat answer unparseable JSON — plant it in a fact or the teendő text. */
    public static final String TEAM_CHAT_MALFORMED = "[fake-team-chat-malformed]";

    /**
     * The unscripted team chat owner line: the event's FIRST fact (its trailing punctuation dropped)
     * plus a fixed second sentence — two sentences whose every number comes from the facts, so it
     * passes {@code EditionVoiceGuard.check}. No fact → two fixed number-free sentences. Public so
     * an IT can state the expected body without re-deriving the rule.
     */
    public static String teamChatOwnerBody(String firstFact) {
        if (firstFact == null || firstFact.isBlank()) {
            return "Ezt most együtt rendezzük. Nézzük meg, mi segít a legjobban.";
        }
        return firstFact.strip().replaceAll("[.!?…]+$", "") + ". Nézzük meg, mi segít a legjobban.";
    }

    /** Scripted scrape (mezo-8vum): {@code [fake-scrape:{json}]} payload is returned verbatim. */
    public static final Pattern SCRAPE_SENTINEL =
            Pattern.compile("\\[fake-scrape:(\\{.*?})]", Pattern.DOTALL);

    /** Scripted photo import (mezo-d8tr): {@code [fake-photo:{json}]} decoded from IMAGE BYTES —
     *  the flat draft JSON nests no objects, so the non-greedy match is safe (unlike meal). */
    public static final Pattern PHOTO_SENTINEL =
            Pattern.compile("\\[fake-photo:(\\{.*?})]", Pattern.DOTALL);

    /** Scripted meal draft (mezo-78rn): {@code [fake-meal:{json}]} payload is returned verbatim —
     *  matched in the user text (text + multimodal paths) and in the UTF-8-decoded image bytes,
     *  so photo-only ITs drive canned JSON through the real multipart plumbing.
     *  GREEDY (unlike scrape) — the draft payload {@code {"slot":…,"items":[{…}]}} nests objects
     *  inside {@code items}, so the match must run to the LAST brace, not the first {@code }]}. */
    public static final Pattern MEAL_SENTINEL =
            Pattern.compile("\\[fake-meal:(\\{.*})]", Pattern.DOTALL);

    /** Scripted recipe import (Boop B4): {@code [fake-recipe-import:{json}]} planted in the page text, the
     *  pasted text or — decoded from the bytes — a photo; the payload is returned verbatim. Greedy,
     *  like the workshop: the payload nests arrays and objects. */
    public static final Pattern RECIPE_IMPORT_SENTINEL =
            Pattern.compile("\\[fake-recipe-import:(\\{.*})]", Pattern.DOTALL);

    /** Scripted „Ezt főztem" read (mezo-r36n9.63): {@code [fake-cooked:{json}]} planted in the typed
     *  note or — decoded from the bytes — any of the photos; the payload is returned verbatim. No
     *  sentinel -> prompt echo -> the caller reads "nothing usable". */
    public static final Pattern COOKED_SENTINEL =
            Pattern.compile("\\[fake-cooked:(\\{.*})]", Pattern.DOTALL);

    /** The „Ezt főztem" PICK call has nowhere to plant a payload (its user message is built by the
     *  server from parsed names and pantry ids), so the fake answers it deterministically: for every
     *  line it chooses the FIRST candidate listed and names the next two as runners-up. A said text
     *  carrying this marker makes that line answer "none" (the runners-up are still named). A said
     *  text carrying {@link #FAIL_COMPLETE} fails the whole call, which is the degrade path. */
    public static final String COOKED_PICK_NONE = "[fake-pick-none]";

    /** The pantry quick-add estimate (mezo-r36n9.63) is canned: these per-100-g facts for any name… */
    public static final String ESTIMATE_CANNED_ANSWER =
            "{\"basisUnit\":\"g\",\"kcal\":354,\"proteinG\":7.8,\"carbsG\":64.9,\"fatG\":9.9,"
                    + "\"fiberG\":21.1,\"sugarG\":3.2,\"saltG\":0.1,\"saturatedFatG\":3.1}";
    /** …except a name carrying this word, which gets an answer whose energy contradicts its macros. */
    public static final String ESTIMATE_IMPLAUSIBLE_NAME = "fakerosszbecsles";
    private static final String ESTIMATE_IMPLAUSIBLE_ANSWER =
            "{\"basisUnit\":\"g\",\"kcal\":50,\"proteinG\":5,\"carbsG\":10,\"fatG\":60}";
    private static final Pattern COOKED_PICK_LINE = Pattern.compile("^LINE (\\d+) said: (.*)$");
    private static final Pattern COOKED_PICK_CANDIDATE = Pattern.compile("^\\s+- ([0-9a-f-]{36}) \\|");

    /** Scripted workshop turn (mezo-92pb): {@code [fake-workshop:{json}]} payload returned verbatim. */
    private static final Pattern WORKSHOP_SENTINEL =
            Pattern.compile("\\[fake-workshop:(\\{.*})]", Pattern.DOTALL);

    /** Scripted recipe breakdown prose (mezo-bw3y): {@code [fake-recipe-fit:{json}]} planted in the
     *  RECIPE NAME (it appears in the prompt's user message). GREEDY — the payload nests objects.
     *  No sentinel -> prompt echo -> unparseable -> the prose service degrades to the deterministic
     *  envelope, which is exactly the LLM-failure path the ITs assert. */
    public static final Pattern RECIPE_FIT_SENTINEL =
            Pattern.compile("\\[fake-recipe-fit:(\\{.*})]", Pattern.DOTALL);

    /** Scripted meal-coach verdicts (mezo-mr4n): {@code [fake-meal-coach:{json}]} planted in a MEAL
     *  TITLE (it reaches the prompt through the meal's name). GREEDY — the payload nests a
     *  {@code meals[]} array of objects, so the match must run to the LAST brace. */
    public static final Pattern MEAL_COACH_SENTINEL =
            Pattern.compile("\\[fake-meal-coach:(\\{.*})]", Pattern.DOTALL);

    /** Scripted narrative (V2.2): {@code [fake-summary:…]} payload becomes the summary answer. */
    public static final Pattern SUMMARY_SENTINEL =
            Pattern.compile("\\[fake-summary:([^\\]]*)]", Pattern.DOTALL);

    /** Scripted consolidation prose (W3.2): {@code [fake-period:…]} planted in a source narrative
     *  (a daily-summary text for the weekly rung, a weekly rung's text for the monthly one — the
     *  same "plant it in what the gather renders" channel the memoir sentinel uses). */
    public static final Pattern PERIOD_SENTINEL =
            Pattern.compile("\\[fake-period:([^\\]]*)]", Pattern.DOTALL);

    /** Scripted hypotheses (V3.2): {@code [fake-hypotheses:<json-array>]} in the weekly context. */
    public static final Pattern HYPOTHESES_SENTINEL =
            Pattern.compile("\\[fake-hypotheses:(\\[.*?\\])]", Pattern.DOTALL);

    /** Scripted critique (V3.2): {@code [fake-critique:{…}]} planted in the hypothesis title. */
    public static final Pattern CRITIQUE_SENTINEL =
            Pattern.compile("\\[fake-critique:(\\{.*?\\})]", Pattern.DOTALL);

    /** Scripted revision (V3.2): {@code [fake-revise:{…}]} planted in the hypothesis title. */
    public static final Pattern REVISE_SENTINEL =
            Pattern.compile("\\[fake-revise:(\\{.*?\\})]", Pattern.DOTALL);

    /** mezo-r36n9: a critique with every verdict answered and passing. A JSON critique sentinel cannot
     *  sit inside a scripted revision (the two would nest), so a reworded title carries this token. */
    public static final String CRITIQUE_PASSES_EVERY_GATE = "[fake-critique-ok]";

    /** mezo-r36n9: scripts {@code HypothesisCardWordingService}'s answer from the card text; absent = no answer. */
    public static final Pattern WORDING_SENTINEL =
            Pattern.compile("\\[fake-wording:(\\{.*?\\})]", Pattern.DOTALL);

    /** Scripted text signal (Reflexió S1, mezo-eq85.1): {@code [[SIGNAL:{…}]]} in the entry text
     *  returns that JSON verbatim; without it the default below is a sure, mildly positive signal. */
    public static final Pattern SIGNAL_SENTINEL = Pattern.compile("\\[\\[SIGNAL:(.*?)]]", Pattern.DOTALL);

    /** Scripted quick notice (Reflexió S4, mezo-eq85.4): {@code [[NOTICE:{…}]]} planted in the
     *  entry text returns that JSON verbatim — the seam an IT uses to script a {@code newTestPlan}
     *  or a {@code hypothesisKey}. Without it the default answer below is a plain observation on
     *  the row the pre-screen already touched. */
    public static final Pattern NOTICE_SENTINEL = Pattern.compile("\\[\\[NOTICE:(.*?)]]", Pattern.DOTALL);

    /** mezo-eq85.4 fix round: an "empty/absent generation" from a real provider surfaces as a
     *  genuinely NULL answer (the {@code CompanionLlm} contract {@code SpringAiCompanionLlm.textOf}
     *  actually returns for a zero-text candidate) — distinct from {@link #EMPTY_ANSWER}'s "" case.
     *  Planted in the journal entry text, this lets an IT drive the quick-notice parser's null
     *  guard without a model. */
    public static final String NOTICE_NULL_ANSWER = "[fake-notice-null]";

    /** Scripted quarterly re-check verdict (S2, mezo-d6ivw.2 Task 5): {@code [[RECHECK:{…}]]}
     *  planted in the CONFIRMED row's own claim text (the marker's system prompt embeds it
     *  verbatim via "AZ ÁLLÍTÁS: …" — there is no per-call user text to script against, since
     *  {@code ObservationContextService.collect} may legitimately return ""). Without it the
     *  default answer below is a scripted "drift" — the un-scripted happy path an IT exercises. */
    public static final Pattern RECHECK_SENTINEL = Pattern.compile("\\[\\[RECHECK:(.*?)]]", Pattern.DOTALL);

    /** Reflexió S1: an entry carrying this string makes the extraction CALL blow up — the IT anchor
     *  for "a failing extraction never touches the journal entry it was triggered by". */
    public static final String SIGNAL_FAIL = "SIGNAL_FAIL";

    /** Mirror of CompanionMessageGenerator.MORNING_MARKER (feature/proactive) — a LITERAL, not an
     *  import: companion→proactive would be a NEW package cycle (feature_slices_are_cycle_free).
     *  Drift is caught loudly by CompanionMessageGeneratorIT (echo answer -> parse fails -> null row). */
    public static final String MORNING_MARKER_MIRROR = "REGGELI-ELIGAZITAS-FELADAT";

    /** Scripted morning message (companion-feed): {@code [fake-feed-morning:{…}]} planted via a
     *  check-in note (the snapshot renders check-in notes, so this is the established sentinel-
     *  planting channel). */
    public static final Pattern MORNING_SENTINEL =
            Pattern.compile("\\[fake-feed-morning:(\\{.*?\\})]", Pattern.DOTALL);

    /** Mirror of CompanionMessageGenerator.SLEEP_MARKER (feature/proactive) — a LITERAL, not an
     *  import: companion→proactive would be a NEW package cycle (feature_slices_are_cycle_free).
     *  Drift is caught loudly by CompanionMessageGeneratorIT (echo answer -> parse fails -> null row). */
    public static final String SLEEP_MARKER_MIRROR = "ALVAS-REAKCIO-FELADAT";

    /** Scripted sleep-reaction message (companion-feed): {@code [fake-feed-sleep:{…}]} planted via
     *  a check-in note (the snapshot renders check-in notes, so this is the established sentinel-
     *  planting channel). */
    public static final Pattern SLEEP_SENTINEL =
            Pattern.compile("\\[fake-feed-sleep:(\\{.*?\\})]", Pattern.DOTALL);

    /** Mirror of CompanionMessageGenerator.WEIGHT_MARKER (feature/proactive) — a LITERAL, not an
     *  import: same cycle rationale as {@link #SLEEP_MARKER_MIRROR}. */
    public static final String WEIGHT_MARKER_MIRROR = "SULY-REAKCIO-FELADAT";

    /** Scripted weight-reaction message (companion-feed): {@code [fake-feed-weight:{…}]} planted
     *  via a check-in note (same channel as {@link #SLEEP_SENTINEL}). */
    public static final Pattern WEIGHT_SENTINEL =
            Pattern.compile("\\[fake-feed-weight:(\\{.*?\\})]", Pattern.DOTALL);

    /** Mirror of CompanionMessageGenerator.PEOPLE_MARKER (feature/proactive) — a LITERAL, not an
     *  import: same cycle rationale as {@link #SLEEP_MARKER_MIRROR}. */
    public static final String PEOPLE_MARKER_MIRROR = "EMBEREK-ESZREVETEL-FELADAT";

    /** Emberek S6: {@code [fake-people-obs:…]} planted in the heti összesítésbe. */
    public static final Pattern PEOPLE_OBS_SENTINEL =
            Pattern.compile("\\[fake-people-obs:(.*?)]", Pattern.DOTALL);

    /** Mirror of WeeklySuggestionGenerator.WEEKLY_SUGGESTION_MARKER (feature/proactive) — a
     *  LITERAL, not an import (package-cycle rule; drift fails WeeklySuggestionGeneratorIT loudly). */
    public static final String WEEKLY_MARKER_MIRROR = "HETI-TERVJAVASLAT";

    /** Scripted weekly prose (W1): {@code [fake-weekly:…]} planted via a check-in note. */
    public static final Pattern WEEKLY_SENTINEL =
            Pattern.compile("\\[fake-weekly:([^\\]]*)]", Pattern.DOTALL);

    /** Mirror of AdviceProseGenerator.ADVICE_MARKER (feature/proactive) — a LITERAL, not an
     *  import: same cycle rationale as {@link #WEEKLY_MARKER_MIRROR}. Drift is caught by
     *  AdviceProseGeneratorIT's equality assertion against the real constant. */
    public static final String ADVICE_MARKER_MIRROR = "TANACS-KARTYA-FELADAT";

    /** Scripted advice prose (S4, mezo-d58h.4): {@code [fake-advice:…]} planted in a FACT is
     *  returned verbatim, so an IT can drive the number-guard and fallback paths. */
    public static final Pattern ADVICE_SENTINEL =
            Pattern.compile("\\[fake-advice:([^\\]]*)]", Pattern.DOTALL);

    /** The un-scripted advice answer — number-free on purpose, so the happy path passes the guard. */
    public static final String ADVICE_DEFAULT_ANSWER =
            "Látom, mi történt az elmúlt napokban. Kezdd egyetlen apró lépéssel még ma.";

    /** Scripted INVENTED number (S4): the sentinel itself is digit-free, so the number below
     *  appears nowhere in the call's grounding text and ProseNumberGuard genuinely rejects it. */
    public static final String ADVICE_INVENT_SENTINEL = "[fake-advice-invent]";

    public static final String ADVICE_UNGROUNDED_ANSWER = "Aludj ma 9999 órát.";

    /** Mirror of MemoirGenerator.MEMOIR_MARKER (feature/proactive) — LITERAL, cycle rule. */
    public static final String MEMOIR_MARKER_MIRROR = "HETI-MEMOIR-FELADAT";

    /** Scripted memoir (W2): {@code [fake-memoir:{…}]} planted via a daily-summary narrative.
     *  GREEDY since the v2 {@code anchors:[{index,note}]} shape nests objects (mezo-uajy) —
     *  the WEEKLY_REVIEW_SENTINEL precedent. */
    public static final Pattern MEMOIR_SENTINEL =
            Pattern.compile("\\[fake-memoir:(\\{.*})]", Pattern.DOTALL);

    /** Mirror of WeeklyReviewGenerator.WEEKLY_REVIEW_MARKER (feature/proactive) — LITERAL, cycle rule. */
    public static final String WEEKLY_REVIEW_MARKER_MIRROR = "HETI-ELEMZES-FELADAT";

    /** Scripted weekly review (mezo-p2tr): {@code [fake-review:{…}]} planted via a MEMOIR title
     *  (the gather renders it exactly once, unlike pattern/fact/life-event labels which repeat in
     *  the numbered HORGONY-JELÖLTEK listing — see WeeklyReviewGeneratorIT's class javadoc).
     *  GREEDY — the payload {@code {"dayNotes":[…]}} nests objects, so the match must run to the
     *  LAST brace. */
    public static final Pattern WEEKLY_REVIEW_SENTINEL =
            Pattern.compile("\\[fake-review:(\\{.*})]", Pattern.DOTALL);

    /** How DayReviewService's two prompts begin. */
    public static final String DAY_REVIEW_MARKER_MIRROR = "Egy fitness-app napi értékelő rétege vagy";

    /** Scripted day review: {@code [fake-day-review:{…}]} in something he logged that day, the last one wins. */
    public static final Pattern DAY_REVIEW_SENTINEL =
            Pattern.compile(".*\\[fake-day-review:(\\{.*?})]", Pattern.DOTALL);

    /** Mirror of DiagnosisGenerator.DIAGNOSIS_MARKER (feature/proactive) — LITERAL, cycle rule. */
    public static final String DIAGNOSIS_MARKER_MIRROR = "FARADTSAG-DIAGNOZIS-FELADAT";

    /** Scripted diagnosis (mezo-hqfi): {@code [fake-diagnosis:{…}]} planted in ANY candidate
     *  label — unlike the weekly gather, the diagnosis payload renders every candidate EXACTLY
     *  ONCE, so there is no duplicate-occurrence hazard wherever it is planted. GREEDY for the
     *  same nested-object reason as WEEKLY_REVIEW_SENTINEL. */
    public static final Pattern DIAGNOSIS_SENTINEL =
            Pattern.compile("\\[fake-diagnosis:(\\{.*})]", Pattern.DOTALL);

    /** Mirror of CompanionMessageGenerator.WINDOW_MARKER (feature/proactive) — LITERAL, cycle rule. */
    public static final String HEARTBEAT_MARKER_MIRROR = "NAPKOZBENI-JEGYZET-FELADAT";

    /** Scripted heartbeat prose (H1): {@code [fake-heartbeat:…]} planted via a check-in note. */
    public static final Pattern HEARTBEAT_SENTINEL =
            Pattern.compile("\\[fake-heartbeat:([^\\]]*)]", Pattern.DOTALL);

    /** Mirror of PredictionGenerator.PREDICTION_MARKER (feature/proactive) — LITERAL, cycle rule. */
    public static final String PREDICTION_MARKER_MIRROR = "HETI-PREDIKCIO-FELADAT";

    /** Scripted predictions JSON (P1): {@code [fake-prediction:{…}]} planted via a check-in note.
     *  GREEDY (unlike memoir) — the payload {@code {"predictions":[{…}]}} nests objects, so the
     *  match must run to the LAST brace, not the first. */
    public static final Pattern PREDICTION_SENTINEL =
            Pattern.compile("\\[fake-prediction:(\\{.*\\})]", Pattern.DOTALL);

    /** Mirror of ExperimentProposalGenerator.EXPERIMENT_MARKER (feature/proactive) — LITERAL, cycle rule. */
    public static final String EXPERIMENT_MARKER_MIRROR = "N1-KISERLET-FELADAT";

    /** Scripted experiments JSON (P2): {@code [fake-experiment:{…}]} planted via a check-in note.
     *  GREEDY like predictions — the payload {@code {"experiments":[{…}]}} nests objects. */
    public static final Pattern EXPERIMENT_SENTINEL =
            Pattern.compile("\\[fake-experiment:(\\{.*\\})]", Pattern.DOTALL);

    /** Mirror of SzakertokProposer.EXPERIMENT_MARKER (feature/character) — LITERAL, cycle rule. */
    public static final String SZAKERTOK_EXPERIMENT_MARKER_MIRROR = "SZAKERTOK-KISERLET-FELADAT";

    /** Scripted Szakértők experiment JSON: {@code [fake-szakertok-experiment:{…}]} planted in an opinion's text. */
    public static final Pattern SZAKERTOK_EXPERIMENT_SENTINEL =
            Pattern.compile("\\[fake-szakertok-experiment:(\\{.*})]", Pattern.DOTALL);

    /** Mirror of SzakertokProposer.PREDICTION_MARKER (feature/character) — LITERAL, cycle rule. */
    public static final String SZAKERTOK_PREDICTION_MARKER_MIRROR = "SZAKERTOK-JOSLAT-FELADAT";

    /** Scripted Szakértők prediction JSON: {@code [fake-szakertok-prediction:{…}]} planted in an opinion's text. */
    public static final Pattern SZAKERTOK_PREDICTION_SENTINEL =
            Pattern.compile("\\[fake-szakertok-prediction:(\\{.*})]", Pattern.DOTALL);

    /** The first „[claimId] expert:” line of the Szakértők payload — the un-scripted default grounds on it. */
    private static final Pattern SZAKERTOK_FIRST_OPINION =
            Pattern.compile("\\[([0-9a-f]{8}-[0-9a-f-]{27})] (\\w+):");

    /** The first measurable value of the Szakértők payload („sleep_quality (alvásminőség): 11 nap”). */
    private static final Pattern SZAKERTOK_FIRST_METRIC =
            Pattern.compile("(?m)^(sleep_avg|sleep_quality|energy) \\(");

    /** Mirror of ChallengeGenerator.CHALLENGE_MARKER (feature/proactive) — LITERAL, cycle rule. */
    public static final String CHALLENGE_MARKER_MIRROR = "EDZES-KIHIVAS-FELADAT";

    /** Scripted challenges JSON: {@code [fake-challenge:{…}]} planted via a check-in note.
     *  GREEDY like predictions/experiments — the payload {@code {"challenges":[{…}]}} nests objects. */
    public static final Pattern CHALLENGE_SENTINEL =
            Pattern.compile("\\[fake-challenge:(\\{.*\\})]", Pattern.DOTALL);

    /** Mirror of BoopPrompts.MARKER (feature/boop) — LITERAL, cycle rule (boop is a leaf feature;
     *  nothing imports it back). Drift is caught by BoopVerdictWriterIT's canned-answer assertions. */
    public static final String BOOP_BRIEF_MARKER_MIRROR = "BOOP_BRIEF_V1";
    /** Mirror of NightReviewWriter.MARKER (feature/boop, mezo-r36n9.595) — LITERAL, cycle rule. */
    public static final String BOOP_NIGHT_MARKER_MIRROR = "BOOP_NIGHT_V1";
    /** Mirror of EventScoringService.MARKER (feature/capacity, B7 K1) — LITERAL, cycle rule. */
    public static final String CAPACITY_SCORE_MARKER_MIRROR = "CAPACITY_EVENT_SCORE_V1";
    /** Capacity event scoring: planted in an event title → the answer comes after {@link #CAPACITY_SLOW_MS}
     *  (the background-scoring ITs prove the day read never waits for the model). */
    public static final String CAPACITY_SLOW = "[fake-slow]";
    public static final long CAPACITY_SLOW_MS = 3000;
    /** Boop brief: planted in the day's intention creed → a non-JSON answer (rule fallback path). */
    public static final String BOOP_JUNK = "[fake-boop-junk]";
    /** Boop brief: planted in the creed → a JSON object carrying ONLY {@code alvas} (per-field fallback). */
    public static final String BOOP_PARTIAL = "[fake-boop-partial]";
    /** Mirrors of DayCloseLineWriter.DAY_MARKER / CHECKIN_MARKER (feature/dayclose) — LITERAL, cycle rule (the
     *  adapter depends on dayclose's port only). Drift is caught by DayCloseApiIT's call-count assertions. */
    public static final String DAY_LINE_MARKER_MIRROR = "BOOP_DAY_LINE_V1";
    public static final String CHECKIN_LINE_MARKER_MIRROR = "BOOP_CHECKIN_LINE_V1";
    /** Boop's canned one-liners (B3): one sentence, Hungarian, Boop voice. */
    public static final String DAY_LINE_CANNED_ANSWER = "Részben sikerült a cél, és este is maradt energiád — pihenj jól.";
    public static final String CHECKIN_LINE_CANNED_ANSWER = "Délutánra feljebb ment az energiád, mint reggel volt.";

    /** Mirror of penz SmsPrompt.MARKER (Boop Pénz L4, mezo-r36n9.102) — LITERAL, like the day-close mirrors. */
    public static final String PENZ_SMS_MARKER_MIRROR = "BOOP_PENZ_SMS_V1";
    /** Scripts the SMS parse: {@code [fake-penz-sms:<base64 of the JSON answer>]} anywhere in the SMS text. */
    private static final Pattern PENZ_SMS_SCRIPT = Pattern.compile("\\[fake-penz-sms:([A-Za-z0-9+/=]+)]");
    /** The unscripted parse reads the first forint figure of the SMS text: {@code -15 500 HUF} → 15500. */
    private static final Pattern PENZ_SMS_HUF = Pattern.compile("SMS text:.*?(\\d{1,3}(?:[ .]\\d{3})+|\\d+)\\s?(?:HUF|Ft)\\b",
            Pattern.DOTALL);
    public static final String PENZ_SMS_MERCHANT = "Fake Bolt";
    public static final String PENZ_SMS_CATEGORY = "Élelmiszer";
    private final java.util.concurrent.atomic.AtomicInteger penzSmsCalls = new java.util.concurrent.atomic.AtomicInteger();
    public int penzSmsCallCount() { return penzSmsCalls.get(); }

    /** Mirror of {@code PortraitPrompt.MARKER} ("Mit tud rólam Boop", mezo-r36n9.319) — LITERAL, like the other mirrors. */
    public static final String PORTRAIT_PROMPT_MARKER_MIRROR = "[[PORTRAIT]]";
    /** A fact text carrying this makes the portrait answer non-JSON garbage (the degrade tests). */
    public static final String PORTRAIT_GARBAGE = "[[PORTRAIT-GARBAGE]]";
    /** The fixed portrait paragraph of the unscripted answer. */
    public static final String PORTRAIT_CANNED_TEXT =
            "Úgy látom, a rendszeresség fontos neked. Az edzés és az étkezés is a napod fix része. Büszke lehetsz a kitartásodra.";
    /** One fact line of the portrait user message: {@code FACT <uuid> | <category> | <text>}. */
    private static final Pattern PORTRAIT_FACT_LINE =
            Pattern.compile("(?m)^FACT ([0-9a-fA-F-]{36}) \\| (health|train|fuel|life) \\|");
    private final java.util.concurrent.atomic.AtomicInteger portraitCalls = new java.util.concurrent.atomic.AtomicInteger();
    private volatile String lastPortraitUserMessage;
    public int portraitCallCount() { return portraitCalls.get(); }
    public String lastPortraitUserMessage() { return lastPortraitUserMessage; }

    /** The canned portrait: the fixed text and ONE group per topic holding that topic's fact ids. */
    private String portraitAnswer(String userMessage) {
        if (userMessage.contains(PORTRAIT_GARBAGE)) {
            return "Sajnálom, ezt most nem tudom JSON-ban megadni.";
        }
        java.util.Map<String, java.util.List<String>> byTopic = new java.util.LinkedHashMap<>();
        var matcher = PORTRAIT_FACT_LINE.matcher(userMessage);
        while (matcher.find()) {
            byTopic.computeIfAbsent(matcher.group(2), k -> new java.util.ArrayList<>()).add(matcher.group(1));
        }
        String groups = byTopic.entrySet().stream()
                .map(e -> "{\"topic\":\"" + e.getKey() + "\",\"name\":\"Teszt " + e.getKey()
                        + "\",\"art\":\"ikon-facts\",\"factIds\":[\""
                        + String.join("\",\"", e.getValue()) + "\"]}")
                .collect(java.util.stream.Collectors.joining(","));
        return "{\"text\":\"" + PORTRAIT_CANNED_TEXT + "\",\"groups\":[" + groups + "]}";
    }

    /** Mirror of penz DigestPrompt.MARKER (Boop Pénz L6, mezo-r36n9.104) — LITERAL, like the SMS mirror. */
    public static final String PENZ_DIGEST_MARKER_MIRROR = "BOOP_PENZ_DIGEST_V1";
    /** Scripts the digest answer: {@code [fake-penz-digest:<base64 of the JSON answer>]} anywhere in the user message. */
    private static final Pattern PENZ_DIGEST_SCRIPT = Pattern.compile("\\[fake-penz-digest:([A-Za-z0-9+/=]+)]");
    /** Mirrors DigestPrompt.STORY_PREFIX + the kind; a story header is always a line of its own. */
    private static final Pattern PENZ_DIGEST_STORY = Pattern.compile("(?m)^STORY id=(\\S+) kind=(holding|fx|rates)$");
    /** The first FIGURES line of a story: {@code - Hatás: −18 400 Ft (a te részeden)}. */
    private static final Pattern PENZ_DIGEST_EFFECT = Pattern.compile("(?m)^- Hatás: (.+?) \\(");
    private final java.util.concurrent.atomic.AtomicInteger penzDigestCalls = new java.util.concurrent.atomic.AtomicInteger();
    public int penzDigestCallCount() { return penzDigestCalls.get(); }

    /** Mirror of penz WeeklyReviewPrompt.MARKER (mezo-r36n9.120) — LITERAL, like the digest mirror. */
    public static final String PENZ_WEEKLY_MARKER_MIRROR = "BOOP_PENZ_WEEKLY_V1";
    /** Scripts the weekly answer: {@code [fake-penz-weekly:<base64 of the JSON answer>]} anywhere in the user message. */
    private static final Pattern PENZ_WEEKLY_SCRIPT = Pattern.compile("\\[fake-penz-weekly:([A-Za-z0-9+/=]+)]");
    /** Mirrors WeeklyReviewPrompt.SECTION_PREFIX; a section header is always a line of its own. */
    private static final Pattern PENZ_WEEKLY_SECTION = Pattern.compile("(?m)^SECTION sleeve=(short|mid|long)$");
    /** Mirrors WeeklyReviewPrompt.STORY_OPEN: the first story fence after a section header. */
    private static final Pattern PENZ_WEEKLY_STORY = Pattern.compile("(?m)^<<<STORY id=([A-Za-z0-9_-]+) kind=");
    private final java.util.concurrent.atomic.AtomicInteger penzWeeklyCalls = new java.util.concurrent.atomic.AtomicInteger();
    /** An IT scripts the next weekly answers here (null = the clean default or the base64 sentinel). */
    private final java.util.concurrent.atomic.AtomicReference<String> penzWeeklyScript = new java.util.concurrent.atomic.AtomicReference<>();
    private volatile String lastPenzWeeklyUserMessage;
    public int penzWeeklyCallCount() { return penzWeeklyCalls.get(); }
    public void scriptPenzWeekly(String rawAnswer) { penzWeeklyScript.set(rawAnswer); }
    public String lastPenzWeeklyUserMessage() { return lastPenzWeeklyUserMessage; }

    /** Mirrors of the mail prompts' MARKERs (Boop Levél, mezo-r36n9.38) — LITERAL, like the Pénz mirrors. */
    public static final String MAIL_CLASSIFY_MARKER_MIRROR = "BOOP_MAIL_CLASSIFY_V1";
    public static final String MAIL_SCORE_MARKER_MIRROR = "BOOP_MAIL_SCORE_V1";
    public static final String MAIL_SCREEN_MARKER_MIRROR = "BOOP_MAIL_SCREEN_V1";
    /** Mirrors {@code FollowUpSuggester.MARKER} (the fake must not depend on the service). */
    public static final String FOLLOW_UPS_MARKER_MIRROR = "BOOP_FOLLOW_UPS_V1";
    /** Mirrors {@code CouncilAttribution.MARKER}. */
    public static final String COUNCIL_MARKER_MIRROR = "BOOP_COUNCIL_ATTRIBUTION_V1";
    /** Mirrors {@code AnswerAttribution.MARKER}. */
    public static final String ANSWER_ATTRIBUTION_MARKER_MIRROR = "BOOP_ANSWER_ATTRIBUTION_V2";
    /** Scripts a mail answer: {@code [fake-mail:<base64 of the answer>]} anywhere in the user message. */
    private static final Pattern MAIL_SCRIPT = Pattern.compile("\\[fake-mail:([A-Za-z0-9+/=]+)]");
    /** Mirrors ScorePrompt's candidate fence header {@code <<<MAIL id=<uuid>}. */
    private static final Pattern MAIL_CANDIDATE = Pattern.compile("(?m)^<<<MAIL id=([0-9a-fA-F-]{36})$");
    /** The unscripted classification: valid and validator-clean (rest group, no date, no amount). */
    public static final String MAIL_CLASSIFY_CANNED_ANSWER = """
            {"group":"rest","category":"hírlevél","title":"Teszt levél","summary":"Ez a teszt-modell összefoglalója.",\
            "dueAt":null,"validUntil":null,"amount":null,"currency":null,"carrier":null,"parcelState":null}""";
    public static final String MAIL_SCREEN_CANNED_ANSWER = "{\"flagged\":false,\"reason\":\"\"}";
    private final java.util.concurrent.atomic.AtomicInteger mailClassifyCalls = new java.util.concurrent.atomic.AtomicInteger();
    private final java.util.concurrent.atomic.AtomicInteger mailScoreCalls = new java.util.concurrent.atomic.AtomicInteger();
    private final java.util.concurrent.atomic.AtomicInteger mailScreenCalls = new java.util.concurrent.atomic.AtomicInteger();
    public int mailClassifyCallCount() { return mailClassifyCalls.get(); }
    public int mailScoreCallCount() { return mailScoreCalls.get(); }
    public int mailScreenCallCount() { return mailScreenCalls.get(); }

    private static String mailAnswer(String userMessage, String canned) {
        Matcher scripted = MAIL_SCRIPT.matcher(userMessage);
        if (scripted.find()) {
            return new String(Base64.getDecoder().decode(scripted.group(1)), StandardCharsets.UTF_8);
        }
        return canned;
    }

    /** The unscripted score: every candidate id of the prompt, score 5, a fixed Hungarian line. */
    private static String mailScoreAnswer(String userMessage) {
        Matcher scripted = MAIL_SCRIPT.matcher(userMessage);
        if (scripted.find()) {
            return new String(Base64.getDecoder().decode(scripted.group(1)), StandardCharsets.UTF_8);
        }
        StringBuilder sb = new StringBuilder("[");
        Matcher c = MAIL_CANDIDATE.matcher(userMessage);
        while (c.find()) {
            if (sb.length() > 1) {
                sb.append(',');
            }
            sb.append("{\"id\":\"").append(c.group(1)).append("\",\"score\":5,\"why\":\"Teszt indoklás.\"}");
        }
        return sb.append(']').toString();
    }

    /** Mirror of penz ProposalPrompt.MARKER (Boop Pénz L7, mezo-r36n9.105) — LITERAL, like the digest mirror. */
    public static final String PENZ_PROPOSAL_MARKER_MIRROR = "BOOP_PENZ_PROPOSAL_V1";
    /** The unscripted proposal narration: valid, validator-clean (no number, no product name, no boundary word). */
    public static final String PENZ_PROPOSAL_CANNED_ANSWER = """
            {"summary":"Ez a teszt-modell összefoglalója a felosztásról.",\
            "sleeves":[{"sleeve":"short","why":"A teszt-modell indoklása a rövid rekeszhez."},\
            {"sleeve":"mid","why":"A teszt-modell indoklása a középtávú rekeszhez."},\
            {"sleeve":"long","why":"A teszt-modell indoklása a hosszú rekeszhez."}],\
            "uncertainty":"Ez a teszt-modell válasza, a termékeket valójában nem vizsgálta."}""";
    private final java.util.concurrent.atomic.AtomicInteger penzProposalCalls = new java.util.concurrent.atomic.AtomicInteger();
    /** An IT scripts the next proposal answers here (null = the canned answer); a blank script = the model failed. */
    private final java.util.concurrent.atomic.AtomicReference<String> penzProposalScript = new java.util.concurrent.atomic.AtomicReference<>();
    private volatile String lastPenzProposalUserMessage;
    public int penzProposalCallCount() { return penzProposalCalls.get(); }
    public void scriptPenzProposal(String rawAnswer) { penzProposalScript.set(rawAnswer); }
    public String lastPenzProposalUserMessage() { return lastPenzProposalUserMessage; }

    /** Default night evaluation: valid, no digit in it, so it passes the number guard of any night. */
    public static final String BOOP_NIGHT_CANNED_ANSWER = """
            {"headline":"Rövid, de nyugodt éjszaka volt",
             "paragraphs":["Kevesebbet aludtál, mint amennyire szükséged van, és ez már nem az első ilyen éjszaka a héten.",
                           "Az éjszaka első felében jött a mély alvás java, utána keveset ébredtél, és a pulzusod nyugodt volt.",
                           "Lehet, hogy a késői lefekvés rövidítette meg az éjszakát. Délután hamarabb elfáradhatsz a szokásosnál."],
             "tonight":"Ma este tedd le hamarabb a telefont, és feküdj le időben.",
             "before":"Későn, a szokásosnál később kerültél ágyba, ez közrejátszhatott abban, hogy rövid lett az éjszaka."}""";

    private final java.util.concurrent.ConcurrentLinkedDeque<String> boopNightScript =
        new java.util.concurrent.ConcurrentLinkedDeque<>();
    private final java.util.concurrent.atomic.AtomicInteger boopNightCalls = new java.util.concurrent.atomic.AtomicInteger();
    /** The next answers, one each; an empty script answers {@link #BOOP_NIGHT_CANNED_ANSWER}. */
    public void scriptBoopNight(String... answers) {
        boopNightScript.clear();
        boopNightScript.addAll(List.of(answers));
        boopNightCalls.set(0);
    }
    public int boopNightCallCount() { return boopNightCalls.get(); }

    /** Default Boop brief answer — valid, complete, Hungarian, Boop voice. */
    public static final String BOOP_CANNED_ANSWER = """
            {"forma":{"headline":"Jó formában vagy","sentence":"Kipihented magad, ma bírni fogod a terhelést."},
             "alvas":{"headline":"Jól aludtál","sentence":"Hét és fél óra alvás, a mélyalvásod is rendben van."},
             "mozgas":{"headline":"Még korán van","sentence":"A nap nagy része még előtted, lesz idő sétálni."},
             "fuel":{"headline":"Jó ütemben eszel","sentence":"A reggeli megvolt, így tartsd."},
             "pulzus":{"headline":"Nyugodt a szíved","sentence":"A nyugalmi pulzusod a szokásos alatt van. Ez jó jel."},
             "brief":[{"text":"Hét és fél órát aludtál, ez jó alap a naphoz.","link":"sleep"},
                      {"text":"A szíved nyugodt.","link":"heart"},
                      {"text":"Este edzés vár rád.","link":"day"}],
             "tonightTip":"Ma este fél tizenegy körül bújj ágyba.",
             "nextMealTip":"Ebédnél egyél egy nagyobb adag fehérjét."}""";

    /** Mirror of PlacementEngine.SYSTEM_PROMPT_MARKER (feature/fuel) — LITERAL, not an import,
     *  same drift-safety rationale as every other mirror here. */
    public static final String STACK_PLACEMENT_MARKER_MIRROR = "KAMRA-ELHELYEZES-FELADAT";

    /** Scripted stack placement (mezo-vx9v): {@code [fake-stack-placement:{…}]} planted in the
     *  pantry item NAME (the prompt's user message). Default = one valid minimal placement so
     *  the un-scripted happy path still resolves via the LLM branch (source="llm"). */
    public static final Pattern STACK_PLACEMENT_SENTINEL =
            Pattern.compile("\\[fake-stack-placement:(\\{.*}|[^\\]]*)]", Pattern.DOTALL);

    /** Mirror of SlotPlanEvaluationService.SYSTEM_PROMPT_MARKER (feature/fuel) — LITERAL, not an
     *  import, same drift-safety rationale as every other mirror here. */
    public static final String SLOT_PLAN_MARKER_MIRROR = "SLOT-TERV-ERTEKELES";

    /** Scripted slot-plan evaluation (mezo-7102): {@code [fake-slot-plan:{…}]} planted in a SLOT
     *  LABEL (the prompt's user message). Default = one valid minimal 'ok' verdict so the
     *  un-scripted happy path still resolves via the LLM branch. */
    public static final Pattern SLOT_PLAN_SENTINEL =
            Pattern.compile("\\[fake-slot-plan:(\\{.*}|[^\\]]*)]", Pattern.DOTALL);

    /** Meso plan generator (wizard redesign): greedy `[fake-meso-plan:{json}]` planted in goalText;
     *  default = a valid empty-days answer so the frames stay deterministic and llmUsed is true. */
    public static final Pattern MESO_PLAN_SENTINEL =
            Pattern.compile("\\[fake-meso-plan:(\\{.*}|[^\\]]*)]", Pattern.DOTALL);

    /** Scripted habit suggestions (mezo-n5e9.3): {@code [fake-habit-suggest:[…]]} planted via the
     *  request's {@code hint} (the ONLY unvalidated-echo channel left into the adapter's context —
     *  {@code chainKey} is now checked against the user's real chain keys before being echoed at
     *  all, so an unknown value never reaches the prompt text to be sentinel-matched). {@code hint}
     *  carries a contract {@code @Size(max = 200)}, so payloads must stay compact; {@link
     *  #SUGGEST_COUNT_SENTINEL} is the compact alternative for multi-item scripts. GREEDY array
     *  alternative, PLUS a raw-text fallback alternative so a
     *  deliberately broken payload (e.g. {@code [fake-habit-suggest:not-json]}) still matches and
     *  reaches the caller's JSON parser verbatim, exercising the degrade-to-empty path instead of
     *  silently falling through to the default. Default = one valid minimal suggestion so the
     *  un-scripted happy path still resolves via the LLM branch. */
    public static final Pattern SUGGEST_SENTINEL =
            Pattern.compile("\\[fake-habit-suggest:(\\[.*\\]|[^\\]]*)]", Pattern.DOTALL);

    /** Scripted life-goal proposal (mezo-iizd): {@code [fake-lifegoal-propose:{…}]} planted in the
     *  request WHYTEXT (title is capped at 120 chars by the contract, too tight for a scripted JSON
     *  payload — whyText's 600-char cap has room). Greedy object alternative + raw-text fallback (a
     *  broken payload exercises the degrade-to-template path). Default = one valid minimal proposal. */
    public static final Pattern LIFEGOAL_PROPOSE_SENTINEL =
            Pattern.compile("\\[fake-lifegoal-propose:(\\{.*}|[^\\]]*)]", Pattern.DOTALL);
    /** mezo-qw37.6: proves {@code LifeGoalProposeLlmAdapter} renders its system prompt through
     *  {@code PromptPersona} before calling out. The generic {@link #SYSTEM_ECHO_SENTINEL} cannot
     *  serve this site — echoing the RAW prompt as the answer is unparseable JSON, so the adapter
     *  would degrade to {@code Optional.empty()} and swallow the evidence. This sentinel instead
     *  returns the VALID default proposal with the prompt's FIRST LINE (the persona sentence)
     *  carried in {@code frameNote} — the one field the adapter passes through untouched. Planted
     *  in {@code whyText}, like the scripting sentinel above. */
    public static final String LIFEGOAL_PROPOSE_SYSTEM_ECHO = "[fake-lifegoal-system-echo]";
    public static final String LIFEGOAL_PROPOSE_DEFAULT =
            "{\"dimension\":\"health\",\"secondaryDimension\":\"accomplishment\",\"frame\":\"extrinsic\","
            + "\"frameNote\":\"FAKE-KERET\",\"reframedWhy\":\"Erős, egészséges test.\","
            + "\"pillars\":[{\"catalogId\":\"sleep_duration\",\"label\":\"Alvás\",\"kind\":\"average\",\"skillKey\":\"recovery\","
            + "\"weight\":2,\"threshold\":7.0,\"comparator\":\"gte\"}],"
            + "\"obstacles\":[\"Röpi-szezon\"],\"plans\":[{\"ha\":\"röpi-edzést logolsz\",\"akkor\":\"másnap laza kocogás\","
            + "\"triggerSource\":\"sport_session_logged\",\"delayHours\":10}]}";

    /** Canned meso end-of-run review (mezo-meyc.3) — plain Hungarian prose, exactly the shape the
     *  real generator persists into {@code mesocycle_report.ai_eval}. A CONSTANT (not an echo) so
     *  {@code MesoReviewGeneratorIT} can assert the narrative landed verbatim. Error injection rides
     *  the shared {@link #FAIL_COMPLETE} sentinel, planted via the run TITLE. */
    public static final String MESO_REVIEW_ANSWER =
            "Ez a futam következetes volt: a heti volumen emelkedett, az alvás pedig stabil maradt. "
                    + "A stressz a futam vége felé megugrott, és ugyanott esett vissza az "
                    + "étkezés-lefedettség is. A következő futamban érdemes lehet a deload-hetet "
                    + "előbb betervezni.";

    /** Scripted meso review (mezo-meyc.3): {@code [fake-meso-review:…]} planted in the run TITLE
     *  (the payload's first line), so an IT can both script the answer AND prove the assembled
     *  prompt genuinely reached the port. */
    public static final Pattern MESO_REVIEW_SENTINEL =
            Pattern.compile("\\[fake-meso-review:([^\\]]*)]", Pattern.DOTALL);

    /** Planted in the run TITLE, returns the ASSEMBLED USER PAYLOAD verbatim — the only way an IT can
     *  assert what the generator actually sent (e.g. that the metric legend is present and precedes the
     *  data blocks). The default-branch echo idiom (§ "prompt assembly is assertable"), applied to a
     *  marker branch that otherwise answers canned text; the fake stays STATELESS — no prompt recorder.
     *  Checked BEFORE {@link #MESO_REVIEW_SENTINEL}, which needs a colon and so cannot match this. */
    public static final String MESO_REVIEW_ECHO = "[fake-meso-review-echo]";

    /** Compact companion to {@link #SUGGEST_SENTINEL}: {@code [fake-habit-suggest-count:N]}
     *  generates N valid suggestions server-side (fixed skillKey/chainKey/xp) instead of the
     *  caller spelling out N JSON objects — the only way to stay under {@code hint}'s 200-char cap
     *  for an over-cap (N > max-suggestions) script. */
    public static final Pattern SUGGEST_COUNT_SENTINEL =
            Pattern.compile("\\[fake-habit-suggest-count:(\\d+)]");

    /** W4.3 (mezo-b3pp.17): literal mirror of {@code ProfileAssembler.PROFILE_MARKER} — importing
     *  the constant would be a boundary-crossing import from the llm package into a feature
     *  subpackage's service; {@code ProfileAssemblerIT} pins the two strings together. */
    private static final String PROFILE_MARKER_MIRROR = "ROLAD-TANULTAM";

    /** Scripted graph edge structuring (W2.2): [fake-graph-edges:[…]] planted in the node title. */
    public static final Pattern GRAPH_EDGES_SENTINEL =
            Pattern.compile("\\[fake-graph-edges:(\\[.*?])]", Pattern.DOTALL);

    /** Scripted BROKEN graph edge answer (W2.2): unlike a plain missing sentinel (which degrades
     *  to the valid-but-empty {@code "[]"}), this forces {@link GraphEdgeStructurer} to genuinely
     *  fail JSON parsing — the answer has matching brackets (so the caller's bracket-slice finds a
     *  candidate substring) but invalid syntax inside them, so ITs can exercise the catch-and-log
     *  path instead of the "empty answer" path. */
    public static final String GRAPH_EDGES_BROKEN = "[fake-graph-edges-broken]";

    /** Scripted life-event extraction (W2.3): [fake-life-events:[…]] planted in the day's narrative. */
    public static final Pattern LIFE_EVENTS_SENTINEL =
            Pattern.compile("\\[fake-life-events:(\\[.*])]", Pattern.DOTALL);

    /** Scripted BROKEN life-event answer (W2.3) — matching brackets, invalid JSON inside, so ITs
     *  exercise the catch-and-log degrade instead of the "empty answer" path. */
    public static final String LIFE_EVENTS_BROKEN = "[fake-life-events-broken]";

    /** Scripted people-extraction (S4, mezo-06o0.3): a [fake-people:{json}] planted in the
     *  narrative is returned verbatim; no sentinel → "{}" (üres éjszaka). */
    public static final Pattern PEOPLE_SENTINEL =
            Pattern.compile("\\[fake-people:(\\{.*})]", Pattern.DOTALL);
    public static final String PEOPLE_BROKEN = "[fake-people-broken]";

    /** Scripted season proposal (W5.3): [fake-season:[…]] planted in a month rung's text (the
     *  gather renders every rung verbatim, so that is this pipeline's sentinel-planting channel). */
    public static final Pattern SEASON_SENTINEL =
            Pattern.compile("\\[fake-season:(\\[.*])]", Pattern.DOTALL);

    /** Scripted BROKEN season answer (W5.3) — matching brackets, invalid JSON inside, so ITs
     *  exercise the catch-and-log degrade instead of the "empty answer" path. */
    public static final String SEASON_BROKEN = "[fake-season-broken]";

    /** Call counter (W2.2): lets ITs assert the LLM-call guarantees (emptiness gate, no re-call on
     *  re-confirm) rather than only their edge-count side effects — {@code llm_log_history} is
     *  written only by the REAL {@code GeminiCompanionLlm} adapter's {@code recorded(...)} wrapper,
     *  never by this fake, so it cannot serve as the call-count oracle under {@code companion-fake}. */
    private final java.util.concurrent.atomic.AtomicInteger feedSmartCalls = new java.util.concurrent.atomic.AtomicInteger();
    public int feedSmartCallCount() { return feedSmartCalls.get(); }

    /** Boop B3 day-close / check-in line calls that reached the model (the forced failure included). */
    private final java.util.concurrent.atomic.AtomicInteger dayCloseLineCalls = new java.util.concurrent.atomic.AtomicInteger();
    public int dayCloseLineCallCount() { return dayCloseLineCalls.get(); }

    /** Capacity event-score calls (B7 K1): ITs assert the score cache (same hash → no new call). */
    private final java.util.concurrent.atomic.AtomicInteger capacityScoreCalls = new java.util.concurrent.atomic.AtomicInteger();
    public int capacityScoreCallCount() { return capacityScoreCalls.get(); }

    /** Boop brief calls (mezo-r36n9.7): ITs assert the brief cache (same input hash → no new LLM call). */
    private final java.util.concurrent.atomic.AtomicInteger boopBriefCalls = new java.util.concurrent.atomic.AtomicInteger();
    public int boopBriefCallCount() { return boopBriefCalls.get(); }
    /** Concurrency ITs (mezo-r36n9.7): every Boop brief call waits at this barrier (10 s cap) so
     *  two racing requests are both past their "no row yet" read before either writes; null = off. */
    private volatile java.util.concurrent.CyclicBarrier boopBriefBarrier;
    public void holdBoopBriefCalls(java.util.concurrent.CyclicBarrier barrier) { boopBriefBarrier = barrier; }

    private final java.util.concurrent.atomic.AtomicInteger completeCallCount =
            new java.util.concurrent.atomic.AtomicInteger();
    private volatile List<Turn> lastMemoryRewriteHistory = List.of();
    /** mezo-xlvr: the last user message that reached {@link #complete}, so an IT can assert a
     *  prompt-assembly detail (e.g. that the cross-talk peer stances reached the prompt) without
     *  needing a dedicated sentinel/echo for every such detail. */
    private volatile String lastUserMessage;
    /** mezo-lghn: EVERY user message that reached {@link #complete}, in call order — the konzílium
     *  rounds make several calls per run, so an IT that must assert about an EARLIER call's prompt
     *  (e.g. that the chair's dossier block did NOT reach the Szkeptikus) cannot use
     *  {@link #lastUserMessage}, which the next call overwrites. Same channel, same intent: no
     *  per-detail sentinel. */
    private final List<String> userMessages = new java.util.concurrent.CopyOnWriteArrayList<>();
    private final List<String> systemPrompts = new java.util.concurrent.CopyOnWriteArrayList<>();
    private final List<String> recoveryProposalPrompts = new java.util.concurrent.CopyOnWriteArrayList<>();

    /** Scripted recovery integration tests can verify each provider request's actual cap. */
    public List<String> recoveryProposalPrompts() { return List.copyOf(recoveryProposalPrompts); }
    /** mezo-rj214.7 final fix wave: the {@link io.mrkuhne.mezo.techcore.security.LlmActorContext}
     *  actor visible on the CALLING thread at the advisor's corrective-retry call — {@code
     *  llm_log_history.created_by} is not observable under this profile (see the "Call counter"
     *  javadoc above), so this is the substitute oracle for "was the acting user actually re-bound
     *  before the deferred advisor round ran". S9.8 (mezo-rj214.7, mezo-rj214.5) moved the capture
     *  point from the (now offline-only) verdict-check call onto the retry call itself — the chain
     *  still makes exactly that LLM call on the corrective round, tool-carrying or not, so it is
     *  detected the same stateless way {@link #VIOLATE_ONCE}/{@link #ACTION_CLAIM_ONCE} detect a
     *  retry round: {@link AdvisorRetry#RETRY_MARKER} present in the prompt half that round
     *  actually rewrites. Note for a future author: this oracle now fires ONLY on a turn that
     *  actually violates and retries — before S9.8 it fired on the (then-unconditional) judge call
     *  every turn made, violating or not. Re-pointing it at a clean fixture silently loses the S9.6
     *  actor-rebinding invariant this field exists to protect, since a clean turn never reaches the
     *  retry round at all now. */
    private volatile UUID lastAdvisorRetryActor;

    public int completeCallCount() {
        return completeCallCount.get();
    }

    public List<Turn> lastMemoryRewriteHistory() {
        return List.copyOf(lastMemoryRewriteHistory);
    }

    /** mezo-r36n9.313: per chat-answer call, how many of the turn's photos rode its user message. */
    private final List<Integer> turnPhotos = new java.util.concurrent.CopyOnWriteArrayList<>();
    /** Mirror of PhotoNoteWriter.MARKER — a LITERAL (BoopChatPhotosIT asserts equality). */
    public static final String PHOTO_NOTE_MARKER_MIRROR = "BOOP_PHOTO_NOTE_V1";

    /** mezo-r36n9.314: per answering call, the name of the file in view ("" when none) and whether it went as a PDF. */
    private final List<String> turnDocuments = new java.util.concurrent.CopyOnWriteArrayList<>();
    public static final String FILE_NOTE_MARKER_MIRROR = "BOOP_FILE_NOTE_V1";

    public List<String> turnDocuments() {
        return List.copyOf(turnDocuments);
    }

    private void recordDocument(String userMessage) {
        var doc = TurnImages.current().documentFor(userMessage);
        turnDocuments.add(doc == null ? "" : doc.name() + (doc.pdf() != null ? "|pdf" : "|text"));
    }

    public List<Integer> turnPhotos() {
        return List.copyOf(turnPhotos);
    }

    public String lastUserMessage() {
        return lastUserMessage;
    }

    public UUID lastAdvisorRetryActor() {
        return lastAdvisorRetryActor;
    }

    /** The instructions of the same calls as {@link #userMessages()}, in the same order. */
    public List<String> systemPrompts() {
        return List.copyOf(systemPrompts);
    }

    public List<String> userMessages() {
        return List.copyOf(userMessages);
    }

    private final java.util.Map<String, java.util.UUID> feedActors = new java.util.concurrent.ConcurrentHashMap<>();
    public java.util.UUID feedActor(String kind) { return feedActors.get(kind); }

    /** The bank-SMS parse: a scripted answer, else a debit of the first forint figure, else not a transaction. */
    private static String penzSmsAnswer(String userMessage) {
        Matcher scripted = PENZ_SMS_SCRIPT.matcher(userMessage);
        if (scripted.find()) {
            return new String(Base64.getDecoder().decode(scripted.group(1)), StandardCharsets.UTF_8);
        }
        Matcher huf = PENZ_SMS_HUF.matcher(userMessage);
        if (!huf.find()) {
            return "{\"is_transaction\":false}";
        }
        String amount = huf.group(1).replaceAll("[^0-9]", "");
        return "{\"is_transaction\":true,\"direction\":\"debit\",\"amount\":" + amount
                + ",\"currency\":\"HUF\",\"merchant\":\"" + PENZ_SMS_MERCHANT + "\",\"date\":\"\",\"category\":\""
                + PENZ_SMS_CATEGORY + "\"}";
    }

    /**
     * The digest narration (mezo-r36n9.104): scripted, or one valid, validator-clean entry per story header in the
     * prompt — keep:true, the story's effect figure copied verbatim from its FIGURES block, no other number, no
     * direction word — so an IT can run the whole pipeline and get model-narrated items.
     */
    private static String penzDigestAnswer(String userMessage) {
        Matcher scripted = PENZ_DIGEST_SCRIPT.matcher(userMessage);
        if (scripted.find()) {
            return new String(Base64.getDecoder().decode(scripted.group(1)), StandardCharsets.UTF_8);
        }
        StringBuilder items = new StringBuilder();
        Matcher story = PENZ_DIGEST_STORY.matcher(userMessage);
        List<int[]> spans = new ArrayList<>();
        List<String[]> heads = new ArrayList<>();
        while (story.find()) {
            spans.add(new int[] {story.end()});
            heads.add(new String[] {story.group(1), story.group(2)});
        }
        for (int i = 0; i < heads.size(); i++) {
            int from = spans.get(i)[0];
            int to = i + 1 < spans.size() ? userMessage.lastIndexOf("STORY id=", spans.get(i + 1)[0]) : userMessage.length();
            Matcher effect = PENZ_DIGEST_EFFECT.matcher(userMessage.substring(from, Math.max(from, to)));
            String effectText = effect.find() ? effect.group(1) : "0 Ft";
            String kind = heads.get(i)[1];
            String title = switch (kind) {
                case "fx" -> "Friss hír a forint árfolyamáról";
                case "rates" -> "Friss hír a kamatokról";
                default -> "Friss hír a tételedről";
            };
            String noAction = switch (kind) {
                case "fx" -> "Árfolyammozgás, nem befektetési esemény.";
                case "rates" -> "A kamatozó papírjaid a saját feltételeik szerint futnak tovább.";
                default -> "Egy hír önmagában nem ok a lépésre.";
            };
            if (i > 0) {
                items.append(',');
            }
            items.append("{\"story\":\"").append(jsonEscape(heads.get(i)[0])).append("\",\"keep\":true,\"title\":\"")
                .append(title).append("\",\"verdict\":\"A hatás a te tételeidből számolva ")
                .append(jsonEscape(effectText)).append(", nincs vele teendőd.\",\"body\":\"")
                .append("Ez a teszt-modell összefoglalója.\\n\\nA forrásokat a rendszer csoportosította.\",")
                .append("\"confidence\":1,\"uncertainty\":\"Ez a teszt-modell válasza, a cikkeket valójában nem olvasta.\",")
                .append("\"noAction\":\"").append(noAction).append("\"}");
        }
        return "{\"items\":[" + items + "]}";
    }

    /**
     * The weekly review narration (mezo-r36n9.120): scripted, or one valid, validator-clean entry per SECTION header —
     * matters:true resting on the section's first story, no number, no holding name, no boundary word — so an IT can
     * run the whole pipeline and get model-narrated sections.
     */
    private static String penzWeeklyAnswer(String userMessage) {
        Matcher scripted = PENZ_WEEKLY_SCRIPT.matcher(userMessage);
        if (scripted.find()) {
            return new String(Base64.getDecoder().decode(scripted.group(1)), StandardCharsets.UTF_8);
        }
        StringBuilder sections = new StringBuilder();
        Matcher section = PENZ_WEEKLY_SECTION.matcher(userMessage);
        while (section.find()) {
            Matcher story = PENZ_WEEKLY_STORY.matcher(userMessage);
            String firstStory = story.find(section.end()) ? story.group(1) : null;
            if (sections.length() > 0) {
                sections.append(',');
            }
            sections.append("{\"sleeve\":\"").append(section.group(1)).append("\",\"matters\":")
                .append(firstStory != null).append(",\"storyIds\":[")
                .append(firstStory == null ? "" : "\"" + jsonEscape(firstStory) + "\"")
                .append("],\"verdict\":\"A teszt-modell szerint volt a héten egy tartósnak látszó hír ennél a résznél.\",")
                .append("\"body\":\"Ez a teszt-modell heti összefoglalója.\\n\\nA történeteket a rendszer csoportosította.\",")
                .append("\"uncertainty\":\"Ez a teszt-modell válasza, a híreket valójában nem olvasta.\",")
                .append("\"noAction\":\"A teszt-modell szerint ennél a résznél nincs teendőd.\"}");
        }
        return "{\"sections\":[" + sections + "]}";
    }

    @Override
    public String complete(String systemPrompt, List<Turn> history, String userMessage,
                           List<ToolCallback> tools, Map<String, Object> toolContext) {
        named("A model call");
        turnPhotos.add(TurnImages.current().imagesFor(userMessage).size()); // mezo-r36n9.313
        recordDocument(userMessage); // mezo-r36n9.314
        for (String kind : List.of("sleep", "weight")) {
            if (systemPrompt.startsWith("sleep".equals(kind) ? SLEEP_MARKER_MIRROR : WEIGHT_MARKER_MIRROR)) {
                var actor = LlmActorContext.capture();
                if (actor == null) feedActors.remove(kind); else feedActors.put(kind, actor);
            }
        }
        completeCallCount.incrementAndGet();
        lastUserMessage = userMessage;
        userMessages.add(userMessage);
        systemPrompts.add(systemPrompt);
        // see lastAdvisorRetryActor's own javadoc: this IS the chain's corrective-retry call
        // whenever the joined prompt (the 6-arg default forwards turnContext joined in here)
        // carries the retry header.
        if (systemPrompt.contains(AdvisorRetry.RETRY_MARKER)) {
            lastAdvisorRetryActor = LlmActorContext.capture();
        }
        // mezo-p2tr: the opening turn's userMessage is the FIXED KICKOFF_PROMPT (no room to plant a
        // sentinel there), so an IT scripts the failure via the DYNAMIC [Heti adatok] block instead
        // (e.g. a seeded weekly-review summary) — checking the system prompt too is what lets that
        // reach this same forced-failure path.
        boolean dayLine = systemPrompt.startsWith(DAY_LINE_MARKER_MIRROR);
        if (dayLine || systemPrompt.startsWith(CHECKIN_LINE_MARKER_MIRROR)) {
            dayCloseLineCalls.incrementAndGet();
        }
        if (userMessage.contains(FAIL_COMPLETE) || systemPrompt.contains(FAIL_COMPLETE)) {
            throw new IllegalStateException("FAKE-LLM forced complete failure");
        }
        if (systemPrompt.startsWith(PORTRAIT_PROMPT_MARKER_MIRROR)) {
            portraitCalls.incrementAndGet();
            lastPortraitUserMessage = userMessage;
            return portraitAnswer(userMessage);
        }
        if (systemPrompt.startsWith(CAPACITY_SCORE_MARKER_MIRROR)) {
            capacityScoreCalls.incrementAndGet();
            if (userMessage.contains(CAPACITY_SLOW)) {
                try {
                    Thread.sleep(CAPACITY_SLOW_MS);
                } catch (InterruptedException e) {
                    Thread.currentThread().interrupt();
                    throw new IllegalStateException("FAKE-LLM slow capacity call interrupted", e);
                }
            }
            StringBuilder events = new StringBuilder();
            Matcher ids = Pattern.compile("id=([0-9a-fA-F-]{36})").matcher(userMessage);
            while (ids.find()) {
                if (events.length() > 0) events.append(',');
                events.append("{\"id\":\"").append(ids.group(1)).append("\",\"mental\":2,\"social\":1,")
                    .append("\"physical\":0,\"restores\":false,\"kind\":\"meeting\",\"confidence\":0.8}");
            }
            return "{\"events\":[" + events + "]}";
        }
        if (dayLine) {
            return DAY_LINE_CANNED_ANSWER;
        }
        if (systemPrompt.startsWith(PENZ_SMS_MARKER_MIRROR)) {
            penzSmsCalls.incrementAndGet();
            return penzSmsAnswer(userMessage);
        }
        if (systemPrompt.startsWith(MAIL_CLASSIFY_MARKER_MIRROR)) {
            mailClassifyCalls.incrementAndGet();
            return mailAnswer(userMessage, MAIL_CLASSIFY_CANNED_ANSWER);
        }
        if (systemPrompt.startsWith(MAIL_SCORE_MARKER_MIRROR)) {
            mailScoreCalls.incrementAndGet();
            return mailScoreAnswer(userMessage);
        }
        if (systemPrompt.startsWith(MAIL_SCREEN_MARKER_MIRROR)) {
            mailScreenCalls.incrementAndGet();
            return mailAnswer(userMessage, MAIL_SCREEN_CANNED_ANSWER);
        }
        if (systemPrompt.startsWith(PENZ_DIGEST_MARKER_MIRROR)) {
            penzDigestCalls.incrementAndGet();
            return penzDigestAnswer(userMessage);
        }
        if (systemPrompt.startsWith(PENZ_WEEKLY_MARKER_MIRROR)) {
            penzWeeklyCalls.incrementAndGet();
            lastPenzWeeklyUserMessage = userMessage;
            String scripted = penzWeeklyScript.get();
            return scripted == null ? penzWeeklyAnswer(userMessage) : scripted;
        }
        if (systemPrompt.startsWith(PENZ_PROPOSAL_MARKER_MIRROR)) {
            penzProposalCalls.incrementAndGet();
            lastPenzProposalUserMessage = userMessage;
            String scripted = penzProposalScript.get();
            return scripted == null ? PENZ_PROPOSAL_CANNED_ANSWER : scripted;
        }
        if (systemPrompt.startsWith(CHECKIN_LINE_MARKER_MIRROR)) {
            return CHECKIN_LINE_CANNED_ANSWER;
        }
        if (systemPrompt.startsWith("KONTEXTUSOS-MEZO-UZENET")) {
            toolEchoes(userMessage, tools, toolContext);
            if (userMessage.contains("[fake-contextual-malformed]")) return "not-json";
            var scripted = Pattern.compile("\\[fake-contextual-json:([A-Za-z0-9+/=]+)]").matcher(userMessage);
            if (scripted.find()) return new String(java.util.Base64.getDecoder().decode(scripted.group(1)),
                    java.nio.charset.StandardCharsets.UTF_8);
            return "{\"eyebrow\":\"Mezo\",\"body\":[\"A mai esemény az előzmények tükrében.\"],\"sourceRefs\":[]}";
        }
        if (systemPrompt.startsWith(EDITION_MARKER_MIRROR)) {
            return editionAnswer(userMessage);
        }
        if (systemPrompt.startsWith(TEAM_CHAT_REPLY_MARKER_MIRROR)) {
            if (userMessage.contains(TEAM_CHAT_REPLY_MALFORMED)) {
                return "not-json";
            }
            Matcher replyScript = TEAM_CHAT_REPLY_SCRIPT.matcher(userMessage);
            if (replyScript.find()) {
                return new String(Base64.getDecoder().decode(replyScript.group(1)), StandardCharsets.UTF_8);
            }
            return "{\"reply\":\"" + jsonEscape(TEAM_CHAT_REPLY_BODY)
                    + "\",\"verdict\":\"other\",\"contextTag\":null,\"factText\":null,\"keywords\":[]}";
        }
        if (systemPrompt.startsWith(TEAM_CHAT_MARKER_MIRROR)) {
            return teamChatAnswer(userMessage);
        }
        // mezo-r36n9.18: suggested follow-ups — [fake-followups-fail] throws, [fake-followups-slow] outlasts the time box
        if (systemPrompt.startsWith(FOLLOW_UPS_MARKER_MIRROR)) {
            if (userMessage.contains("[fake-followups-fail]")) {
                throw new IllegalStateException("fake follow-up failure");
            }
            if (userMessage.contains("[fake-followups-slow]")) {
                try { Thread.sleep(3000); } catch (InterruptedException e) { Thread.currentThread().interrupt(); }
            }
            return "1. Mit egyek ma edzés előtt?\n- Hogyan néz ki a holnapi napom?\n„Mutasd a múlt keddet”\nNegyedik kérdés?";
        }
        // mezo-r36n9.321: council attribution — [fake-council-none] in the question → no view used, else the first
        // mezo-r36n9.371: answer attribution — [fake-attr-none] → nothing used, [fake-attr-fail] → throws, else the
        // first memory and the first fact (plus an out-of-range handle the parser must drop)
        if (systemPrompt.startsWith(ANSWER_ATTRIBUTION_MARKER_MIRROR)) {
            if (userMessage.contains("[fake-attr-fail]")) {
                throw new IllegalStateException("fake attribution failure");
            }
            return userMessage.contains("[fake-attr-none]") ? "nincs" : "e1, t1, e999";
        }
        if (systemPrompt.startsWith(COUNCIL_MARKER_MIRROR)) {
            return userMessage.contains("[fake-council-none]") ? "nincs" : "1, 1, 99";
        }
        if (systemPrompt.startsWith(LlmMemoryQueryRewriter.REWRITE_MARKER)) {
            lastMemoryRewriteHistory = List.copyOf(history);
            if (userMessage.contains(MEMORY_REWRITE_EXACT_LIMIT)) {
                return "x".repeat(500);
            }
            if (userMessage.contains(MEMORY_REWRITE_OVERLONG)) {
                return "x".repeat(501);
            }
            Matcher rewrite = MEMORY_REWRITE_SENTINEL.matcher(userMessage);
            return rewrite.find() ? rewrite.group(1) : "FAKE-ÖNÁLLÓ-KERESŐKÉRDÉS";
        }
        if (systemPrompt.startsWith(LlmMemoryReranker.RERANK_MARKER)) {
            if (userMessage.contains(MEMORY_RERANK_BROKEN)) {
                return "[not-json]";
            }
            Matcher rerank = MEMORY_RERANK_SENTINEL.matcher(userMessage);
            return rerank.find() ? rerank.group(1) : "[]";
        }
        if (userMessage.contains(SYSTEM_ECHO_SENTINEL)) {
            return systemPrompt;
        }
        if (systemPrompt.startsWith(FactExtractionService.EXTRACTION_MARKER)) {
            return factsAnswer(userMessage);
        }
        if (systemPrompt.startsWith(io.mrkuhne.mezo.feature.companion.service.FactRelationJudge.RELATION_MARKER)) {
            relationCallCount.incrementAndGet();
            if (userMessage.contains(RELATION_BROKEN)) {
                return "nem json";
            }
            return relationAnswer(userMessage);
        }
        if (systemPrompt.startsWith(io.mrkuhne.mezo.feature.companion.service.MemoryLabeller.LABEL_MARKER)) {
            labelCallCount.incrementAndGet();
            return labelAnswer(userMessage);
        }
        if (systemPrompt.startsWith(PersonFactExtractionService.PERSON_FACT_MARKER)) {
            Matcher pf = PERSON_FACTS_SENTINEL.matcher(userMessage);
            return pf.find() ? pf.group(1) : "[]";
        }
        if (systemPrompt.startsWith(OBSERVATION_MARKER_MIRROR)) {
            Matcher obs = CHAR_OBS_SENTINEL.matcher(userMessage);
            if (obs.find()) {
                return obs.group(1);
            }
            return "[{\"text\":\"Fake megfigyelés.\",\"salience\":3,\"dimensionKeys\":[\"discipline\"]}]";
        }
        if (systemPrompt.startsWith(PROPOSAL_MARKER_MIRROR) || systemPrompt.startsWith(BOOTSTRAP_MARKER_MIRROR)
                || systemPrompt.startsWith(MONTHLY_MARKER_MIRROR)) {
            Matcher dim = PROPOSAL_DEFAULT_DIMENSION.matcher(userMessage);
            String dimensionKey = dim.find() ? dim.group(1) : "discipline";
            if (userMessage.contains(CHAR_PROPOSALS_ECHO)) {
                return "[{\"kind\":\"NEW\",\"dimensionKey\":\"" + dimensionKey + "\",\"text\":\"Fake javaslat.\","
                        + "\"confidence\":0.55,\"sensitive\":false,\"rationale\":\"" + jsonEscape(userMessage) + "\"}]";
            }
            Matcher proposals = CHAR_PROPOSALS_SENTINEL.matcher(userMessage);
            if (proposals.find()) {
                return proposals.group(1);
            }
            return "[{\"kind\":\"NEW\",\"dimensionKey\":\"" + dimensionKey + "\",\"text\":\"Fake javaslat.\","
                    + "\"confidence\":0.55,\"sensitive\":false,\"rationale\":\"Fake indoklás.\"}]";
        }
        if (systemPrompt.startsWith(CROSS_TALK_MARKER_MIRROR)) {
            Matcher m = CHAR_CROSS_TALK_SENTINEL.matcher(userMessage);
            return m.find() ? m.group(1) : crossTalkCannedAnswer(userMessage);
        }
        if (systemPrompt.startsWith(SKEPTIC_MARKER_MIRROR)) {
            toolEchoes(userMessage, tools, toolContext);
            Matcher m = CHAR_SKEPTIC_SENTINEL.matcher(userMessage);
            return m.find() ? m.group(1) : skepticCannedAnswer(userMessage);
        }
        if (systemPrompt.startsWith(INTEGRATOR_MARKER_MIRROR)) {
            Matcher m = CHAR_INTEGRATOR_SENTINEL.matcher(userMessage);
            return m.find() ? m.group(1) : integratorCannedAnswer(userMessage);
        }
        if (systemPrompt.startsWith("KARAKTER-VALASZ-BESZELGETES")) {
            if (userMessage.contains("[fake-reply-discussion-invalid]")) return "not JSON";
            toolEchoes(userMessage, tools, toolContext);
            return "{\"stance\":\"NUANCE\",\"argument\":\"A saját beszámoló pontosítja az eredeti megfigyelést.\"}";
        }
        // Literal marker preserves the character -> companion dependency direction.
        if (systemPrompt.startsWith("KARAKTER-VALASZ-FELADAT")) {
            if (userMessage.contains("[fake-reply-invalid]")) return "not JSON";
            if (userMessage.contains("[fake-reply-clarify]"))
                return "{\"outcome\":\"NEEDS_CLARIFICATION\",\"reason\":\"Melyik napokon?\",\"revisedText\":null}";
            if (userMessage.contains("[fake-reply-withdraw]"))
                return "{\"outcome\":\"WITHDRAWN\",\"reason\":\"A korábbi állítás nem tartható.\",\"revisedText\":null}";
            if (userMessage.contains("[fake-reply-unchanged]"))
                return "{\"outcome\":\"UNCHANGED\",\"reason\":\"Nem közöltél új körülményt.\",\"revisedText\":null}";
            return "{\"outcome\":\"UPDATED\",\"reason\":\"A saját beszámolód pontosította az állítást.\",\"revisedText\":\"Saját beszámolód szerint hétvégén edzel.\"}";
        }
        if (systemPrompt.startsWith(PORTRAIT_MARKER_MIRROR)) {
            Matcher m = CHAR_PORTRAIT_SENTINEL.matcher(userMessage);
            return m.find() ? m.group(1) : CHAR_PORTRAIT_CANNED_ANSWER;
        }
        if (systemPrompt.startsWith(TurnVerdictCheck.VERDICT_MARKER)) {
            // S9.8 (mezo-rj214.7, mezo-rj214.5): this branch is now driven only by
            // TurnVerdictCheckIT's direct calls, never by the chain — see lastAdvisorRetryActor's
            // own javadoc for where the actor-rebinding oracle moved to.
            return verdictAnswer(userMessage);
        }
        if (systemPrompt.startsWith(DailySummaryService.SUMMARY_MARKER)) {
            return summaryAnswer(userMessage);
        }
        if (systemPrompt.startsWith(PeriodSummaryService.WEEKLY_MARKER)) {
            Matcher m = PERIOD_SENTINEL.matcher(userMessage);
            return m.find() ? m.group(1) : "FAKE-HETI-KONSZOLIDACIO";
        }
        if (systemPrompt.startsWith(PeriodSummaryService.MONTHLY_MARKER)) {
            Matcher m = PERIOD_SENTINEL.matcher(userMessage);
            return m.find() ? m.group(1) : "FAKE-HAVI-KONSZOLIDACIO";
        }
        if (systemPrompt.startsWith(MORNING_MARKER_MIRROR)) {
            Matcher m = MORNING_SENTINEL.matcher(userMessage);
            // default = valid minimal JSON so the un-scripted happy path still persists a row
            return m.find() ? m.group(1)
                    : "{\"eyebrow\":\"Fake reggeli\",\"body\":[\"FAKE-REGGELI-NARRATÍVA\"],\"refIndexes\":[]}";
        }
        if (systemPrompt.startsWith(SLEEP_MARKER_MIRROR)) {
            Matcher m = SLEEP_SENTINEL.matcher(userMessage);
            // default = valid minimal JSON so the un-scripted happy path still persists a row
            return m.find() ? m.group(1)
                    : "{\"eyebrow\":\"Fake alvás\",\"body\":[\"FAKE-ALVAS-NARRATÍVA\"],\"refIndexes\":[]}";
        }
        if (systemPrompt.startsWith(WEIGHT_MARKER_MIRROR)) {
            Matcher m = WEIGHT_SENTINEL.matcher(userMessage);
            // default = valid minimal JSON so the un-scripted happy path still persists a row
            return m.find() ? m.group(1)
                    : "{\"eyebrow\":\"Fake súly\",\"body\":[\"FAKE-SULY-NARRATÍVA\"],\"refIndexes\":[]}";
        }
        if (systemPrompt.startsWith(PEOPLE_MARKER_MIRROR)) {
            Matcher m = PEOPLE_OBS_SENTINEL.matcher(userMessage);
            // default = valid minimal JSON so the un-scripted happy path still persists a row
            return m.find() ? m.group(1)
                    : "{\"eyebrow\":\"Emberek\",\"body\":[\"FAKE-EMBEREK-NARRATÍVA\"],\"refIndexes\":[]}";
        }
        if (systemPrompt.startsWith(WEEKLY_MARKER_MIRROR)) {
            Matcher m = WEEKLY_SENTINEL.matcher(userMessage);
            return m.find() ? m.group(1) : "FAKE-HETI-TERVJAVASLAT";
        }
        if (systemPrompt.startsWith(ADVICE_MARKER_MIRROR)) {
            // EMPTY_ANSWER's own branch sits AFTER every marker branch in this method, so a
            // marker branch that answered unconditionally would swallow the blank-answer path —
            // the advice card's fallback needs it, so it is honoured here explicitly.
            if (userMessage.contains(EMPTY_ANSWER)) {
                return "";
            }
            if (userMessage.contains(ADVICE_INVENT_SENTINEL)) {
                return ADVICE_UNGROUNDED_ANSWER;
            }
            Matcher m = ADVICE_SENTINEL.matcher(userMessage);
            return m.find() ? m.group(1) : ADVICE_DEFAULT_ANSWER;
        }
        if (systemPrompt.startsWith(MEMOIR_MARKER_MIRROR)) {
            Matcher m = MEMOIR_SENTINEL.matcher(userMessage);
            return m.find() ? m.group(1)
                    : "{\"title\":\"Fake memoir\",\"body\":\"FAKE-MEMOIR-NARRATÍVA\",\"anchors\":[]}";
        }
        if (systemPrompt.startsWith(DAY_REVIEW_MARKER_MIRROR)) {
            Matcher m = DAY_REVIEW_SENTINEL.matcher(userMessage);
            if (m.find()) {
                return m.group(1);
            }
        }
        if (systemPrompt.startsWith(WEEKLY_REVIEW_MARKER_MIRROR)) {
            Matcher m = WEEKLY_REVIEW_SENTINEL.matcher(userMessage);
            return m.find() ? m.group(1)
                    : "{\"summary\":\"FAKE-HETI-ELEMZES\",\"dayNotes\":[],\"anchorIndexes\":[]}";
        }
        if (systemPrompt.startsWith(DIAGNOSIS_MARKER_MIRROR)) {
            Matcher m = DIAGNOSIS_SENTINEL.matcher(userMessage);
            return m.find() ? m.group(1)
                    : "{\"verdict\":\"FAKE-DIAGNOZIS\",\"confidence\":\"weak\",\"suspects\":[]}";
        }
        if (systemPrompt.startsWith(HEARTBEAT_MARKER_MIRROR)) {
            // mezo-106s: run the scripted [fake-tool:…] sentinels for their audit side
            // effect (real RecordingToolCallback + real tool refs), but do NOT echo the
            // results into the answer — the window body stays the clean scripted text.
            toolEchoes(userMessage, tools, toolContext);
            Matcher m = HEARTBEAT_SENTINEL.matcher(userMessage);
            return m.find() ? m.group(1) : "FAKE-NAPKOZBENI-JEGYZET";
        }
        if (systemPrompt.startsWith(PREDICTION_MARKER_MIRROR)) {
            Matcher m = PREDICTION_SENTINEL.matcher(userMessage);
            // default = one valid minimal number-based row (workouts always have a last-week value, even 0) so the
            // un-scripted happy path still persists (mezo-r36n9.457)
            return m.find() ? m.group(1)
                    : "{\"predictions\":[{\"title\":\"Fake predikció\",\"basis\":\"FAKE-ALAP\","
                            + "\"patternIndex\":0,\"metricKey\":\"training_volume\","
                            + "\"targetOp\":\"gt\",\"targetValue\":1}]}";
        }
        if (systemPrompt.startsWith(EXPERIMENT_MARKER_MIRROR)) {
            Matcher m = EXPERIMENT_SENTINEL.matcher(userMessage);
            // default = one valid minimal proposal so the un-scripted happy path still persists
            return m.find() ? m.group(1)
                    : "{\"experiments\":[{\"title\":\"Fake kísérlet\",\"hypothesis\":\"FAKE-HIPOTÉZIS\","
                            + "\"patternIndex\":0,\"metricKey\":\"sleep_avg\","
                            + "\"expectedDirection\":\"up\",\"totalDays\":7}]}";
        }
        if (systemPrompt.startsWith(SZAKERTOK_EXPERIMENT_MARKER_MIRROR)) {
            Matcher scripted = SZAKERTOK_EXPERIMENT_SENTINEL.matcher(userMessage);
            if (scripted.find()) {
                return scripted.group(1);
            }
            // default = one valid proposal grounded on the first opinion and the first offered value
            Matcher opinion = SZAKERTOK_FIRST_OPINION.matcher(userMessage);
            Matcher metric = SZAKERTOK_FIRST_METRIC.matcher(userMessage);
            return opinion.find() && metric.find()
                    ? "{\"claimId\":\"" + opinion.group(1) + "\",\"expertKey\":\"" + opinion.group(2)
                            + "\",\"title\":\"Fake kísérlet\",\"hypothesis\":\"FAKE-HIPOTÉZIS\","
                            + "\"askText\":\"Megcsináltad tegnap?\",\"metricKey\":\"" + metric.group(1)
                            + "\",\"expectedDirection\":\"up\"}"
                    : "FAKE-SZAKERTOK: nincs miből";
        }
        if (systemPrompt.startsWith(SZAKERTOK_PREDICTION_MARKER_MIRROR)) {
            Matcher scripted = SZAKERTOK_PREDICTION_SENTINEL.matcher(userMessage);
            if (scripted.find()) {
                return scripted.group(1);
            }
            // default = one valid prediction grounded on the first opinion and the first offered value
            Matcher opinion = SZAKERTOK_FIRST_OPINION.matcher(userMessage);
            Matcher metric = SZAKERTOK_FIRST_METRIC.matcher(userMessage);
            if (!opinion.find() || !metric.find()) {
                return "FAKE-SZAKERTOK: nincs miből";
            }
            String target = "sleep_avg".equals(metric.group(1)) ? "6.5" : "5";
            return "{\"claimId\":\"" + opinion.group(1) + "\",\"expertKey\":\"" + opinion.group(2)
                    + "\",\"sentence\":\"Holnap kevesebb lesz a mérés, mint a küszöb.\",\"metricKey\":\""
                    + metric.group(1) + "\",\"targetOp\":\"lt\",\"targetValue\":" + target
                    + ",\"dayOffset\":1,\"condition\":null}";
        }
        if (systemPrompt.startsWith(CHALLENGE_MARKER_MIRROR)) {
            Matcher m = CHALLENGE_SENTINEL.matcher(userMessage);
            // default = one valid minimal PR proposal so the un-scripted happy path still persists
            return m.find() ? m.group(1)
                    : "{\"challenges\":[{\"exerciseIndex\":0,\"type\":\"PR\",\"targetWeightKg\":107.5,"
                            + "\"targetReps\":8,\"risk\":\"low\",\"why\":\"FAKE-INDOK\",\"glory\":\"FAKE-DICS\","
                            + "\"refIndexes\":[0],\"patternIndex\":0}]}";
        }
        if (systemPrompt.startsWith(BOOP_NIGHT_MARKER_MIRROR)) {
            boopNightCalls.incrementAndGet();
            String scripted = boopNightScript.poll();
            return scripted == null ? BOOP_NIGHT_CANNED_ANSWER : scripted;
        }
        if (systemPrompt.startsWith(BOOP_BRIEF_MARKER_MIRROR)) {
            boopBriefCalls.incrementAndGet();
            java.util.concurrent.CyclicBarrier barrier = boopBriefBarrier;
            if (barrier != null) {
                try {
                    barrier.await(10, java.util.concurrent.TimeUnit.SECONDS);
                } catch (InterruptedException e) {
                    Thread.currentThread().interrupt();
                } catch (java.util.concurrent.BrokenBarrierException | java.util.concurrent.TimeoutException e) {
                    // a lone call (or a broken race) just proceeds
                }
            }
            if (userMessage.contains(BOOP_JUNK)) {
                return "nem json";
            }
            if (userMessage.contains(BOOP_PARTIAL)) {
                return "{\"alvas\":{\"headline\":\"Részleges alvás-ítélet\",\"sentence\":\"Csak ennyit tudok.\"},"
                        + "\"forma\":{\"headline\":\"\"},\"brief\":[]}";
            }
            return BOOP_CANNED_ANSWER;
        }
        if (systemPrompt.startsWith(STACK_PLACEMENT_MARKER_MIRROR)) {
            Matcher m = STACK_PLACEMENT_SENTINEL.matcher(userMessage);
            // default = one valid minimal placement so the un-scripted happy path resolves via LLM
            return m.find() ? m.group(1)
                    : "{\"slotKey\":\"evening\",\"reasonHu\":\"Teszt indoklás.\"}";
        }
        if (systemPrompt.startsWith(SLOT_PLAN_MARKER_MIRROR)) {
            Matcher m = SLOT_PLAN_SENTINEL.matcher(userMessage);
            // default = valid minimal 'ok' verdict so the un-scripted happy path still resolves
            return m.find() ? m.group(1)
                    : "{\"verdict\":\"ok\",\"summary\":\"Teszt értékelés.\",\"suggestions\":[]}";
        }
        if (systemPrompt.startsWith(HabitSuggestLlmAdapter.SUGGEST_MARKER)) {
            Matcher count = SUGGEST_COUNT_SENTINEL.matcher(userMessage);
            if (count.find()) {
                return habitSuggestionsCount(Integer.parseInt(count.group(1)));
            }
            Matcher m = SUGGEST_SENTINEL.matcher(userMessage);
            // default = one valid minimal suggestion so the un-scripted happy path still resolves
            return m.find() ? m.group(1)
                    : "[{\"title\":\"Fake szokás\",\"why\":\"FAKE-INDOK\",\"anchorCopy\":\"teszt után\","
                            + "\"skillKey\":\"mindset\",\"xp\":10,\"chainKey\":\"MORNING\"}]";
        }
        if (systemPrompt.startsWith(MesoPlanLlmAdapter.MARKER)) {
            Matcher m = MESO_PLAN_SENTINEL.matcher(userMessage);
            return m.find() ? m.group(1) : "{\"rationale\":\"FAKE-INDOK\",\"days\":[]}";
        }
        if (systemPrompt.startsWith(LifeGoalProposeLlmAdapter.PROPOSE_MARKER)) {
            if (userMessage.contains(LIFEGOAL_PROPOSE_SYSTEM_ECHO)) {
                return LIFEGOAL_PROPOSE_DEFAULT.replace("\"frameNote\":\"FAKE-KERET\"",
                        "\"frameNote\":\"" + jsonEscape(systemPrompt.lines().findFirst().orElse("")) + "\"");
            }
            Matcher m = LIFEGOAL_PROPOSE_SENTINEL.matcher(userMessage);
            return m.find() ? m.group(1) : LIFEGOAL_PROPOSE_DEFAULT;
        }
        if (systemPrompt.startsWith(MesoReviewGenerator.MESO_REVIEW_MARKER)) {
            if (userMessage.contains(MESO_REVIEW_ECHO)) {
                return userMessage;
            }
            Matcher m = MESO_REVIEW_SENTINEL.matcher(userMessage);
            // default = the canned narrative, so the un-scripted happy path still persists 'ready'
            return m.find() ? m.group(1) : MESO_REVIEW_ANSWER;
        }
        if (systemPrompt.startsWith(TextSignalExtractor.SIGNAL_MARKER)) {
            if (userMessage.contains(SIGNAL_FAIL)) {
                throw new IllegalStateException("FAKE-LLM forced signal-extraction failure");
            }
            Matcher signal = SIGNAL_SENTINEL.matcher(userMessage);
            // default: a sure, mildly positive signal mentioning Anna — the e2e happy path
            return signal.find() ? signal.group(1)
                    : "{\"mood\":4,\"energy\":3,\"stress\":2,\"confidence\":\"sure\","
                            + "\"people\":[\"Anna\"],\"topics\":[\"kapcsolatok\"],\"keywords\":[]}";
        }
        if (systemPrompt.startsWith(QuickNoticeService.NOTICE_MARKER)) {
            if (userMessage.contains(NOTICE_NULL_ANSWER)) {
                return null;
            }
            Matcher notice = NOTICE_SENTINEL.matcher(userMessage);
            // default: the e2e happy path — an observation on the touched row, no new test plan
            return notice.find() ? notice.group(1)
                    : "{\"text\":\"Felt\u0171nt, hogy amikor Anna szerepel a napl\u00f3dban,"
                            + " m\u00e1snap t\u00f6bbet alszol.\",\"question\":\"Figyeljem tov\u00e1bb?\","
                            + "\"hypothesisKey\":null,\"newTestPlan\":null,\"evidenceRefs\":[]}";
        }
        if (systemPrompt.startsWith(KnowledgeRecheckService.RECHECK_MARKER)) {
            Matcher recheck = RECHECK_SENTINEL.matcher(systemPrompt);
            // default: the e2e happy path — a scripted "drift" verdict with hedged prose
            return recheck.find() ? recheck.group(1)
                    : "{\"verdict\":\"drift\",\"text\":\"Korábban megerősítetted, hogy"
                            + " ez így van — az utóbbi hetekben mintha másképp"
                            + " alakulna. Figyeljem tovább?\","
                            + "\"claim\":\"Mostanában ez másképp alakul.\"}";
        }
        if (systemPrompt.startsWith(FactMergeJudge.MARKER)) {
            return FakeFactMerge.answer(userMessage);
        }
        if (systemPrompt.startsWith(HypothesisPipelineService.HYPOTHESIS_MARKER)) {
            if (userMessage.contains("[fake-recovery-batch:")) {
                recoveryProposalPrompts.add(systemPrompt);
                Matcher round = Pattern.compile("Visszaállítási kör: (\\d+)\\.").matcher(userMessage);
                int batch = round.find() ? Integer.parseInt(round.group(1)) : 1;
                Matcher scripted = Pattern.compile("\\[fake-recovery-batch:" + batch + ":([A-Za-z0-9+/=]+)]")
                        .matcher(userMessage);
                if (!scripted.find()) return "[]";
                String response = new String(java.util.Base64.getDecoder().decode(scripted.group(1)), StandardCharsets.UTF_8);
                if (FAIL_COMPLETE.equals(response)) throw new IllegalStateException("FAKE-LLM forced recovery batch failure");
                return response;
            }
            Matcher m = HYPOTHESES_SENTINEL.matcher(userMessage);
            return m.find() ? m.group(1) : "[]";
        }
        if (systemPrompt.startsWith(HypothesisPipelineService.CRITIQUE_MARKER)) {
            // sentinels script the HYPOTHESIS under judgement, never the shared weekly context
            Matcher m = CRITIQUE_SENTINEL.matcher(userMessage.split("KONTEXTUS:", 2)[0]);
            if (!m.find() && userMessage.contains(CRITIQUE_PASSES_EVERY_GATE)) {
                return "{\"statistical\":0.8,\"confounders\":0.8,\"l3align\":0.8,\"actionability\":0.8,"
                        + "\"reasoning\":\"rendben\",\"grounded\":true,\"contradicted\":false,"
                        + "\"actionable\":true,\"aboutPerson\":true,\"clearCard\":true}";
            }
            m.reset();
            // default GOOD critique — the keep path is the e2e baseline; script to steer
            return m.find() ? m.group(1)
                    : "{\"statistical\":0.8,\"confounders\":0.8,\"l3align\":0.8,\"actionability\":0.8,\"reasoning\":\"rendben\"}";
        }
        if (systemPrompt.startsWith(HypothesisPipelineService.REVISE_MARKER)) {
            Matcher m = REVISE_SENTINEL.matcher(userMessage.split("KONTEXTUS:", 2)[0]);
            return m.find() ? m.group(1) : "{}";
        }
        if (systemPrompt.startsWith(HypothesisCardWordingService.WORDING_MARKER)) {
            Matcher m = WORDING_SENTINEL.matcher(userMessage);
            return m.find() ? m.group(1) : "{}";
        }
        if (systemPrompt.startsWith(PROFILE_MARKER_MIRROR)) {
            return "A rövid, konkrét reggeli üzenet válik be nálad; a hosszabb elemzést délben"
                    + " olvasod el, a bőséges tipplistát pedig rendre elutasítod.";
        }
        if (systemPrompt.startsWith(GraphEdgeStructurer.STRUCTURER_MARKER)) {
            if (userMessage.contains(GRAPH_EDGES_BROKEN)) {
                // matching brackets, invalid JSON inside — exercises the catch-and-log path, not
                // the "empty answer" path a missing sentinel would take
                return "[{\"index\":0,\"kind\":\"TRIGGERS\",\"confidence\":}]";
            }
            Matcher m = GRAPH_EDGES_SENTINEL.matcher(userMessage);
            // default = no edges: the un-scripted happy path promotes the node and links nothing
            return m.find() ? m.group(1) : "[]";
        }
        if (systemPrompt.startsWith(LifeEventExtractionService.EXTRACTOR_MARKER)) {
            if (userMessage.contains(LIFE_EVENTS_BROKEN)) {
                // matching brackets, invalid JSON inside — exercises the catch-and-log path, not
                // the "empty answer" path a missing sentinel would take
                return "[{\"title\":\"Törött\",\"edges\":}]";
            }
            Matcher m = LIFE_EVENTS_SENTINEL.matcher(userMessage);
            // default = no life events: an un-scripted narrative proposes nothing
            return m.find() ? m.group(1) : "[]";
        }
        if (systemPrompt.startsWith(PersonExtractionService.EXTRACTOR_MARKER)) {
            if (userMessage.contains(PEOPLE_BROKEN)) {
                // matching braces, invalid JSON inside — a catch-and-log ág, nem az üres-válasz ág
                return "{\"mentions\":[{\"index\":0,\"tone\":}],\"candidates\":[]}";
            }
            Matcher m = PEOPLE_SENTINEL.matcher(userMessage);
            // default = üres éjszaka: script nélkül se gazdagítás, se jelölt
            return m.find() ? m.group(1) : "{}";
        }
        if (systemPrompt.startsWith(QuarterlyReviewService.SEASON_MARKER)) {
            if (userMessage.contains(SEASON_BROKEN)) {
                // matching brackets, invalid JSON inside — the catch-and-log path, not "empty"
                return "[{\"title\":\"Törött\",\"summary\":}]";
            }
            Matcher m = SEASON_SENTINEL.matcher(userMessage);
            // default = no seasons: an un-scripted quarter proposes nothing
            return m.find() ? m.group(1) : "[]";
        }
        // mezo-8z79: a scripted empty CHAT answer. Placed AFTER every marker branch on purpose —
        // the advisor's own verdict call carries the user message inside its payload, and it must
        // keep answering JSON rather than inheriting this emptiness.
        if (userMessage.contains(EMPTY_ANSWER)) {
            return "";
        }
        // Scrape extraction (mezo-8vum): the served product-page text embeds [fake-scrape:{json}];
        // returning the JSON verbatim runs the real fetch->strip->prompt->parse path. A page WITHOUT
        // the sentinel falls through to the prompt echo below (unparseable -> 502), as ITs assert.
        Matcher scrape = SCRAPE_SENTINEL.matcher(userMessage);
        if (scrape.find()) {
            return scrape.group(1);
        }
        // Meal draft (mezo-78rn) text-only path: a [fake-meal:{json}] planted in the user text is
        // returned verbatim; the multimodal override handles the photo path (sentinel in the bytes).
        Matcher meal = MEAL_SENTINEL.matcher(userMessage);
        if (meal.find()) {
            return meal.group(1);
        }
        // Recipe breakdown prose (mezo-bw3y): sentinel planted in the recipe name; no sentinel ->
        // prompt echo -> unparseable -> deterministic-envelope degrade (as the ITs assert).
        Matcher recipeFit = RECIPE_FIT_SENTINEL.matcher(userMessage);
        if (recipeFit.find()) {
            return recipeFit.group(1);
        }
        // Meal coach verdicts (mezo-mr4n): sentinel planted in a meal TITLE (the prompt carries the
        // name); no sentinel -> prompt echo -> unparseable -> silent degrade, which the ITs assert.
        Matcher mealCoach = MEAL_COACH_SENTINEL.matcher(userMessage);
        if (mealCoach.find()) {
            return mealCoach.group(1);
        }
        // Recipe import (Boop B4): sentinel planted in the page / pasted text; no sentinel -> prompt
        // echo -> unparseable -> 502, as the ITs assert.
        Matcher recipeImport = RECIPE_IMPORT_SENTINEL.matcher(userMessage);
        if (recipeImport.find()) {
            return recipeImport.group(1);
        }
        // „Ezt főztem" (mezo-r36n9.63): the read is scripted by a sentinel in the typed note; the pick
        // is answered deterministically from the candidates the server listed.
        Matcher cooked = COOKED_SENTINEL.matcher(userMessage);
        if (cooked.find()) {
            return cooked.group(1);
        }
        if (systemPrompt.startsWith(io.mrkuhne.mezo.feature.recipe.service.RecipeCookedSelection.SYSTEM_PROMPT)) {
            return cookedPickAnswer(userMessage);
        }
        // Pantry quick-add estimate (mezo-r36n9.63): the user message is only the food's NAME, so the
        // answer is canned — plausible per-100-g facts, or a self-contradicting one for the marker name.
        if (systemPrompt.startsWith(io.mrkuhne.mezo.feature.pantry.service.PantryQuickAddService.SYSTEM_PROMPT)) {
            return userMessage.contains(ESTIMATE_IMPLAUSIBLE_NAME) ? ESTIMATE_IMPLAUSIBLE_ANSWER : ESTIMATE_CANNED_ANSWER;
        }
        // Receptműhely turn (mezo-92pb): sentinel planted in the user message is returned verbatim;
        // no sentinel -> prompt echo -> unparseable -> 502, as the ITs assert.
        Matcher workshop = WORKSHOP_SENTINEL.matcher(userMessage);
        if (workshop.find()) {
            return workshop.group(1);
        }
        if (systemPrompt.startsWith(GearClassifier.PROMPT)) {
            // Mirror the deterministic analyzer so fixture questions classify the way a reader
            // expects; anything it cannot settle becomes ANALYSIS, exactly like the router.
            return GEAR_ANALYZER.analyze(userMessage).orElse(TurnGear.ANALYSIS).name();
        }
        if (userMessage.contains(ACTION_CLAIM_ONCE)) {
            return actionClaimOnceAnswer(systemPrompt);
        }
        return PREFIX + " system=[" + systemPrompt + "]"
                + " history=[" + ChatHistory.render(history) + "]"
                + " user=[" + userMessage + "]"
                + String.join("", toolEchoes(userMessage, tools, toolContext));
    }

    /** The deterministic „Ezt főztem" pick: first candidate chosen, the next two runners-up (see
     *  {@link #COOKED_PICK_NONE}). Reads the line/candidate layout {@code RecipeCookedSelection} writes. */
    private static String cookedPickAnswer(String userMessage) {
        List<String> picks = new ArrayList<>();
        String line = null;
        boolean none = false;
        List<String> ids = new ArrayList<>();
        // A trailing head row flushes the last real line (its own entry is never emitted).
        for (String row : (userMessage + "\nLINE 0 said: end").split("\n")) {
            Matcher head = COOKED_PICK_LINE.matcher(row);
            if (head.matches()) {
                if (line != null) {
                    String chosen = none || ids.isEmpty() ? "null" : "\"" + ids.get(0) + "\"";
                    List<String> rest = none ? ids : ids.subList(Math.min(1, ids.size()), ids.size());
                    String runners = rest.stream().limit(2).map(id -> "\"" + id + "\"")
                            .collect(java.util.stream.Collectors.joining(","));
                    picks.add("{\"line\":" + line + ",\"chosen\":" + chosen + ",\"runnersUp\":[" + runners + "]}");
                }
                line = head.group(1);
                none = head.group(2).contains(COOKED_PICK_NONE);
                ids = new ArrayList<>();
                continue;
            }
            Matcher candidate = COOKED_PICK_CANDIDATE.matcher(row);
            if (candidate.find()) {
                ids.add(candidate.group(1));
            }
        }
        return "{\"picks\":[" + String.join(",", picks) + "]}";
    }

    @Override
    public String complete(String systemPrompt, String userMessage, byte[] imageBytes, String mimeType) {
        named("A model call");
        Matcher meal = MEAL_SENTINEL.matcher(userMessage == null ? "" : userMessage);
        if (meal.find()) {
            return meal.group(1);
        }
        if (imageBytes != null) {
            // A "photo" in ITs is just the UTF-8 sentinel text — decode and re-match so photo-only
            // ITs drive canned JSON through the real multipart plumbing.
            Matcher img = MEAL_SENTINEL.matcher(new String(imageBytes, StandardCharsets.UTF_8));
            if (img.find()) {
                return img.group(1);
            }
        }
        return complete(systemPrompt, userMessage);
    }

    @Override
    public String complete(String systemPrompt, String userMessage, List<InlineImage> images) {
        named("A model call");
        if (systemPrompt.startsWith(PHOTO_NOTE_MARKER_MIRROR)) { // mezo-r36n9.313
            return "Például: egy tál zabkása áfonyával és egy bögre kávé.";
        }
        if (systemPrompt.startsWith(FILE_NOTE_MARKER_MIRROR)) { // mezo-r36n9.314
            return "Például: egy négyhetes edzésterv napokra bontva.";
        }
        // Photo import (mezo-d8tr): a "photo" in ITs is the UTF-8 sentinel text — decode EVERY
        // image so the two-photo path is exercised; no sentinel -> prompt echo -> the caller's
        // parse fails -> 502, which is exactly the extraction-failure path ITs assert.
        for (InlineImage img : images) {
            String decoded = new String(img.bytes(), StandardCharsets.UTF_8);
            Matcher m = PHOTO_SENTINEL.matcher(decoded);
            if (m.find()) {
                return m.group(1);
            }
            Matcher recipe = RECIPE_IMPORT_SENTINEL.matcher(decoded); // Boop B4 recipe photo
            if (recipe.find()) {
                return recipe.group(1);
            }
            Matcher cooked = COOKED_SENTINEL.matcher(decoded); // „Ezt főztem" capture photo
            if (cooked.find()) {
                return cooked.group(1);
            }
        }
        return complete(systemPrompt, userMessage);
    }

    /**
     * Voice input (mezo-at8x.4): an IT "recording" is the UTF-8 sentinel text, so the whole
     * multipart -> service -> port chain runs deterministically. No sentinel -> prompt echo,
     * which is what the "unusable model answer" path asserts.
     */
    @Override
    public String complete(String systemPrompt, String userMessage, InlineAudio audio) {
        named("A model call");
        Matcher m = TRANSCRIPT_SENTINEL.matcher(new String(audio.bytes(), StandardCharsets.UTF_8));
        return m.find() ? m.group(1) : complete(systemPrompt, userMessage);
    }

    /** {@link #SUGGEST_COUNT_SENTINEL}: N valid, distinct, grounded suggestions — fixed skillKey
     *  ({@code mindset}) / chainKey ({@code MORNING}) / xp (10) so ITs only need to seed those two
     *  as real data; only the title varies, so the over-cap script fits comfortably under
     *  {@code hint}'s 200-char cap regardless of N. */
    private static String habitSuggestionsCount(int n) {
        StringBuilder items = new StringBuilder();
        for (int i = 0; i < n; i++) {
            if (i > 0) {
                items.append(',');
            }
            items.append("{\"title\":\"Javaslat ").append(i)
                    .append("\",\"skillKey\":\"mindset\",\"xp\":10,\"chainKey\":\"MORNING\"}");
        }
        return "[" + items + "]";
    }

    /**
     * Deterministic, STATELESS verdict scripting (V1.3): the verdict payload embeds the checked
     * answer, and the echo embeds the prompts in every answer — so attempt-2 answers contain the
     * retry header, which is how {@link #VIOLATE_ONCE} "passes" the retry without the fake keeping
     * state. {@link #VIOLATE_ALWAYS} ignores the header (degraded path); {@link #VERDICT_BROKEN}
     * returns non-JSON (fail-open path).
     */
    /** {@link #ACTION_CLAIM_ONCE}'s scripting: fabricate on round 1, self-heal on the retry —
     *  {@code promptHalf} is whichever prompt fragment carries {@link AdvisorRetry#RETRY_MARKER}
     *  once the chain appends its corrective block. The clean branch names the action with an
     *  infinitive ("felírni"), never a configured past-tense term, so it never re-trips the check. */
    private static String actionClaimOnceAnswer(String promptHalf) {
        return promptHalf != null && promptHalf.contains(AdvisorRetry.RETRY_MARKER)
                ? "Ezt te tudod felírni, ha szeretnéd."
                : "Felírtam: teszt étel.";
    }

    private String verdictAnswer(String userMessage) {
        if (userMessage.contains(VERDICT_BROKEN)) {
            return "ez nem json";
        }
        if (userMessage.contains(TOOL_RESULT_SEEN_SENTINEL)) {
            return "{\"redundantQuestion\":true,\"unmarkedClaim\":false,\"reason\":\"tool-result-seen\"}";
        }
        if (userMessage.contains(HISTORY_SEEN_SENTINEL)) {
            return "{\"redundantQuestion\":true,\"unmarkedClaim\":false,\"reason\":\"history-seen\"}";
        }
        // mezo-q71s: a jelölt sejtés kifejezetten TISZTA ítéletet kap — ez rögzíti a politikát
        // a fake oldalán is, nem csak a valódi bíráló promptjában.
        if (userMessage.contains(MARKED_SPECULATION)) {
            return "{\"redundantQuestion\":false,\"unmarkedClaim\":false,\"reason\":\"jelölt sejtés\"}";
        }
        if (userMessage.contains(UNMARKED_CLAIM_SENTINEL)) {
            return "{\"redundantQuestion\":false,\"unmarkedClaim\":true,\"reason\":\"jelöletlen állítás\"}";
        }
        boolean retryRound = userMessage.contains(AdvisorRetry.RETRY_MARKER);
        if (userMessage.contains(VIOLATE_ALWAYS) || (userMessage.contains(VIOLATE_ONCE) && !retryRound)) {
            return "{\"redundantQuestion\":true,\"unmarkedClaim\":false,\"reason\":\"ismert tényre kérdez rá\"}";
        }
        return "{\"redundantQuestion\":false,\"unmarkedClaim\":false,\"reason\":\"\"}";
    }

    /**
     * Extraction calls answer deterministically: the {@code [fake-facts:…]} sentinel payload found
     * in the turn content becomes the "LLM" answer (a flat JSON array of fact objects, or any
     * malformed payload a test scripts), {@code []} when the turn carries no sentinel.
     */
    private String factsAnswer(String userMessage) {
        Matcher m = FACTS_SENTINEL.matcher(userMessage);
        return m.find() ? m.group(1) : "[]";
    }

    /**
     * The evening edition's deterministic voice (csapatfal H3, mezo-a9bo7.14). Unscripted, it reads
     * the prompt's post blocks back and answers one {@link #editionBody} per post — a real answer
     * shape that passes the fact guard, so an IT gets {@code voiced=true} without a model.
     * {@link #EDITION_MALFORMED} and {@link #EDITION_JSON_SENTINEL} (both planted in a candidate's
     * record text) script the two failure shapes. A post block with a {@code vendégek:} line (H4)
     * also gets one {@link #EDITION_GUEST_BODY} per listed guest.
     */
    private static String editionAnswer(String userMessage) {
        if (userMessage.contains(EDITION_MALFORMED)) {
            return "not-json";
        }
        Matcher scripted = EDITION_JSON_SENTINEL.matcher(userMessage);
        if (scripted.find()) {
            return new String(java.util.Base64.getDecoder().decode(scripted.group(1)),
                    java.nio.charset.StandardCharsets.UTF_8);
        }
        var guests = editionUserGuests(userMessage);
        StringBuilder sb = new StringBuilder("[");
        for (var post : editionUserPosts(userMessage).entrySet()) {
            if (sb.length() > 1) {
                sb.append(',');
            }
            sb.append("{\"rank\":").append(post.getKey())
                    .append(",\"body\":\"").append(jsonEscape(editionBody(post.getValue()))).append('"');
            List<String> postGuests = guests.getOrDefault(post.getKey(), List.of());
            if (!postGuests.isEmpty()) {
                sb.append(",\"guests\":[");
                for (int i = 0; i < postGuests.size(); i++) {
                    sb.append(i > 0 ? "," : "").append("{\"character\":\"").append(jsonEscape(postGuests.get(i)))
                            .append("\",\"body\":\"").append(jsonEscape(EDITION_GUEST_BODY)).append("\"}");
                }
                sb.append(']');
            }
            sb.append('}');
        }
        return sb.append(']').toString();
    }

    /**
     * The team chat's deterministic voice (csapatfal Act III, mezo-a9bo7.22): reads the prompt's
     * {@code tények:} block back ({@code - } lines) for the owner line, answers a guest line only
     * when a {@code vendég:} line asks for one and a Szkeptikus line only when a {@code szkeptikus:}
     * line does.
     */
    private static String teamChatAnswer(String userMessage) {
        if (userMessage.contains(TEAM_CHAT_MALFORMED)) {
            return "not-json";
        }
        String firstFact = null;
        boolean inFacts = false;
        boolean guest = false;
        boolean skeptic = false;
        for (String line : userMessage.split("\n", -1)) {
            if (line.equals("tények:")) {
                inFacts = true;
                continue;
            }
            if (inFacts && line.startsWith("- ")) {
                if (firstFact == null) {
                    firstFact = line.substring(2);
                }
                continue;
            }
            inFacts = false;
            guest |= line.startsWith("vendég: ");
            skeptic |= line.startsWith("szkeptikus: ");
        }
        return "{\"owner\":\"" + jsonEscape(teamChatOwnerBody(firstFact)) + "\","
                + "\"guest\":" + (guest ? "\"" + jsonEscape(TEAM_CHAT_GUEST_BODY) + "\"" : "null") + ","
                + "\"skeptic\":" + (skeptic ? "\"" + jsonEscape(TEAM_CHAT_SKEPTIC_BODY) + "\"" : "null") + "}";
    }

    /** rank -> guest keys, read back from the edition prompt's {@code vendégek: A; B} lines (H4). */
    private static Map<Integer, List<String>> editionUserGuests(String userMessage) {
        var guests = new java.util.HashMap<Integer, List<String>>();
        Integer rank = null;
        for (String line : userMessage.split("\n", -1)) {
            Matcher head = EDITION_POST_HEAD.matcher(line.strip());
            if (head.matches()) {
                rank = Integer.valueOf(head.group(1));
            } else if (rank != null && line.startsWith(EDITION_GUESTS_PREFIX)) {
                guests.put(rank, java.util.Arrays.stream(line.substring(EDITION_GUESTS_PREFIX.length()).split(";"))
                        .map(String::strip)
                        .map(name -> EDITION_GUEST_KEYS.getOrDefault(name, name.toLowerCase(java.util.Locale.ROOT)))
                        .toList());
            }
        }
        return guests;
    }

    /** rank -> record text, read back from the edition prompt's {@code [poszt N]} blocks. */
    private static java.util.SortedMap<Integer, String> editionUserPosts(String userMessage) {
        var posts = new java.util.TreeMap<Integer, String>();
        Integer rank = null;
        for (String line : userMessage.split("\n", -1)) {
            Matcher head = EDITION_POST_HEAD.matcher(line.strip());
            if (head.matches()) {
                rank = Integer.valueOf(head.group(1));
            } else if (rank != null && line.startsWith(EDITION_RECORD_PREFIX)) {
                posts.put(rank, line.substring(EDITION_RECORD_PREFIX.length()).strip());
                rank = null;
            }
        }
        return posts;
    }

    /** Canned cross-talk answer: one SUPPORT stance per listed peer proposal. The CHALLENGE and
     *  NUANCE paths are exercised only through {@link #CHAR_CROSS_TALK_SENTINEL}. */
    private static String crossTalkCannedAnswer(String userMessage) {
        Matcher idx = CHAR_PROPOSAL_INDEX.matcher(userMessage);
        StringBuilder sb = new StringBuilder("[");
        boolean first = true;
        while (idx.find()) {
            if (!first) {
                sb.append(',');
            }
            first = false;
            sb.append("{\"index\":").append(idx.group(1))
                    .append(",\"stance\":\"SUPPORT\",\"argument\":\"Fake állásfoglalás: egyetértek.\"}");
        }
        return sb.append(']').toString();
    }

    /** Scripted konzílium verdict round (mezo-1gim.5): for every {@code P<n>} the user message
     *  numbers, a deterministic KEEP verdict — index-complete, so the round's per-proposal default
     *  logic is exercised only through {@link #CHAR_SKEPTIC_SENTINEL}. */
    private static String skepticCannedAnswer(String userMessage) {
        Matcher idx = CHAR_PROPOSAL_INDEX.matcher(userMessage);
        StringBuilder sb = new StringBuilder("[");
        boolean first = true;
        while (idx.find()) {
            if (!first) {
                sb.append(',');
            }
            first = false;
            sb.append("{\"index\":").append(idx.group(1))
                    .append(",\"verdict\":\"KEEP\",\"argument\":\"Fake ellenérv: elfogadható.\"}");
        }
        return sb.append(']').toString();
    }

    /** Scripted konzílium verdict round (mezo-1gim.5): for every {@code P<n>} the user message
     *  numbers, a deterministic accepted ruling at confidence 0.60 — index-complete, so the
     *  default-reject path is exercised only through {@link #CHAR_INTEGRATOR_SENTINEL}. */
    private static String integratorCannedAnswer(String userMessage) {
        Matcher idx = CHAR_PROPOSAL_INDEX.matcher(userMessage);
        StringBuilder rulings = new StringBuilder();
        boolean first = true;
        while (idx.find()) {
            if (!first) {
                rulings.append(',');
            }
            first = false;
            rulings.append("{\"index\":").append(idx.group(1))
                    .append(",\"accept\":true,\"confidence\":0.6,\"effect\":\"REMOVE\",\"reason\":\"Fake döntés.\"}");
        }
        return "{\"rulings\":[" + rulings + "],\"chapters\":[]}";
    }

    /**
     * Summary calls (V2.2) answer deterministically: a {@code [fake-summary:…]} sentinel in the
     * digest (plant it via a check-in note) becomes the narrative verbatim; otherwise the digest
     * is echoed inside {@code ÖSSZEFOGLALÓ(…)} so ITs can assert real day-facts land in the
     * persisted narrative without any LLM.
     */
    private String summaryAnswer(String userMessage) {
        Matcher m = SUMMARY_SENTINEL.matcher(userMessage);
        return m.find() ? m.group(1) : "ÖSSZEFOGLALÓ(" + userMessage + ")";
    }

    @Override
    public Flux<String> stream(String systemPrompt, List<Turn> history, String userMessage,
                               List<ToolCallback> tools, Map<String, Object> toolContext) {
        named("A model call");
        turnPhotos.add(TurnImages.current().imagesFor(userMessage).size()); // mezo-r36n9.313
        recordDocument(userMessage); // mezo-r36n9.314
        if (userMessage.contains(FAIL_STREAM)) {
            return Flux.concat(
                Flux.just(PREFIX),
                Flux.error(new IllegalStateException("FAKE-LLM forced stream failure")));
        }
        // mezo-8z79: a candidate with no text parts — the stream simply completes with nothing.
        if (userMessage.contains(EMPTY_ANSWER)) {
            return Flux.empty();
        }
        // S9.8: attempt-1 on the streamed tool-carrying (LEGACY) path never carries the retry
        // header — a retry always runs through the non-streamed complete(...) instead — so this
        // always fabricates; actionClaimOnceAnswer's self-heal fires only on that later call.
        if (userMessage.contains(ACTION_CLAIM_ONCE)) {
            return Flux.just(actionClaimOnceAnswer(null));
        }
        List<String> chunks = new ArrayList<>(List.of(
            PREFIX,
            " system=[" + systemPrompt + "]",
            " history=[" + ChatHistory.render(history) + "]",
            " user=[" + userMessage + "]"));
        chunks.addAll(toolEchoes(userMessage, tools, toolContext));
        return Flux.fromIterable(chunks);
    }

    /**
     * The tool-free smart-tier entry point (mezo-rj214.7): overridden — rather than left on the
     * interface default — so a CHAT-gear turn is provably distinguishable from the ordinary
     * {@link #complete(String, List, String, List, Map)} echo. The shape otherwise matches that
     * echo character-for-character so the existing prompt-order ITs stay unaffected.
     *
     * <p>It honours the same failure sentinels as the tool-carrying twins: a provider outage and a
     * text-free candidate are provider behaviours, not gear behaviours, so a CHAT turn must be
     * scriptable into them exactly like every other turn.
     */
    @Override
    public String completeSmart(String systemPrompt, String turnContext, List<Turn> history,
                                String userMessage) {
        named("A model call");
        turnPhotos.add(TurnImages.current().imagesFor(userMessage).size()); // mezo-r36n9.313
        recordDocument(userMessage); // mezo-r36n9.314
        // mezo-renhu: the hypothesis critique/revision moved its shared weekly context into
        // turnContext (the cacheable head) and kept only the hypothesis in the user message.
        // Re-joined, they reach the one-shot dispatch exactly as before: the marker still leads the
        // system prompt, and the sentinels are read from the user message, i.e. the hypothesis.
        if (systemPrompt.startsWith(HypothesisPipelineService.CRITIQUE_MARKER)
                || systemPrompt.startsWith(HypothesisPipelineService.REVISE_MARKER)) {
            return complete(CompanionLlm.joinInstructions(systemPrompt, turnContext), history, userMessage,
                    List.of(), Map.of());
        }
        if (userMessage.contains(FAIL_COMPLETE) || systemPrompt.contains(FAIL_COMPLETE)) {
            throw new IllegalStateException("FAKE-LLM forced complete failure");
        }
        if (userMessage.contains(EMPTY_ANSWER)) {
            return "";
        }
        if (systemPrompt.startsWith("KONTEXTUSOS-MEZO-UZENET")) {
            feedSmartCalls.incrementAndGet();
            if (!userMessage.contains("[Feed: csak végső válasz]")
                    && (!userMessage.contains("ESZKÖZHÍVÁSOK ÉS A KIMENETÜK:")
                        || userMessage.contains("[fake-feed-repeat-read]"))) {
                var requested = new java.util.StringJoiner(",");
                var match = TOOL_SENTINEL.matcher(userMessage);
                while (match.find()) requested.add("{\"tool\":\"" + match.group(1) + "\",\"args\":"
                        + (match.group(2) == null ? "{}" : match.group(2)) + ",\"why\":\"fixture read\"}");
                if (requested.length() > 0) return "{\"needsData\":true,\"steps\":[" + requested + "]}";
            }
            return complete(systemPrompt, history, userMessage, List.of(), Map.of());
        }
        if (systemPrompt.startsWith(TurnPlanner.PROMPT_MARKER)) {
            if (turnContext.contains("[Beszélgetési adat-előkészítés]")) {
                if (userMessage.contains("[fake-broken-conversation-plan]")) {
                    return PLANNER_NO_SCRIPT;
                }
                // The planner's own digest closes its context: "nincs" there means no tool ran yet. Looking for
                // the digest header anywhere would also find it inside a recalled earlier answer (this fake's
                // answers echo their whole prompt), and a first round would pass for a second one.
                if (!turnContext.endsWith(PLANNER_NO_OUTCOMES)) {
                    Matcher next = Pattern.compile("\\[fake-next-plan:(\\{.*})]", Pattern.DOTALL).matcher(userMessage);
                    if (next.find() && !turnContext.contains("- get_personal_context(")) {
                        return next.group(1);
                    }
                    return "{\"needsData\":false,\"steps\":[]}";
                }
                Matcher first = FAKE_PLAN.matcher(userMessage);
                // Separate adjacent scripted plans before the legacy greedy capture.
                String scripted = first.find() ? first.group(1).split("] \\[fake-next-plan:", 2)[0] : null;
                return scripted == null ? "{\"needsData\":false,\"steps\":[]}" : scripted;
            }
            Matcher plan = FAKE_PLAN.matcher(userMessage);
            return plan.find() ? plan.group(1) : PLANNER_NO_SCRIPT;
        }
        // see lastAdvisorRetryActor's own javadoc — this IS the chain's corrective-retry call
        // whenever turnContext carries the retry header (only ever true past the planner branch
        // above, since the chain never retries the plan itself).
        if (turnContext.contains(AdvisorRetry.RETRY_MARKER)) {
            lastAdvisorRetryActor = LlmActorContext.capture();
        }
        if (userMessage.contains(ACTION_CLAIM_ONCE)) {
            return actionClaimOnceAnswer(turnContext);
        }
        if (turnContext.contains(ANSWERER_DIGEST_PREFIX)) {
            if (userMessage.contains(FAIL_ANSWERER)) {
                throw new IllegalStateException("FAKE-LLM forced answerer-only failure");
            }
            if (turnContext.contains("[Adathiány]")) {
                Matcher datagap = FAKE_DATAGAP.matcher(userMessage);
                if (datagap.find()) {
                    return "[TOVÁBBI-ADAT: " + datagap.group(1) + "]";
                }
            }
            return ANSWER_SENTINEL + " " + PREFIX
                + " system=[" + CompanionLlm.joinInstructions(systemPrompt, turnContext) + "]"
                + " history=[" + ChatHistory.render(history) + "]"
                + " user=[" + userMessage + "]";
        }
        return CHAT_GEAR_SENTINEL + " " + PREFIX
            + " system=[" + CompanionLlm.joinInstructions(systemPrompt, turnContext) + "]"
            + " history=[" + ChatHistory.render(history) + "]"
            + " user=[" + userMessage + "]";
    }

    /**
     * Streamed twin of {@link #completeSmart(String, String, List, String)} — including the
     * streamed failure shapes: {@link #FAIL_STREAM} errors mid-stream after one chunk, and
     * {@link #EMPTY_ANSWER} completes with no text at all (mezo-8z79).
     */
    @Override
    public Flux<String> streamSmart(String systemPrompt, String turnContext, List<Turn> history,
                                    String userMessage) {
        named("A model call");
        turnPhotos.add(TurnImages.current().imagesFor(userMessage).size()); // mezo-r36n9.313
        recordDocument(userMessage); // mezo-r36n9.314
        if (userMessage.contains(FAIL_STREAM)) {
            return Flux.concat(
                Flux.just(PREFIX),
                Flux.error(new IllegalStateException("FAKE-LLM forced stream failure")));
        }
        if (userMessage.contains(EMPTY_ANSWER)) {
            return Flux.empty();
        }
        String answer = completeSmart(systemPrompt, turnContext, history, userMessage);
        if (turnContext.contains("[Beszélgetés]")) {
            return Flux.fromIterable(java.util.stream.IntStream.iterate(0, i -> i < answer.length(), i -> i + 32)
                    .mapToObj(i -> answer.substring(i, Math.min(i + 32, answer.length()))).toList());
        }
        return Flux.just(answer);
    }

    /** Minimal JSON string escaping (backslash, quote, control chars) for {@link #CHAR_PROPOSALS_ECHO},
     *  {@link #LIFEGOAL_PROPOSE_SYSTEM_ECHO} and {@link #editionAnswer} — each embeds assembled
     *  prompt text as one JSON string value. */
    private static String jsonEscape(String raw) {
        return raw.replace("\\", "\\\\").replace("\"", "\\\"")
                .replace("\n", "\\n").replace("\r", "\\r").replace("\t", "\\t");
    }

    /** Every sentinel executes the matching REAL callback; unknown names echo UNKNOWN. */
    private List<String> toolEchoes(String userMessage, List<ToolCallback> tools, Map<String, Object> toolContext) {
        List<String> echoes = new ArrayList<>();
        Matcher m = TOOL_SENTINEL.matcher(userMessage);
        while (m.find()) {
            String name = m.group(1);
            String args = m.group(2) != null ? m.group(2) : "{}";
            String result = tools.stream()
                    .filter(cb -> cb.getToolDefinition().name().equals(name))
                    .findFirst()
                    .map(cb -> cb.call(args, new ToolContext(toolContext)))
                    .orElse("UNKNOWN");
            echoes.add(" tool:" + name + "=[" + result + "]");
        }
        return echoes;
    }
}
