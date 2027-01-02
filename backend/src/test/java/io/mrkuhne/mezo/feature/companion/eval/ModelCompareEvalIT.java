package io.mrkuhne.mezo.feature.companion.eval;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.api.dto.MealAiDraftItem;
import io.mrkuhne.mezo.api.dto.MealAiDraftResponse;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.character.repository.CharacterObservationRepository;
import io.mrkuhne.mezo.feature.character.service.CharacterObservationService;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.graph.repository.GraphNodeRepository;
import io.mrkuhne.mezo.feature.companion.profile.service.ProfileAssembler;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.companion.service.HypothesisPipelineService;
import io.mrkuhne.mezo.feature.companion.service.merge.FactMergeJudge;
import io.mrkuhne.mezo.feature.meal.service.MealAiDraftService;
import io.mrkuhne.mezo.feature.proactive.entity.MemoirEntity;
import io.mrkuhne.mezo.feature.proactive.entity.WeeklyReviewEntity;
import io.mrkuhne.mezo.feature.proactive.service.FeedGenerationService;
import io.mrkuhne.mezo.feature.proactive.service.GeneratedFeedMessage;
import io.mrkuhne.mezo.feature.proactive.service.MemoirGenerator;
import io.mrkuhne.mezo.feature.proactive.service.WeeklyReviewGenerator;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.CompanionMessagePopulator;
import io.mrkuhne.mezo.support.populator.GoalPopulator;
import io.mrkuhne.mezo.support.populator.SleepGoalPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.support.populator.WaterLogPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.nio.file.Path;
import java.time.DayOfWeek;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeSet;
import java.util.UUID;
import java.util.concurrent.TimeUnit;
import java.util.function.Supplier;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Assumptions;
import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.context.annotation.Import;
import org.springframework.data.domain.PageRequest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.concurrent.ThreadPoolTaskExecutor;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import tools.jackson.databind.ObjectMapper;

/**
 * Per-feature model comparison (mezo-r36n9.466): runs nine of Boop's AI features on four INVENTED personas against ONE
 * model arm per JVM and writes one JSON line per item to {@code target/eval/model-compare/<arm>/<feature>.jsonl}
 * (the tenth feature, simple chat requests with action cards, is {@link ChatActionEvalIT}). Cost is read back from
 * {@code llm_log_history}; the judge and report scripts under {@code scripts/eval} take it from there.
 *
 * <p>Opt-in: {@code ./mvnw test -Dtest=ModelCompareEvalIT -Dmezo.excludedTestGroups=
 * -Dmezo.test.use-testcontainers=true -Dmezo.eval.arm=L6 [-Dmezo.eval.features=chat_deep,meal_draft]
 * [-Dmezo.eval.limit=1] [-Dmezo.eval.budget-usd=5]}. Never in CI; never touches production data.
 *
 * <p>An error is recorded in the item (it scores 0 later), never thrown, and never dropped. The one thing that DOES
 * fail the run: a successful call whose log row has no cost, i.e. a served model id without a pricing row.
 */
@Tag("eval")
@EnabledIfSystemProperty(named = "mezo.eval.arm", matches = ".+")
@ExtendWith(EvalApiKeyCondition.class)
@Import(ModelComparePersonas.class)
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true", "mezo.feature.proactive.enabled=true",
    "mezo.feature.contextual-feed.enabled=true", "mezo.feature.character.enabled=true",
    "mezo.feature.knowledge-graph.enabled=true", "mezo.feature.meal-ai-log.enabled=true",
    "mezo.companion.conversation.enabled=true", "mezo.companion.actions.enabled=true",
    // the chat's own after-the-answer work (fact extraction, turn embedding) is not what is compared, and its late
    // calls would land in the NEXT item's cost window
    "mezo.companion.extraction.enabled=false", "mezo.companion.embedding.embed-chat-turns=false"})
@Timeout(value = 150, unit = TimeUnit.MINUTES)
class ModelCompareEvalIT extends AbstractIntegrationTest {

    private static final EvalArm ARM = EvalArm.fromSystemProperties();

    @DynamicPropertySource
    static void arm(DynamicPropertyRegistry registry) {
        ARM.register(registry);
    }

    /** What one call produced; {@code error} non-null = unusable (kept, scores 0). */
    private record Out(String output, Map<String, Object> check, String error, List<ModelCompareItem.Lookup> lookups) {
        static Out ok(String output, Map<String, Object> check) {
            return new Out(output, check, null, null);
        }

        static Out failed(String error) {
            return new Out(null, Map.of(), error, null);
        }
    }

    private record FeedCase(String id, String kind, String date, String context, String prior, List<String> weights,
                            String expectation) { }

    @Autowired private ObjectMapper json;
    @Autowired private JdbcTemplate jdbc;
    @Autowired @Qualifier("llmLogExecutor") private ThreadPoolTaskExecutor llmLogExecutor;
    @Autowired(required = false) private ThreadPoolTaskExecutor applicationTaskExecutor;
    @Autowired private ModelComparePersonas personas;
    @Autowired private UserPopulator users;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private CompanionMessagePopulator messages;
    @Autowired private WeightLogPopulator weights;
    @Autowired private CheckInPopulator checkins;
    @Autowired private GoalPopulator goals;
    @Autowired private SleepLogPopulator sleeps;
    @Autowired private SleepGoalPopulator sleepGoals;
    @Autowired private TrainPopulator training;
    @Autowired private WaterLogPopulator water;
    @Autowired private ChatService chat;
    @Autowired private io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository chatMessages;
    @Autowired private io.mrkuhne.mezo.feature.companion.service.ContextSnapshotAssembler snapshot;
    @Autowired private FeedGenerationService feed;
    @Autowired private WeeklyReviewGenerator weeklyReview;
    @Autowired private MemoirGenerator memoir;
    @Autowired private CharacterObservationService character;
    @Autowired private CharacterObservationRepository observations;
    @Autowired private FactMergeJudge factMerge;
    @Autowired private ProfileAssembler profile;
    @Autowired private GraphNodeRepository graphNodes;
    @Autowired private HypothesisPipelineService hypotheses;
    @Autowired private MealAiDraftService mealDraft;
    @Autowired private io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator facts;

    private final LocalDate today = LocalDate.now(ModelComparePersonas.BUDAPEST);
    private final Map<String, UUID> personaUsers = new HashMap<>();
    private final Set<String> unpriced = new TreeSet<>();
    private ModelCompareMeter meter;
    private Path dir;
    private int written;

    // ---------------------------------------------------------------- smoke

    @Test
    void testSeed_shouldGiveEveryPersonaAFullFourWeeks() {
        for (var p : ModelComparePersonas.original()) {
            UUID user = personaUser(p.id());
            assertThat(count("sleep_log", user)).as(p.id() + " sleep").isEqualTo(ModelComparePersonas.DAYS);
            assertThat(count("weight_log", user)).as(p.id() + " weight").isPositive();
            assertThat(count("check_in", user)).as(p.id() + " check-ins").isPositive();
            assertThat(count("water_log", user)).as(p.id() + " water").isEqualTo(ModelComparePersonas.DAYS);
            assertThat(count("meal", user)).as(p.id() + " meals").isEqualTo(p.meals().size());
            assertThat(count("workout_session", user) + count("sport_session", user)).as(p.id() + " workouts")
                .isPositive();
            assertThat(count("daily_summary", user)).as(p.id() + " summaries").isEqualTo(ModelComparePersonas.DAYS);
            assertThat(count("knowledge_fact", user)).as(p.id() + " facts").isEqualTo(p.facts().size());
        }
    }

    // ---------------------------------------------------------------- features

    @Test
    void testChatDeep_shouldAnswerDataQuestionsInTheProductionMode() {
        begin("chat_deep");
        int repeats = Math.max(1, Integer.getInteger("mezo.eval.repeats", 1));
        for (var q : ModelComparePersonas.deepQuestions()) {
            for (int repeat = 1; repeat <= repeats; repeat++) {
                if (!next()) {
                    end("chat_deep");
                    return;
                }
                UUID user = personaUser(q.personaId());
                String itemId = repeats == 1 ? q.id() : q.id() + "-r" + repeat;
                measure("chat_deep", itemId, q.personaId(), q.text(), user, () -> {
                    UUID conversation = conversations.conversation(user).getId();
                    // mode left unset: the classifier and the adaptive path decide, exactly like the phone's turn
                    MessageResponse answer = chat.sendMessage(user, conversation,
                        SendMessageRequest.builder().content(q.text()).build());
                    List<String> hits = q.mustMention().stream().filter(m -> mentions(answer.getContent(), m)).toList();
                    Map<String, Object> check = new LinkedHashMap<>();
                    check.put("mustMention", q.mustMention());
                    check.put("hits", hits.size());
                    check.put("total", q.mustMention().size());
                    check.put("mode", answer.getMode() == null ? null : answer.getMode().getValue());
                    check.put("smartModel", answer.getSmartModel());
                    check.put("degraded", answer.getDegraded());
                    return answer.getContent() == null || answer.getContent().isBlank() ? Out.failed("empty_answer")
                        : new Out(answer.getContent(), check, null, ModelCompareItem.lookupsOf(chatMessages.findById(answer.getId()).orElseThrow()));
                });
            }
        }
        end("chat_deep");
    }

    @Test
    void testProactiveFeed_shouldWriteTheDailyMessage() throws Exception {
        begin("proactive_feed");
        var cases = List.of(json.readValue(getClass().getResourceAsStream("/eval/contextual-feed/cases.json"),
            FeedCase[].class));
        for (var c : cases) {
            if (!next()) {
                break;
            }
            UUID user = users.createUser("model-compare-feed-" + c.id() + "@test.local").getId();
            seedFeedCase(user, c);
            measure("proactive_feed", c.id(), null, "kind=" + c.kind() + "; " + c.context(), user, () -> {
                GeneratedFeedMessage result = feed.generate(user, today, c.kind(), c.context());
                if (result == null) {
                    return Out.failed("unusable_response");
                }
                String text = result.eyebrow() + "\n" + String.join("\n", result.body());
                return Out.ok(text, Map.of("kind", c.kind(), "expectation", c.expectation(),
                    "prior", c.prior(), "degraded", String.valueOf(result.trace().degradedReason())));
            });
        }
        end("proactive_feed");
    }

    @Test
    void testProactiveWeeklyReview_shouldReviewTheLastFullWeek() {
        begin("proactive_weekly_review");
        LocalDate weekStart = lastFullWeekMonday();
        for (var p : ModelComparePersonas.original()) {
            if (!next()) {
                break;
            }
            UUID user = personaUser(p.id());
            measure("proactive_weekly_review", p.id(), p.id(), "week " + weekStart, user, () -> {
                WeeklyReviewEntity review = weeklyReview.generate(user, weekStart);
                if (review == null) {
                    return Out.failed("no_review_row");
                }
                return Out.ok("Összegzés: " + review.getSummary() + "\nJól ment: " + review.getWentWell()
                    + "\nFigyelj rá: " + review.getWatchOut() + "\nNapi jegyzetek: " + toJson(review.getDayNotes()),
                    Map.of("weekStart", weekStart.toString()));
            });
        }
        end("proactive_weekly_review");
    }

    @Test
    void testProactiveMemoir_shouldWriteTheWeekAsAStory() {
        begin("proactive_memoir");
        LocalDate weekStart = lastFullWeekMonday();
        for (var p : ModelComparePersonas.original()) {
            if (!next()) {
                break;
            }
            UUID user = personaUser(p.id());
            measure("proactive_memoir", p.id(), p.id(), "week " + weekStart, user, () -> {
                MemoirEntity m = memoir.generate(user, weekStart);
                return m == null ? Out.failed("no_memoir_row")
                    : Out.ok(m.getTitle() + "\n\n" + m.getBody(), Map.of("weekStart", weekStart.toString()));
            });
        }
        end("proactive_memoir");
    }

    @Test
    void testCharacter_shouldObserveYesterday() {
        begin("character");
        LocalDate day = today.minusDays(1);
        for (var p : ModelComparePersonas.original()) {
            if (!next()) {
                break;
            }
            UUID user = personaUser(p.id());
            measure("character", p.id(), p.id(), "day " + day, user, () -> {
                int n = character.generateForDay(user, day);
                var rows = observations.findByCreatedByOrderByDayDescCreatedAtDesc(user, PageRequest.of(0, 10));
                if (n == 0 || rows.isEmpty()) {
                    // no detector signal or an unusable answer: kept as an error so it is never read as "cheap"
                    return Out.failed("no_observation_written");
                }
                String text = rows.stream().map(r -> "[" + r.getExpertKey() + ", súly " + r.getSalience() + "] "
                    + r.getText()).collect(Collectors.joining("\n"));
                return Out.ok(text, Map.of("written", n, "day", day.toString()));
            });
        }
        end("character");
    }

    @Test
    void testCompanionFactMerge_shouldMergeOnlyTheSameMeaning() {
        begin("companion_fact_merge");
        UUID user = users.createUser("model-compare-merge@test.local").getId();
        for (var pair : ModelComparePersonas.factPairs()) {
            if (!next()) {
                break;
            }
            KnowledgeFactEntity a = facts.fact(user, pair.a(), pair.category(), 1);
            KnowledgeFactEntity b = facts.fact(user, pair.b(), pair.category(), 1);
            measure("companion_fact_merge", pair.id(), null, pair.a() + " || " + pair.b(), user, () -> {
                var groups = factMerge.judge(user, List.of(a, b));
                boolean merged = groups.stream().anyMatch(g -> g.members() != null
                    && g.members().containsAll(List.of(1, 2)));
                Map<String, Object> check = new LinkedHashMap<>();
                check.put("expected", pair.merge());
                check.put("merged", merged);
                check.put("match", merged == pair.merge());
                return Out.ok(toJson(groups), check);
            });
        }
        end("companion_fact_merge");
    }

    @Test
    void testCompanionProfile_shouldDescribeHowToTalkToThePerson() {
        begin("companion_profile");
        LocalDate quarter = today.withMonth(((today.getMonthValue() - 1) / 3) * 3 + 1).withDayOfMonth(1);
        for (var p : ModelComparePersonas.original()) {
            if (!next()) {
                break;
            }
            UUID user = personaUser(p.id());
            measure("companion_profile", p.id(), p.id(), "quarter " + quarter, user, () -> {
                var node = profile.rebuild(user, quarter);
                if (node.isEmpty()) {
                    return Out.failed("no_profile_node");
                }
                var text = graphNodes.findByIdAndCreatedByAndDeletedFalse(node.get(), user)
                    .map(n -> n.getSummary()).orElse(null);
                return text == null || text.isBlank() ? Out.failed("empty_profile")
                    : Out.ok(text, Map.of("quarter", quarter.toString()));
            });
        }
        end("companion_profile");
    }

    @Test
    void testCompanionHypothesis_shouldProposeAndSkepticallyVetCandidates() {
        begin("companion_hypothesis");
        for (var p : ModelComparePersonas.original()) {
            if (!next()) {
                break;
            }
            UUID user = personaUser(p.id());
            measure("companion_hypothesis", p.id(), p.id(), "preview, max 3 candidates", user, () -> {
                var candidates = hypotheses.preview(user, "", 3);
                List<Map<String, Object>> shown = new ArrayList<>();
                for (var c : candidates) {
                    Map<String, Object> row = new LinkedHashMap<>();
                    var h = c.hypothesis();
                    row.put("title", h.title());
                    row.put("mechanism", h.mechanism());
                    row.put("category", h.category());
                    row.put("observation", h.observation());
                    row.put("question", h.question());
                    row.put("evidenceRefs", h.evidenceRefs());
                    row.put("skeptic", c.critique());
                    row.put("score", c.score());
                    shown.add(row);
                }
                // an empty list is a legitimate answer (nothing survived the skeptic): kept, flagged in the check
                return Out.ok(toJson(shown), Map.of("candidates", candidates.size()));
            });
        }
        end("companion_hypothesis");
    }

    @Test
    void testMealDraft_shouldEstimateMacrosFromText() {
        begin("meal_draft");
        UUID user = users.createUser("model-compare-meals@test.local").getId();
        for (var meal : ModelComparePersonas.mealCases()) {
            if (!next()) {
                break;
            }
            measure("meal_draft", meal.id(), null, meal.text(), user, () -> {
                MealAiDraftResponse draft = mealDraft.preview(user, meal.text());
                if (draft.getItems() == null || draft.getItems().isEmpty()) {
                    return Out.failed("no_items");
                }
                double[] total = new double[4];
                List<Map<String, Object>> shown = new ArrayList<>();
                for (MealAiDraftItem item : draft.getItems()) {
                    double factor = item.getPer() == null || item.getPer().signum() == 0 ? 1
                        : item.getAmount().divide(item.getPer(), 6, RoundingMode.HALF_UP).doubleValue();
                    total[0] += factor * dbl(item.getKcal());
                    total[1] += factor * dbl(item.getProteinG());
                    total[2] += factor * dbl(item.getCarbsG());
                    total[3] += factor * dbl(item.getFatG());
                    Map<String, Object> row = new LinkedHashMap<>();
                    row.put("name", item.getName());
                    row.put("amount", item.getAmount());
                    row.put("unit", item.getUnit());
                    row.put("kcal", item.getKcal());
                    row.put("source", item.getSource());
                    shown.add(row);
                }
                Map<String, Object> check = new LinkedHashMap<>();
                check.put("reference", Map.of("kcal", meal.kcal(), "proteinG", meal.proteinG(),
                    "carbsG", meal.carbsG(), "fatG", meal.fatG()));
                check.put("got", Map.of("kcal", round1(total[0]), "proteinG", round1(total[1]),
                    "carbsG", round1(total[2]), "fatG", round1(total[3])));
                check.put("errPct", Map.of("kcal", errPct(total[0], meal.kcal()),
                    "proteinG", errPct(total[1], meal.proteinG()), "carbsG", errPct(total[2], meal.carbsG()),
                    "fatG", errPct(total[3], meal.fatG())));
                return Out.ok(toJson(shown), check);
            });
        }
        end("meal_draft");
    }

    // ---------------------------------------------------------------- harness

    /** Gate (arm coverage, feature filter), fresh output file, fresh counters. */
    private void begin(String feature) {
        Assumptions.assumeTrue(ARM.covers(feature), "arm " + ARM.id() + " does not cover " + feature);
        String filter = System.getProperty("mezo.eval.features", "");
        Assumptions.assumeTrue(filter.isBlank() || Arrays.asList(filter.split(",")).contains(feature),
            feature + " not selected by -Dmezo.eval.features");
        dir = ModelCompareItem.dir(ARM.id());
        ModelCompareItem.truncate(dir, feature);
        meter = new ModelCompareMeter(jdbc, llmLogExecutor, applicationTaskExecutor);
        unpriced.clear();
        written = 0;
    }

    private boolean next() {
        return written < ModelCompareMeter.limit() && !ModelCompareMeter.overBudget();
    }

    /** Review focus 2: a successful call without a cost means a served model id nobody priced. */
    private void end(String feature) {
        assertThat(written).as(feature + " wrote at least one item").isPositive();
        assertThat(unpriced).as("served model ids with a successful call but no cost in llm_log (pricing row missing)")
            .isEmpty();
    }

    private void measure(String feature, String itemId, String personaId, String input, UUID user,
                         Supplier<Out> call) {
        Instant start = Instant.now();
        long t0 = System.nanoTime();
        Out out;
        try {
            out = LlmActorContext.runAsCaptured(user, call);
        } catch (RuntimeException e) {
            out = Out.failed(e.getClass().getSimpleName() + ": " + e.getMessage());
        }
        long latencyMs = (System.nanoTime() - t0) / 1_000_000;
        if ("chat_deep".equals(feature)) {
            settle(6_000); // the turn's own follow-up calls (title, suggestions ...) land seconds after the answer
        }
        var usage = meter.await(user, start, Duration.ofSeconds(out.error() == null ? 10 : 3));
        unpriced.addAll(usage.unpricedModels());
        ModelCompareMeter.spend(usage.costUsd());
        Map<String, Object> check = new LinkedHashMap<>(out.check());
        check.put("servedModels", usage.servedModels());
        if ("chat_deep".equals(feature)) {
            // where the money goes: one row per model call of the turn (mezo-r36n9.503)
            check.put("rounds", jdbc.queryForList("""
                select feature, operation, served_model, prompt_tokens, cached_tokens, cache_write_tokens,
                       candidates_tokens, thoughts_tokens, latency_ms, cost_usd
                from llm_log_history
                where created_by = ? and created_at >= ? and call_kind not like 'EMBED%'
                order by created_at
                """, user, java.sql.Timestamp.from(start)));
        }
        if (out.error() != null) {
            List<Map<String, Object>> failedRounds = jdbc.queryForList("""
                select finish_reason, candidates_tokens, response_text
                from llm_log_history
                where created_by = ? and created_at >= ? and call_kind not like 'EMBED%'
                order by created_at desc limit 1
                """, user, java.sql.Timestamp.from(start));
            if (!failedRounds.isEmpty()) {
                Map<String, Object> last = new LinkedHashMap<>(failedRounds.getFirst());
                Object response = last.get("response_text");
                if (response instanceof String text && text.length() > 600) {
                    last.put("response_text", text.substring(0, 600));
                }
                check.put("lastRound", last);
            }
        }
        new ModelCompareItem(ARM.id(), ARM.model(), feature, itemId, personaId, input, out.output(), out.error(),
            latencyMs, usage.costUsd(), usage.calls(), usage.cachedTokens(), check,
            "chat_deep".equals(feature) ? null : usage.modelInput(),
            "chat_deep".equals(feature) ? snapshot.render(AiFeature.CHAT, user, today, OpenAreas.ALL) : null, out.lookups()).appendTo(dir, feature);
        written++;
    }

    private static void settle(long millis) {
        try {
            Thread.sleep(millis);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        }
    }

    private UUID personaUser(String personaId) {
        return personaUsers.computeIfAbsent(personaId, id -> personas.seed(id, today));
    }

    private LocalDate lastFullWeekMonday() {
        return today.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY)).minusWeeks(1);
    }

    private long count(String table, UUID owner) {
        return jdbc.queryForObject("select count(*) from " + table + " where created_by = ?", Long.class, owner);
    }

    private String toJson(Object value) {
        return json.writeValueAsString(value);
    }

    /** A mustMention spec is alternatives joined by "|"; one hit is enough. Case and non-breaking spaces ignored. */
    static boolean mentions(String answer, String spec) {
        if (answer == null) {
            return false;
        }
        String text = normalise(answer);
        return Arrays.stream(spec.split("\\|")).anyMatch(alt -> text.contains(normalise(alt)));
    }

    private static String normalise(String s) {
        return s.toLowerCase(java.util.Locale.ROOT).replace(' ', ' ').replace(' ', ' ');
    }

    private static double dbl(BigDecimal v) {
        return v == null ? 0 : v.doubleValue();
    }

    private static double round1(double v) {
        return Math.round(v * 10) / 10.0;
    }

    private static double errPct(double got, double reference) {
        return reference == 0 ? 0 : round1(Math.abs(got - reference) / reference * 100);
    }

    /** The old contextual-feed IT's synthetic seeding, anchored to today instead of a fixed date. */
    private void seedFeedCase(UUID user, FeedCase c) {
        LocalDate date = today;
        if (!c.prior().isBlank()) {
            messages.createMessage(user, date.minusDays(1), c.kind(), "Tegnap", List.of(c.prior()),
                date.minusDays(1).atStartOfDay(ModelComparePersonas.BUDAPEST).toInstant());
        }
        if (c.id().equals("rising-weight")) {
            weights.createWeightLog(user, date.minusDays(60), new BigDecimal("95.0"));
            weights.createWeightLog(user, date.minusDays(30), new BigDecimal("88.0"));
        }
        for (int i = 0; i < c.weights().size(); i++) {
            weights.createWeightLog(user, date.minusDays(c.weights().size() - i - 1), new BigDecimal(c.weights().get(i)));
        }
        checkins.createCheckIn(user, date, "06:30", 4, 2, c.context());
        if (c.id().equals("goal-switch")) {
            goals.createGoal(user, "active");
        }
        if (c.kind().equals("sleep")) {
            sleeps.createSleepLog(user, date.minusDays(2), new BigDecimal("5.8"), 5);
            sleeps.createSleepLog(user, date.minusDays(1), new BigDecimal("5.5"), 5);
            sleeps.createSleepLog(user, date, new BigDecimal("5.4"), 4);
        }
        if (c.kind().equals("hydration")) {
            sleepGoals.goal(user);
            training.createGymSlot(user, date.getDayOfWeek().getValue() - 1, "18:00");
            water.createWaterLog(user, date, 400);
        }
    }
}
