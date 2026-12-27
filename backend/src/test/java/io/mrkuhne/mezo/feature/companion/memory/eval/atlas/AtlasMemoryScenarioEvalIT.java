package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.memory.eval.atlas.AtlasEvalMetrics.AtlasReport;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryContextService;
import io.mrkuhne.mezo.feature.companion.service.ChatForgetService;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.companion.service.FactCandidateService;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.PersonalRecordService;
import io.mrkuhne.mezo.feature.companion.tools.CompanionToolRegistry;
import io.mrkuhne.mezo.feature.companion.tools.ConversationContextTools;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import java.nio.file.Path;
import java.time.Clock;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.companion.llm.FakeEmbeddingAdapter;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.concurrent.ThreadPoolTaskExecutor;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas memory eval, deterministic tier (mezo-r36n9.485.1): every scenario under {@code eval/memory/atlas-v1} replayed
 * through the real services with the switches of this context, the report written to {@code target/atlas-eval/}, and
 * the run held to the committed baseline (the ratchet). Not transactional: after-commit listeners must run.
 *
 * <p>Run: {@code ./mvnw test -Dtest=AtlasMemoryScenarioEvalIT -Dmezo.test.use-testcontainers=true}.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true",
    "mezo.feature.knowledge-graph.enabled=true",
    "mezo.companion.conversation.enabled=true",
    "mezo.companion.extraction.enabled=true",
    "mezo.companion.memory-platform.execution.retriever-timeout-ms=5000",
    // Atlas 3.2: the nightly job is a bean here so a scenario's "night" runs the real job (driven by hand, never by cron)
    "mezo.techcore.cron.daily-summary-job.enabled=true"
})
class AtlasMemoryScenarioEvalIT extends AbstractIntegrationTest {

    static final String SWITCH_SET = "all-off";

    /** The baseline row this context's run is held to; a subclass with other switches names its own (Atlas 1.2+). */
    protected String switchSet() {
        return SWITCH_SET;
    }

    /** A row whose switch must not move any number names the row it has to EQUAL (the baseline check alone is a
     *  ratchet: it only refuses a worse value). Null: no such claim. */
    protected String mustEqualRow() {
        return null;
    }

    protected AtlasMemoryProperties expectedSwitches() {
        return new AtlasMemoryProperties(false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, 0.88, 0.93, 0.80, 0.65, false, AtlasMemoryProperties.UserModelBudget.DEFAULTS, AtlasMemoryProperties.SynthesisBudget.DEFAULTS,
                AtlasMemoryProperties.HistoryBudget.DEFAULTS, AtlasMemoryProperties.ContextLimits.DEFAULTS);
    }
    static final ZoneId ZONE = ZoneId.of("Europe/Budapest");

    @Autowired private ChatService chat;
    @Autowired private ChatForgetService forget;
    @Autowired private FactCandidateService candidates;
    @Autowired private KnowledgeFactService facts;
    @Autowired private MemoryContextService memory;
    @Autowired private PersonalRecordService records;
    @Autowired private ConversationContextTools conversationTools;
    @Autowired private CompanionToolRegistry tools;
    @Autowired private DatabasePopulator users;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private io.mrkuhne.mezo.feature.companion.service.ForgetService forgetService;
    @Autowired @Qualifier("applicationTaskExecutor") private ThreadPoolTaskExecutor executor;
    @Autowired private io.mrkuhne.mezo.feature.companion.usermodel.service.UserModelService userModel;
    @Autowired private AtlasScriptBook llm;
    @Autowired private AtlasFixedClock clock;
    @Autowired private AtlasMemoryProperties switches;
    @Autowired private io.mrkuhne.mezo.feature.companion.service.DailySummaryJob nightly;
    @Autowired private io.mrkuhne.mezo.feature.companion.service.merge.FactMergeService factMerge;
    @Autowired private io.mrkuhne.mezo.feature.companion.tools.FactHistoryTools historyTools;

    @Test
    void testSuite_shouldRunEveryScenarioAndHoldTheBaseline() {
        assertThat(switches).isEqualTo(expectedSwitches());
        String switchSet = switchSet();
        List<AtlasScenario> scenarios = AtlasScenarioLoader.loadAll();
        AtlasScenarioLoader.validate(scenarios);
        AtlasScenarioRunner runner = new AtlasScenarioRunner(new AtlasScenarioRunner.Deps(chat, forget, candidates,
                facts, memory, records, conversationTools, tools, users, conversations, jdbc, executor, llm, clock, ZONE, forgetService, userModel, historyTools))
                // Atlas 3.2: a scenario night = the nightly job for the days up to yesterday, then the fact merge
                .night((user, today) -> {
                    nightly.runFor(user, today.minusDays(1));
                    factMerge.runFor(user);
                });

        List<ProbeObservation> observations = new ArrayList<>();
        scenarios.forEach(s -> observations.addAll(runner.run(s)));
        AtlasReport report = AtlasEvalMetrics.compute(scenarios, observations);

        Map<String, Long> counts = new LinkedHashMap<>();
        counts.put("scenarios", (long) scenarios.size());
        counts.put("probes", (long) observations.size());
        AtlasScenarioLoader.scenarioCountsByLang(scenarios).forEach((k, v) -> counts.put("lang:" + k, v));
        AtlasScenarioLoader.probeCountsByFamily(scenarios).forEach((k, v) -> counts.put("family:" + k, v));
        // Atlas 2.2: the relation call's cost — at most one per extracted turn (Kész, ha… 2.2)
        counts.put("relationCalls", (long) llm.relationCalls());
        counts.put("relationCallsMaxPerTurn", (long) llm.maxRelationCallsPerTurn());
        // Atlas 4.4: how much graph the suite holds at all — a graph on/off comparison says nothing without links
        counts.put("graphNodes", jdbc.queryForObject("select count(*) from knowledge_node", Long.class));
        counts.put("graphEdges", jdbc.queryForObject("select count(*) from knowledge_edge", Long.class));
        // Atlas 5.2b: every scenario writes its memories through the real pipeline, so the legacy table's row count
        // says which write path ran: rows with two stores, none at all with single-store
        long legacyRows = jdbc.queryForObject("select count(*) from memory_embedding", Long.class);
        counts.put("legacyRows", legacyRows);
        assertThat(legacyRows == 0).as("memory_embedding rows written by the suite: " + legacyRows)
                .isEqualTo(switches.singleStore());
        AtlasBaseline.write(report, switchSet, counts, Path.of("target", "atlas-eval", switchSet));
        AtlasBaseline.writeObservations(observations, Path.of("target", "atlas-eval", switchSet));

        Map<String, Double> committed = AtlasBaseline.load().getOrDefault(switchSet, Map.of());
        assertThat(committed).as("baseline.json row " + switchSet).isNotEmpty();
        assertThat(AtlasBaseline.regressions(report, committed)).as("Atlas ratchet vs baseline.json").isEmpty();
        assertThat(llm.maxRelationCallsPerTurn()).as("relation calls per turn").isLessThanOrEqualTo(1);
        if (mustEqualRow() != null) {
            assertThat(AtlasBaseline.directional(report)).as("row " + switchSet + " equals row " + mustEqualRow())
                    .isEqualTo(AtlasBaseline.load().get(mustEqualRow()));
        }
    }

    @TestConfiguration
    static class Configuration {
        @Bean AtlasScriptBook atlasScriptBook() {
            return new AtlasScriptBook();
        }

        @Bean @Primary AtlasScriptedLlm atlasScriptedLlm(AtlasScriptBook book) {
            return new AtlasScriptedLlm(book);
        }

        /** Atlas 1.3: paraphrase groups embed close together (the relearn guard is measurable without a provider). */
        @Bean @Primary EmbeddingPort atlasParaphraseEmbedding(AtlasScriptBook book, FakeEmbeddingAdapter fake) {
            return new AtlasParaphraseEmbedding(book, fake);
        }

        @Bean @Primary AtlasFixedClock atlasFixedClock() {
            return new AtlasFixedClock(ZONE);
        }
    }
}
