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
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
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
    "mezo.companion.memory-platform.serving-mode=NEW"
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
    @Autowired @Qualifier("applicationTaskExecutor") private ThreadPoolTaskExecutor executor;
    @Autowired @Qualifier("llmLogExecutor") private ThreadPoolTaskExecutor llmLogExecutor;
    @Autowired private AtlasScriptBook book;
    @Autowired private AtlasFixedClock clock;
    @Autowired private CompanionLlm llm;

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
        int goodTotal = 0, goodFound = 0, badTotal = 0, badFound = 0, candidatesTotal = 0, unmatched = 0, sentences = 0;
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

        // Part B — 20 answers through the real chat on a deterministically replayed history
        book.active(true);
        AtlasScenarioRunner runner = new AtlasScenarioRunner(new AtlasScenarioRunner.Deps(chat, forget, candidates,
                facts, memory, records, conversationTools, tools, users, conversations, jdbc, executor, book, clock,
                AtlasMemoryScenarioEvalIT.ZONE));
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
            String judgement = llm.complete(AtlasAnswerJudge.SYSTEM, AtlasAnswerJudge.prompt(p.question(), answer,
                    texts(s, p.expectCurrent()), texts(s, p.expectHistorical()), texts(s, p.forbidden())));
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
        while ((llmLogExecutor.getActiveCount() > 0 || !llmLogExecutor.getThreadPoolExecutor().getQueue().isEmpty()
                || executor.getActiveCount() > 0) && System.currentTimeMillis() < deadline) {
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
