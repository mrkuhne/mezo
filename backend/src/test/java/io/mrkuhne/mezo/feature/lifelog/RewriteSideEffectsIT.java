package io.mrkuhne.mezo.feature.lifelog;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.service.DayReviewService;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.port.FactsChangedEvent;
import io.mrkuhne.mezo.feature.lifelog.port.RewritableText;
import io.mrkuhne.mezo.feature.lifelog.service.FreshnessGate;
import io.mrkuhne.mezo.feature.proactive.service.MemoirGenerator;
import io.mrkuhne.mezo.feature.proactive.service.WeeklyReviewGenerator;
import io.mrkuhne.mezo.feature.proactive.service.WeeklySuggestionGenerator;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.RecordingCompanionLlm;
import io.mrkuhne.mezo.support.populator.DailySummaryPopulator;
import io.mrkuhne.mezo.support.populator.IntentionPopulator;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import jakarta.persistence.EntityManager;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.EnumMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import java.util.UUID;
import java.util.function.Consumer;
import java.util.stream.Collectors;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DynamicTest;
import org.junit.jupiter.api.TestFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

/**
 * What writing a text again touches: the text, nothing else (mezo-r36n9.585, spec §5.5). The whole database is compared
 * before and after, so a notification, a learned fact, a lesson or a second memory can not slip in with a new feature.
 */
@Transactional
@ActiveProfiles("companion-fake")
@Import({FactSamples.class, RecordingCompanionLlm.class})
class RewriteSideEffectsIT extends AbstractIntegrationTest {

    /** The trace of the call itself. */
    private static final Set<String> TRACE = Set.of("ai_output_state", "llm_log_history", "llm_log_payload",
        "memory_retrieval_run", "memory_retrieval_hit");

    /**
     * @param table   where the text is kept
     * @param period  what its row starts with
     * @param lastDay the day he logs something on afterwards
     * @param write   the feature's own first writing
     * @param late    what he writes later; it makes the fake model answer with {@code again}
     */
    private record Scenario(String table, LocalDate period, LocalDate lastDay, Consumer<UUID> write, String late,
                            String again) {}

    @Autowired private List<RewritableText> texts;
    @Autowired private FreshnessGate gate;
    @Autowired private FactSamples samples;
    @Autowired private JournalPopulator journal;
    @Autowired private DailySummaryPopulator summaries;
    @Autowired private RecordingCompanionLlm recorder;
    @Autowired private EntityManager em;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private MemoirGenerator memoirs;
    @Autowired private WeeklyReviewGenerator reviews;
    @Autowired private WeeklySuggestionGenerator suggestions;
    @Autowired private DayReviewService days;
    @Autowired private IntentionPopulator intentions;

    private final LocalDate yesterday = LocalDate.now(FactSamples.ZONE).minusDays(1);
    private final LocalDate monday = LocalDate.now(FactSamples.ZONE)
        .with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY)).minusWeeks(1);
    private final Map<AiFeature, Scenario> scenarios = new EnumMap<>(AiFeature.class);

    @BeforeEach
    void scenarios() {
        scenarios.put(AiFeature.MEMOIR, new Scenario("memoir", monday, monday.plusDays(6),
            o -> memoirs.generate(o, monday), "[fake-memoir:{\"title\":\"Séta\",\"body\":\"Az esti séta.\"}]",
            "Az esti séta."));
        scenarios.put(AiFeature.WEEKLY_REVIEW, new Scenario("weekly_review", monday, monday.plusDays(6),
            o -> reviews.generate(o, monday), "[fake-review:{\"summary\":\"Az esti séta.\",\"candidateFacts\":"
                + "[{\"text\":\"Séta után jól alszol.\",\"category\":\"life\"}]}]", "Az esti séta."));
        scenarios.put(AiFeature.WEEKLY_SUGGESTION, new Scenario("weekly_suggestion", monday.plusDays(7),
            monday.plusDays(6), o -> suggestions.generate(o, monday.plusDays(7)), "[fake-weekly:Sétálj este.]",
            "Sétálj este."));
        scenarios.put(AiFeature.DAY_REVIEW, new Scenario("day_review", yesterday, yesterday, o -> {
            Map<FactType, Consumer<UUID>> logs = samples.facts(yesterday);
            List.of(FactType.MEAL, FactType.SLEEP, FactType.CHECK_IN).forEach(type -> logs.get(type).accept(o));
            intentions.focus(o, yesterday, "[fake-day-review:{\"narrative\":[\"Nyugodt nap.\"]}]"); // told after the journal
            days.assemble(o, yesterday);
        }, "[fake-day-review:{\"narrative\":[\"Az esti séta.\"]}]", "Az esti séta."));
    }

    @TestFactory
    List<DynamicTest> rewriteTouchesTheTextOnly() {
        return scenarios.entrySet().stream().map(s -> DynamicTest.dynamicTest(s.getKey().name(), () -> {
            Scenario text = s.getValue();
            UUID owner = samples.owner();
            samples.facts(monday.plusDays(1)).get(FactType.MEAL).accept(owner);
            summaries.summary(owner, monday.plusDays(1), "Kedden csirke volt ebédre.");
            text.write().accept(owner);
            Map<String, Object> first = row(text, owner);

            journal.createEntry(owner, text.lastDay(), text.late(), "quickinput");
            gate.onFactsChanged(new FactsChangedEvent(owner,
                Set.of(FactsChangedEvent.Change.of(FactType.JOURNAL, text.lastDay(), text.lastDay()))));
            jdbc.update("update ai_output_state set changed_at = now() - interval '11 minutes' where changed_at is not null");
            Map<String, String> before = tables();
            recorder.forget();

            gate.rewriteDue();

            assertThat(recorder.calls()).as("one call").singleElement()
                .satisfies(call -> assertThat(call.label().feature()).isEqualTo(s.getKey().feature()));
            Map<String, Object> second = row(text, owner);
            assertThat(second.get("id")).as("the same row, so his rating stays with it").isEqualTo(first.get("id"));
            assertThat((String) second.get("content")).contains(text.again());
            assertThat((String) first.get("content")).doesNotContain(text.again());
            assertThat(changed(before, tables())).containsExactly(text.table());
        })).toList();
    }

    @TestFactory
    List<DynamicTest> everyTextThatIsWrittenAgainIsCheckedHere() {
        return texts.stream().map(text -> DynamicTest.dynamicTest(text.feature().name(),
            () -> assertThat(scenarios).containsKey(text.feature()))).toList();
    }

    private Map<String, Object> row(Scenario text, UUID owner) {
        em.flush();
        return jdbc.queryForMap("select t.id, t::text as content from " + text.table()
            + " t where t.created_by = ? and t.is_deleted = false", owner);
    }

    private static Set<String> changed(Map<String, String> before, Map<String, String> after) {
        return after.keySet().stream().filter(table -> !TRACE.contains(table))
            .filter(table -> !after.get(table).equals(before.get(table))).collect(Collectors.toSet());
    }

    /** Every table with the count and the signature of its rows. */
    private Map<String, String> tables() {
        em.flush();
        String all = jdbc.queryForList("select table_name from information_schema.tables"
                + " where table_schema = current_schema() and table_type = 'BASE TABLE'", String.class).stream()
            .map(table -> "select '" + table + "' as name, count(*) || ' ' || coalesce(md5(string_agg(t::text, ''"
                + " order by t::text)), '') as rows from \"" + table + "\" t").collect(Collectors.joining(" union all "));
        Map<String, String> tables = new TreeMap<>();
        jdbc.query(all, row -> {
            tables.put(row.getString("name"), row.getString("rows"));
        });
        return tables;
    }
}
