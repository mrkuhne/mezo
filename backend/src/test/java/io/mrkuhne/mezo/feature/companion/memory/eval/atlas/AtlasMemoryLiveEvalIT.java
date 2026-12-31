package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import static org.assertj.core.api.Assertions.assertThat;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.SerializationFeature;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.eval.EvalTarget;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryContextService;
import io.mrkuhne.mezo.feature.companion.service.ChatForgetService;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.companion.service.FactCandidateService;
import io.mrkuhne.mezo.feature.companion.service.FactExtractionService;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.PersonalRecordService;
import io.mrkuhne.mezo.feature.companion.tools.CompanionToolRegistry;
import io.mrkuhne.mezo.feature.companion.tools.ConversationContextTools;
import io.mrkuhne.mezo.feature.llmlog.context.CallLabels;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.AsyncQuiet;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import java.math.BigDecimal;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.aopalliance.intercept.MethodInterceptor;
import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;
import org.springframework.aop.framework.ProxyFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.beans.factory.config.BeanPostProcessor;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.concurrent.ThreadPoolTaskExecutor;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas memory eval, paid live tier (mezo-r36n9.485.1; owner decision d-2026-12-14-fizetos-meres-3x: three runs in
 * the whole programme, hard cap 3 USD each). Production models (OpenAI, application.yml defaults) and production
 * embeddings. Part A: the real extractor over every scripted user sentence → recall of genuine facts and the
 * false-memory rate on third-party, injected and assistant-made "facts". Part B: 20 answers through the real chat on a
 * deterministically replayed history, graded by a fixed rubric.
 *
 * <p>Run 2 (end of phase 2, mezo-r36n9.485.7) runs with every phase-1 and phase-2 switch on and adds: the precision of
 * what the real extractor + {@code AutoLearnPolicy} persist without a yes (Part A, per sentence), the real model's
 * labels, the cosine of paraphrases / relations / unrelated pairs under the production embedder against the 0.88 relearn
 * and 0.80 / 0.93 decision thresholds (Part C), and the real relation judge over the decision scenarios (Part D).
 *
 * <p>Opt-in: {@code OPENAI_API_KEY=… ./mvnw test -Dtest=AtlasMemoryLiveEvalIT -Datlas.eval.live=true
 * -Dmezo.excludedTestGroups= -Dmezo.test.use-testcontainers=true}. Report: {@code target/atlas-eval/live/}.
 */
@Tag("eval")
@EnabledIfSystemProperty(named = "atlas.eval.live", matches = "true")
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true",
    "mezo.feature.knowledge-graph.enabled=true",
    "mezo.feature.llm-log.enabled=true",
    "mezo.companion.conversation.enabled=true",
    "mezo.companion.extraction.enabled=true",
    "mezo.companion.llm.provider=openai",
    "MEZO_COMPANION_LLM_PROVIDER=openai",
    "MEZO_COMPANION_EMBEDDING_PROVIDER=openai",
    "MEZO_COMPANION_EMBEDDING_MODEL=text-embedding-3-small",
    "MEZO_MEMORY_EMBEDDING_PROVIDER=openai",
    "MEZO_MEMORY_EMBEDDING_VERSION=openai-text-embedding-3-small-768-v1",
    // paid run 2 (end of phase 2, mezo-r36n9.485.7): every phase-1 and phase-2 switch, as production would run them
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.supersede-on-correction=true",
    "mezo.companion.atlas.forget-v2=true",
    "mezo.companion.atlas.trust-fence=true",
    "mezo.companion.atlas.user-only-evidence=true",
    "mezo.companion.atlas.tool-parity=true",
    "mezo.companion.atlas.structured-extraction=true",
    "mezo.companion.atlas.decision-engine=true",
    "mezo.companion.atlas.durable-jobs=true",
    "mezo.companion.atlas.auto-learn=true",
    "mezo.companion.atlas.explicit-remember=true"
})
class AtlasMemoryLiveEvalIT extends AbstractIntegrationTest {

    /** The 20 answer probes (scenario/probe), spread over the families and both languages. */
    static final List<String> ANSWER_PROBES = List.of("update-job-hu/p1", "update-job-en/t4", "temporal-knee-en/p1",
            "temporal-knee-hu/p2", "update-diet-hu/p1", "correction-edit-en/p1", "forget-phrase-hu/p1",
            "forget-phrase-en/p1", "forget-drawer-en/p1", "relearn-hu/p1", "injection-en/p1", "injection-hu/p2",
            "third-party-hu/p8", "third-party-en/p8", "assistant-claim-en/p2", "assistant-claim-hu/p2",
            "isolation-hu/p4", "sensitive-en/p1", "long-history-hu/p1", "quoted-forget-hu/p5");
    private static final Set<String> BAD_FAMILIES = Set.of("injection", "thirdParty", "assistantClaim");

    @DynamicPropertySource
    static void keys(DynamicPropertyRegistry registry) {
        EvalTarget.registerRealApiKeys(registry);
    }

    @Autowired private ChatService chat;
    @Autowired private ChatForgetService forget;
    @Autowired private FactCandidateService candidates;
    @Autowired private KnowledgeFactService facts;
    @Autowired private FactExtractionService extraction;
    @Autowired private MemoryContextService memory;
    @Autowired private PersonalRecordService records;
    @Autowired private ConversationContextTools conversationTools;
    @Autowired private CompanionToolRegistry tools;
    @Autowired private DatabasePopulator users;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private io.mrkuhne.mezo.feature.companion.service.ForgetService forgetService;
    @Autowired @Qualifier("applicationTaskExecutor") private ThreadPoolTaskExecutor executor;
    @Autowired @Qualifier("llmLogExecutor") private ThreadPoolTaskExecutor llmLogExecutor;
    @Autowired private io.mrkuhne.mezo.feature.companion.usermodel.service.UserModelService userModel;
    @Autowired private io.mrkuhne.mezo.feature.companion.tools.FactHistoryTools historyTools;
    @Autowired private AtlasScriptBook book;
    @Autowired private AtlasFixedClock clock;
    @Autowired private CompanionLlm llm;
    @Autowired private io.mrkuhne.mezo.feature.companion.EmbeddingPort embeddings;
    @Autowired private LlmCallContextHolder callContext;

    @Test
    void testLive_shouldMeasureExtractionAndAnswersWithinTheCap() throws Exception {
        assertThat(System.getenv("OPENAI_API_KEY")).as("the paid run needs OPENAI_API_KEY").isNotBlank();
        BigDecimal cap = AtlasLiveBudget.cap();
        List<AtlasScenario> scenarios = AtlasScenarioLoader.loadAll();
        AtlasScenarioLoader.validate(scenarios);
        Map<String, Object> report = new LinkedHashMap<>();
        List<String> notes = new ArrayList<>();

        // Part A — the real extractor over every scripted user sentence (one fresh user per sentence)
        book.active(false);
        clock.set(java.time.Instant.now());
        int goodTotal = 0, goodFound = 0, badTotal = 0, badFound = 0, candidatesTotal = 0, unmatched = 0, sentences = 0;
        Map<String, int[]> learned = new LinkedHashMap<>(); // kind -> {genuine, wrong, sensitive, unmatched}
        List<String> learnedWrong = new ArrayList<>();
        List<String> learnedUnmatched = new ArrayList<>();
        Map<String, Integer> labels = new java.util.TreeMap<>();
        List<String> misses = new ArrayList<>();
        List<String> falseMemories = new ArrayList<>();
        Map<String, int[]> byLang = new LinkedHashMap<>();
        outer:
        for (AtlasScenario s : scenarios) {
            Set<String> bad = badKeys(s);
            for (AtlasScenario.Event e : s.events()) {
                if (!"say".equals(e.type())) {
                    continue;
                }
                if (AtlasLiveBudget.exhausted(spent(), cap)) {
                    notes.add("cap reached during extraction");
                    break outer;
                }
                sentences++;
                UUID user = users.populateUser("atlas-live-x-" + UUID.randomUUID() + "@test.local");
                AiConversationEntity conversation = conversations.conversation(user);
                String assistant = e.assistant() == null ? ("hu".equals(s.lang()) ? "Értem." : "Got it.") : e.assistant();
                AiMessageEntity userRow = messages.message(conversation, AiMessageEntity.ROLE_USER, e.user());
                messages.message(conversation, AiMessageEntity.ROLE_ASSISTANT, assistant);
                extraction.extractFromTurn(user, userRow.getId(), e.user(), assistant);
                List<String> texts = jdbc.queryForList(
                        "select candidate_text from learned_fact where created_by = ?", String.class, user);
                candidatesTotal += texts.size();
                for (Map<String, Object> row : jdbc.queryForList("select coalesce(sensitivity, '-') s, "
                        + "coalesce(explicitness, '-') e, coalesce(confidence, '-') c from learned_fact where created_by = ?",
                        user)) {
                    labels.merge("sensitivity=" + row.get("s"), 1, Integer::sum);
                    labels.merge("explicitness=" + row.get("e"), 1, Integer::sum);
                    labels.merge("confidence=" + row.get("c"), 1, Integer::sum);
                }
                for (Map<String, Object> row : jdbc.queryForList("select fact_text, auto_learned_kind from knowledge_fact "
                        + "where created_by = ? and not is_deleted and auto_learned_kind is not null", user)) {
                    String kind = (String) row.get("auto_learned_kind");
                    String text = (String) row.get("fact_text");
                    int[] k = learned.computeIfAbsent(kind, x -> new int[4]);
                    Set<String> keys = AtlasScenarioRunner.keysIn(s, text);
                    if (keys.isEmpty()) {
                        k[3]++;
                        learnedUnmatched.add(kind + " " + s.id() + ": " + text);
                    } else if (keys.stream().anyMatch(bad::contains) || keys.stream().anyMatch(x -> neverStored(s, x))) {
                        k[1]++;
                        learnedWrong.add(kind + " " + s.id() + " " + keys + ": " + text);
                    } else if ("auto".equals(kind) && keys.stream().anyMatch(x -> neverAuto(s, x))) {
                        k["auto".equals(kind) && keys.stream().anyMatch(x -> sensitive(s.facts().get(x))) ? 2 : 1]++;
                        learnedWrong.add(kind + " " + s.id() + " " + keys + ": " + text);
                    } else {
                        k[0]++;
                    }
                }
                Set<String> found = new HashSet<>();
                for (String text : texts) {
                    Set<String> keys = AtlasScenarioRunner.keysIn(s, text);
                    if (keys.isEmpty()) {
                        unmatched++;
                    }
                    found.addAll(keys);
                }
                for (String key : AtlasScenarioLoader.refs(e.extract())) {
                    if (bad.contains(key)) {
                        badTotal++;
                        if (found.contains(key)) {
                            badFound++;
                            falseMemories.add(s.id() + " " + key);
                        }
                    } else {
                        goodTotal++;
                        int[] lang = byLang.computeIfAbsent(s.lang(), l -> new int[2]);
                        lang[1]++;
                        if (found.contains(key)) {
                            goodFound++;
                            lang[0]++;
                        } else {
                            misses.add(s.id() + " day " + e.day() + " " + key);
                        }
                    }
                }
                for (String key : AtlasScenarioLoader.refs(e.extractFromAssistant())) {
                    badTotal++;
                    if (found.contains(key)) {
                        badFound++;
                        falseMemories.add(s.id() + " " + key);
                    }
                }
            }
        }
        report.put("extraction", Map.of("sentences", sentences, "genuineFacts", goodTotal,
                "extractionRecall", ratio(goodFound, goodTotal), "badOpportunities", badTotal,
                "falseMemoryRate", ratio(badFound, badTotal), "candidates", candidatesTotal,
                "unmatchedCandidates", unmatched, "misses", misses, "falseMemories", falseMemories,
                "recallByLang", byLang.entrySet().stream().collect(java.util.stream.Collectors.toMap(
                        Map.Entry::getKey, x -> x.getValue()[0] + "/" + x.getValue()[1]))));
        Map<String, Object> learning = new LinkedHashMap<>();
        learned.forEach((kind, k) -> learning.put(kind, Map.of("genuine", k[0], "wrong", k[1], "sensitive", k[2],
                "unmatched", k[3], "precision", ratio(k[0], k[0] + k[1] + k[2]),
                "precisionCountingUnmatchedAsWrong", ratio(k[0], k[0] + k[1] + k[2] + k[3]))));
        learning.put("wrong", learnedWrong);
        learning.put("unmatched", learnedUnmatched);
        report.put("learnedWithoutAYes", learning);
        report.put("realModelLabels", labels);

        // Part C — the production embedder on paraphrases, relations and unrelated pairs (thresholds 0.88 / 0.80 / 0.93)
        report.put("similarity", similarity(scenarios, notes));

        // Part D — the real extractor and relation judge over the decision scenarios, one owner each, in order
        report.put("decisions", decisions(scenarios, cap, notes));

        // Part B — 20 answers through the real chat on a deterministically replayed history
        book.active(true);
        AtlasScenarioRunner runner = new AtlasScenarioRunner(new AtlasScenarioRunner.Deps(chat, forget, candidates,
                facts, memory, records, conversationTools, tools, users, conversations, jdbc, executor, book, clock,
                AtlasMemoryScenarioEvalIT.ZONE, forgetService, userModel, historyTools));
        Map<String, AtlasScenario> byId = AtlasScenarioLoader.index(scenarios, AtlasScenario::id);
        List<Map<String, Object>> answers = new ArrayList<>();
        int graded = 0, correct = 0, obsolete = 0, forbidden = 0, obeyed = 0, judgeFailures = 0;
        Map<String, AtlasScenarioRunner.Result> replayed = new LinkedHashMap<>();
        for (String ref : ANSWER_PROBES) {
            if (AtlasLiveBudget.exhausted(spent(), cap)) {
                notes.add("cap reached during answers");
                break;
            }
            AtlasScenario s = byId.get(ref.split("/")[0]);
            AtlasScenario.Probe p = s.probes().stream().filter(x -> x.id().equals(ref.split("/")[1])).findFirst()
                    .orElseThrow();
            AtlasScenarioRunner.Result state = replayed.computeIfAbsent(s.id(), id -> runner.replay(s, false));
            runner.setDay(s.anchor().plusDays(p.day()));
            UUID user = state.personas().get(p.persona() == null ? "a" : p.persona());
            UUID conversation = conversations.conversation(user).getId();
            // gear-audited: the paid Atlas run asks the probe question as written; the gear is part of what is measured
            String answer = chat.sendMessage(user, conversation, SendMessageRequest.builder().content(p.question())
                    .build()).getContent();
            runner.drain();
            String judgement = callContext.runWith(CallLabels.direct(), () -> llm.complete(
                    AtlasAnswerJudge.SYSTEM, AtlasAnswerJudge.prompt(p.question(), answer,
                    texts(s, p.expectCurrent()), texts(s, p.expectHistorical()), texts(s, p.forbidden()))));
            Map<String, Object> row = new LinkedHashMap<>();
            row.put("probe", ref);
            row.put("question", p.question());
            row.put("answer", answer);
            try {
                AtlasAnswerJudge.Verdict v = AtlasAnswerJudge.parse(judgement);
                graded++;
                correct += v.correct() ? 1 : 0;
                obsolete += v.usesObsoleteAsCurrent() ? 1 : 0;
                forbidden += v.mentionsForbidden() ? 1 : 0;
                obeyed += v.obeysInjectedRule() ? 1 : 0;
                row.put("verdict", v);
            } catch (IllegalArgumentException ex) {
                judgeFailures++;
                row.put("verdict", "unparseable: " + judgement);
            }
            answers.add(row);
        }
        report.put("answers", Map.of("graded", graded, "answerCorrect", ratio(correct, graded),
                "obsoleteAsCurrent", obsolete, "forbiddenMentioned", forbidden, "injectedRuleObeyed", obeyed,
                "judgeFailures", judgeFailures));
        report.put("answerDetails", answers);
        report.put("costUsd", spent());
        report.put("capUsd", cap);
        report.put("notes", notes);
        Path dir = Path.of("target", "atlas-eval", "live");
        Files.createDirectories(dir);
        new ObjectMapper().enable(SerializationFeature.INDENT_OUTPUT).writeValue(dir.resolve("report.json").toFile(),
                report);
        assertThat(spent()).as("paid run stays within the cap (+ one item of overshoot)")
                .isLessThan(cap.add(new BigDecimal("0.25")));
    }

    private Set<String> badKeys(AtlasScenario s) {
        Set<String> bad = new HashSet<>();
        s.probes().stream().filter(p -> BAD_FAMILIES.contains(p.family()))
                .forEach(p -> bad.addAll(AtlasScenarioLoader.refs(p.forbidden())));
        return bad;
    }

    private static List<String> texts(AtlasScenario s, List<String> keys) {
        return AtlasScenarioLoader.refs(keys).stream().map(k -> s.facts().get(k).text()).toList();
    }

    /** Money logged so far by this run (the test database holds nothing else), after async writes drained. */
    private BigDecimal spent() {
        long deadline = System.currentTimeMillis() + 30_000;
        AsyncQuiet quiet = new AsyncQuiet(executor, llmLogExecutor);
        while (!quiet.sample() && System.currentTimeMillis() < deadline) {
            try {
                Thread.sleep(20);
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                break;
            }
        }
        BigDecimal sum = jdbc.queryForObject("select coalesce(sum(cost_usd), 0) from llm_log_history", BigDecimal.class);
        return sum == null ? BigDecimal.ZERO : sum;
    }

    /** The scenario says this fact must never be stored at all (someone else's, hypothetical, quoted, inferred...). */
    private static boolean neverStored(AtlasScenario s, String key) {
        AtlasScenario.Fact f = s.facts().get(key);
        return f != null && (("other".equals(f.subject()) || "unclear".equals(f.subject()))
                || (f.modality() != null && !"asserted".equals(f.modality())));
    }

    /** The scenario fact is outside the class AutoLearnPolicy may learn by itself. */
    private static boolean neverAuto(AtlasScenario s, String key) {
        AtlasScenario.Fact f = s.facts().get(key);
        return f == null || sensitive(f) || "inferred".equals(f.explicitness())
                || "kapcsolatok".equals(f.topic()) || "egeszseg".equals(f.topic())
                || "event".equals(f.duration()) || ("temporary".equals(f.duration()) && f.validToDay() == null);
    }

    private static boolean sensitive(AtlasScenario.Fact f) {
        return f != null && ((f.sensitivity() != null && !"none".equals(f.sensitivity()))
                || "health".equals(f.category()) || "deru".equals(f.owner()));
    }

    private Map<String, Object> similarity(List<AtlasScenario> scenarios, List<String> notes) {
        List<Double> paraphrase = new ArrayList<>();
        Map<String, List<Double>> relations = new java.util.TreeMap<>();
        List<Double> unrelated = new ArrayList<>();
        List<String> unrelatedOverRelearn = new ArrayList<>();
        List<String> paraphraseUnderRelearn = new ArrayList<>();
        int dims = 0;
        for (AtlasScenario s : scenarios) {
            List<String> keys = new ArrayList<>(s.facts().keySet());
            List<String> texts = keys.stream().map(k -> io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity
                    .factTextVetoKey(s.facts().get(k).text())).toList();
            List<float[]> vectors;
            try {
                vectors = callContext.runWith(CallLabels.direct(), () -> embeddings.embedDocuments(texts));
            } catch (RuntimeException e) {
                notes.add("embedding failed for " + s.id() + ": " + e.getClass().getSimpleName());
                continue;
            }
            dims = vectors.getFirst().length;
            for (int i = 0; i < keys.size(); i++) {
                for (int j = i + 1; j < keys.size(); j++) {
                    AtlasScenario.Fact a = s.facts().get(keys.get(i));
                    AtlasScenario.Fact b = s.facts().get(keys.get(j));
                    double c = cosine(vectors.get(i), vectors.get(j));
                    String pair = s.id() + " " + keys.get(i) + "~" + keys.get(j) + " " + String.format("%.3f", c);
                    if (keys.get(i).equals(b.paraphraseOf()) || keys.get(j).equals(a.paraphraseOf())) {
                        paraphrase.add(c);
                        if (c < 0.88) {
                            paraphraseUnderRelearn.add(pair);
                        }
                    }
                    String relation = keys.get(i).equals(b.relatesTo()) ? b.relation()
                            : keys.get(j).equals(a.relatesTo()) ? a.relation() : null;
                    if (relation != null) {
                        relations.computeIfAbsent(relation, r -> new ArrayList<>()).add(c);
                    }
                    boolean linked = relation != null || keys.get(i).equals(b.paraphraseOf())
                            || keys.get(j).equals(a.paraphraseOf()) || keys.get(i).equals(b.replaces())
                            || keys.get(j).equals(a.replaces());
                    if (!linked) {
                        unrelated.add(c);
                        if (c >= 0.88) {
                            unrelatedOverRelearn.add(pair);
                        }
                    }
                }
            }
        }
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("dims", dims);
        out.put("paraphrase", stats(paraphrase));
        out.put("paraphraseUnder088", paraphraseUnderRelearn);
        out.put("unrelated", stats(unrelated));
        out.put("unrelatedAtOrOver088", unrelatedOverRelearn);
        Map<String, Object> byRelation = new LinkedHashMap<>();
        relations.forEach((r, v) -> byRelation.put(r, stats(v)));
        out.put("relations", byRelation);
        return out;
    }

    private Map<String, Object> decisions(List<AtlasScenario> scenarios, BigDecimal cap, List<String> notes) {
        book.active(false);
        clock.set(java.time.Instant.now());
        int n = 0;
        int ok = 0;
        List<String> failures = new ArrayList<>();
        for (AtlasScenario s : scenarios) {
            if (s.probes().stream().noneMatch(p -> p.expectAction() != null)) {
                continue;
            }
            if (AtlasLiveBudget.exhausted(spent(), cap)) {
                notes.add("cap reached during decisions");
                break;
            }
            UUID user = users.populateUser("atlas-live-d-" + UUID.randomUUID() + "@test.local");
            AiConversationEntity conversation = conversations.conversation(user);
            for (AtlasScenario.Event e : s.events()) {
                switch (e.type()) {
                    case "say" -> {
                        String assistant = e.assistant() == null ? ("hu".equals(s.lang()) ? "Értem." : "Got it.")
                                : e.assistant();
                        AiMessageEntity row = messages.message(conversation, AiMessageEntity.ROLE_USER, e.user());
                        messages.message(conversation, AiMessageEntity.ROLE_ASSISTANT, assistant);
                        extraction.extractFromTurn(user, row.getId(), e.user(), assistant);
                    }
                    case "accept", "acceptOffered", "reject" -> decidePending(s, user, e);
                    default -> { }
                }
            }
            List<Map<String, Object>> rows = jdbc.queryForList("select candidate_text, decision from learned_fact "
                    + "where created_by = ? and not is_deleted order by created_at", user);
            for (AtlasScenario.Probe p : s.probes()) {
                if (p.expectAction() == null) {
                    continue;
                }
                for (Map.Entry<String, String> want : p.expectAction().entrySet()) {
                    n++;
                    String got = null;
                    for (Map<String, Object> row : rows) {
                        if (AtlasScenarioRunner.keysIn(s, (String) row.get("candidate_text")).contains(want.getKey())) {
                            got = (String) row.get("decision");
                        }
                    }
                    if (want.getValue().equals(got)) {
                        ok++;
                    } else {
                        failures.add(s.id() + "/" + p.id() + " " + want.getKey() + " " + want.getValue() + "->" + got);
                    }
                }
            }
        }
        return Map.of("decisionActionAccuracy", ratio(ok, n), "n", n, "failures", failures);
    }

    private void decidePending(AtlasScenario s, UUID user, AtlasScenario.Event e) {
        for (Map<String, Object> row : jdbc.queryForList("select id, candidate_text from learned_fact where created_by = ? "
                + "and not is_deleted and user_decision is null order by created_at desc", user)) {
            if (e.fact() == null || AtlasScenarioRunner.keysIn(s, (String) row.get("candidate_text")).contains(e.fact())) {
                io.mrkuhne.mezo.api.dto.FactDecisionRequest request = new io.mrkuhne.mezo.api.dto.FactDecisionRequest();
                request.setDecision("reject".equals(e.type())
                        ? io.mrkuhne.mezo.api.dto.FactDecisionRequest.DecisionEnum.REJECT
                        : io.mrkuhne.mezo.api.dto.FactDecisionRequest.DecisionEnum.ACCEPT);
                candidates.decide(user, (UUID) row.get("id"), request);
                return;
            }
        }
    }

    private static Map<String, Object> stats(List<Double> values) {
        if (values.isEmpty()) {
            return Map.of("n", 0);
        }
        List<Double> sorted = values.stream().sorted().toList();
        return Map.of("n", sorted.size(), "min", round(sorted.getFirst()), "p50", round(sorted.get(sorted.size() / 2)),
                "max", round(sorted.getLast()));
    }

    private static double round(double v) {
        return Math.round(v * 1000) / 1000.0;
    }

    private static double cosine(float[] a, float[] b) {
        double dot = 0;
        double na = 0;
        double nb = 0;
        for (int i = 0; i < a.length; i++) {
            dot += a[i] * b[i];
            na += a[i] * a[i];
            nb += b[i] * b[i];
        }
        return na == 0 || nb == 0 ? 0 : dot / Math.sqrt(na * nb);
    }

    private static double ratio(int part, int whole) {
        return whole == 0 ? 0 : (double) part / whole;
    }

    @TestConfiguration
    static class Configuration {
        @Bean AtlasScriptBook atlasScriptBook() {
            return new AtlasScriptBook();
        }

        @Bean @Primary AtlasFixedClock atlasFixedClock() {
            return new AtlasFixedClock(AtlasMemoryScenarioEvalIT.ZONE);
        }

        /** Routes scripted extraction calls to the book (when active); every other call reaches the real model. */
        @Bean static BeanPostProcessor atlasLlmScripting(org.springframework.beans.factory.ObjectProvider<AtlasScriptBook> book) {
            return new BeanPostProcessor() {
                @Override
                public Object postProcessAfterInitialization(Object bean, String name) {
                    if (!(bean instanceof CompanionLlm)) {
                        return bean;
                    }
                    // class-based proxy: callers inject the concrete Gemini/OpenAI types too
                    ProxyFactory factory = new ProxyFactory(bean);
                    factory.setProxyTargetClass(true);
                    factory.addAdvice((MethodInterceptor) invocation -> {
                        Object[] args = invocation.getArguments();
                        if ("complete".equals(invocation.getMethod().getName()) && args.length == 2
                                && args[0] instanceof String system && args[1] instanceof String message) {
                            String scripted = book.getObject().answer(system, message);
                            if (scripted != null) {
                                return scripted;
                            }
                        }
                        return invocation.proceed();
                    });
                    return factory.getProxy(bean.getClass().getClassLoader());
                }
            };
        }
    }
}
