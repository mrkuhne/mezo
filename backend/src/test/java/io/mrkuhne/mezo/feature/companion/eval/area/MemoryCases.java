package io.mrkuhne.mezo.feature.companion.eval.area;

import io.mrkuhne.mezo.api.dto.KnowledgePortraitResponse;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.entity.DailySummaryEntity;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.PeriodSummaryEntity;
import io.mrkuhne.mezo.feature.companion.eval.AreaCases;
import io.mrkuhne.mezo.feature.companion.eval.EvalCase;
import io.mrkuhne.mezo.feature.companion.eval.ModelComparePersonas;
import io.mrkuhne.mezo.feature.companion.memory.service.LlmMemoryQueryRewriter;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.service.DailySummaryService;
import io.mrkuhne.mezo.feature.companion.service.FactRelationJudge;
import io.mrkuhne.mezo.feature.companion.service.MemoryLabeller;
import io.mrkuhne.mezo.feature.companion.service.PeriodSummaryService;
import io.mrkuhne.mezo.feature.companion.service.merge.FactMergeJudge;
import io.mrkuhne.mezo.feature.companion.service.portrait.KnowledgePortraitService;
import io.mrkuhne.mezo.feature.people.repository.MentionRepository;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.DailySummaryPopulator;
import io.mrkuhne.mezo.support.populator.IntentionPopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import io.mrkuhne.mezo.support.populator.MentionPopulator;
import io.mrkuhne.mezo.support.populator.PeriodSummaryPopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.jdbc.core.JdbcTemplate;
import tools.jackson.databind.JsonNode;

/**
 * The memory area of the full measurement (mezo-r36n9.534): the day, week and month summaries, the portrait of the
 * known facts, the merge and relation judges, the sensitivity labeller and the recall query rewrite. None of them is a
 * step of another, so there are no stages.
 *
 * <p>Case inputs and mutations, all applied in {@link #prepare}:
 * <ul>
 * <li>daily: {@code day} is the persona's data index (0..27). The persona seed already stores a summary for every
 * logged day, so the stored summaries are removed first (the generator would return them untouched).
 * {@code add-rows}: the rows in {@code add} are logged on that day on top of the persona's own.
 * {@code blank-day}: the day is 40 days before today, where only the rows of {@code add} exist.</li>
 * <li>weekly: {@code week} is the Monday. Without a mutation the persona's own daily summaries are condensed.
 * {@code written-days}: the week's summaries are replaced by the narratives in {@code days} (date to text).</li>
 * <li>monthly: {@code month} is the 1st, {@code weeks} (Monday to text) are stored as the week rungs.</li>
 * <li>portrait: without a mutation the persona's eight facts. {@code subset}: only the facts at the indexes in
 * {@code keep} stay. {@code added}: the facts in {@code add} are stored too (two may contradict each other; one with
 * {@code validTo} in the past is history). {@code superseded}: the fact at {@code old} is superseded by {@code by}.
 * {@code people}: the people in {@code people} (name, relationship) are known. {@code replaced}: only the facts of
 * {@code add} are known. Several of these keys may sit in one input.</li>
 * <li>label: {@code items} (memories) or {@code facts}; {@code batch} is only a name for several lines in one call.</li>
 * </ul>
 */
public class MemoryCases implements AreaCases {

    static final String DAILY = "companion_daily_summary/narrative";
    static final String WEEKLY = "companion_consolidation/weekly";
    static final String MONTHLY = "companion_consolidation/monthly";
    static final String PORTRAIT = "companion_portrait/generate";
    static final String MERGE = "companion_fact_merge/judge";
    static final String RELATION = "companion_fact_relation/relation";
    static final String LABEL = "memory_label/classify";
    static final String REWRITE = "companion_recall/query_rewrite";

    private static final int BLANK_DAY_OFFSET = 40;

    private final DailySummaryService dailySummaries;
    private final PeriodSummaryService periodSummaries;
    private final KnowledgePortraitService portraits;
    private final FactMergeJudge mergeJudge;
    private final FactRelationJudge relationJudge;
    private final MemoryLabeller labeller;
    private final LlmMemoryQueryRewriter rewriter;
    private final KnowledgeFactRepository factRepository;
    private final MentionRepository mentionRepository;
    private final KnowledgeFactPopulator facts;
    private final DailySummaryPopulator dailyRows;
    private final PeriodSummaryPopulator periodRows;
    private final MemoryItemPopulator items;
    private final PersonPopulator people;
    private final MentionPopulator mentions;
    private final CheckInPopulator checkIns;
    private final SleepLogPopulator sleeps;
    private final WeightLogPopulator weights;
    private final MealPopulator meals;
    private final IntentionPopulator intentions;
    private final JdbcTemplate jdbc;

    /** The rows the current label case added, per user: the only ones the sweep may still find unlabelled. */
    private final Map<UUID, List<UUID>> labelTargets = new ConcurrentHashMap<>();
    private int sweeps;

    public MemoryCases(DailySummaryService dailySummaries, PeriodSummaryService periodSummaries,
                       KnowledgePortraitService portraits, FactMergeJudge mergeJudge, FactRelationJudge relationJudge,
                       MemoryLabeller labeller, LlmMemoryQueryRewriter rewriter, KnowledgeFactRepository factRepository,
                       MentionRepository mentionRepository, KnowledgeFactPopulator facts,
                       DailySummaryPopulator dailyRows, PeriodSummaryPopulator periodRows, MemoryItemPopulator items,
                       PersonPopulator people, MentionPopulator mentions, CheckInPopulator checkIns,
                       SleepLogPopulator sleeps, WeightLogPopulator weights, MealPopulator meals,
                       IntentionPopulator intentions, JdbcTemplate jdbc) {
        this.dailySummaries = dailySummaries;
        this.periodSummaries = periodSummaries;
        this.portraits = portraits;
        this.mergeJudge = mergeJudge;
        this.relationJudge = relationJudge;
        this.labeller = labeller;
        this.rewriter = rewriter;
        this.factRepository = factRepository;
        this.mentionRepository = mentionRepository;
        this.facts = facts;
        this.dailyRows = dailyRows;
        this.periodRows = periodRows;
        this.items = items;
        this.people = people;
        this.mentions = mentions;
        this.checkIns = checkIns;
        this.sleeps = sleeps;
        this.weights = weights;
        this.meals = meals;
        this.intentions = intentions;
        this.jdbc = jdbc;
    }

    @Override
    public String area() {
        return "memory";
    }

    @Override
    public Set<String> features() {
        return Set.of(DAILY, WEEKLY, MONTHLY, PORTRAIT, MERGE, RELATION, LABEL, REWRITE);
    }

    @Override
    public void prepare(EvalCase c, UUID user) {
        switch (c.feature()) {
            case DAILY -> prepareDay(c, user);
            case WEEKLY -> prepareWeek(c, user);
            case MONTHLY -> map(c.input().get("weeks")).forEach((monday, text) -> periodRows.periodSummary(user,
                PeriodSummaryEntity.GRANULARITY_WEEK, LocalDate.parse(monday), (String) text));
            case PORTRAIT -> preparePortrait(c, user);
            case LABEL -> prepareLabel(c, user);
            default -> {
                // the two judges and the rewrite take their whole input as arguments
            }
        }
    }

    @Override
    public Object run(EvalCase c, UUID user) {
        return switch (c.feature()) {
            case DAILY -> narrative(dailySummaries.generate(user, dayOf(c)));
            case WEEKLY -> text(periodSummaries.generateWeek(user, LocalDate.parse(str(c, "week"))));
            case MONTHLY -> text(periodSummaries.generateMonth(user, LocalDate.parse(str(c, "month"))));
            case PORTRAIT -> portrait(user);
            case MERGE -> merge(c, user);
            case RELATION -> relation(c, user);
            case LABEL -> label(user);
            case REWRITE -> rewriter.rewrite(str(c, "query"), history(c));
            default -> throw new IllegalStateException("Unknown feature " + c.feature());
        };
    }

    @Override
    @SuppressWarnings("unchecked")
    public Boolean right(EvalCase c, Object output) {
        JsonNode expected = c.expected();
        if (expected == null) {
            return null;
        }
        return switch (c.feature()) {
            case MERGE -> output instanceof Map<?, ?> m && Boolean.valueOf(expected.get("merge").asBoolean())
                .equals(m.get("merge"));
            case RELATION -> expected.get("relation").asString().equals(output);
            case LABEL -> labelsMatch(expected.get("labels"), (List<Map<String, Object>>) output);
            case REWRITE -> output instanceof String s && containsTerms(s, expected.get("terms"));
            default -> null;
        };
    }

    /** Every term has to be there; {@code a|b} accepts either form. Case is ignored, accents are not. */
    static boolean containsTerms(String text, JsonNode terms) {
        String lower = text.toLowerCase(Locale.ROOT);
        for (JsonNode term : terms) {
            boolean found = false;
            for (String alternative : term.asString().split("\\|")) {
                found |= lower.contains(alternative.toLowerCase(Locale.ROOT));
            }
            if (!found) {
                return false;
            }
        }
        return true;
    }

    private static boolean labelsMatch(JsonNode expected, List<Map<String, Object>> labels) {
        if (labels == null || labels.size() != expected.size()) {
            return false;
        }
        for (int i = 0; i < expected.size(); i++) {
            JsonNode want = expected.get(i);
            Map<String, Object> got = labels.get(i);
            if (!want.get("sensitivity").asString().equals(got.get("sensitivity"))) {
                return false;
            }
            // a topic is expected only where one is clearly right
            if (want.hasNonNull("topic") && !want.get("topic").asString().equals(got.get("topic"))) {
                return false;
            }
        }
        return true;
    }

    // --- daily -----------------------------------------------------------------------------------------------------

    private LocalDate dayOf(EvalCase c) {
        return "blank-day".equals(c.input().get("mutation")) ? c.asOf().minusDays(BLANK_DAY_OFFSET)
            : ModelComparePersonas.dayOf(c.asOf(), ((Number) c.input().get("day")).intValue());
    }

    private void prepareDay(EvalCase c, UUID user) {
        jdbc.update("delete from daily_summary where created_by = ?", user);
        LocalDate day = dayOf(c);
        for (Map<String, Object> row : rows(c.input().get("add"))) {
            switch ((String) row.get("kind")) {
                case "checkin" -> checkIns.createCheckIn(user, day, (String) row.getOrDefault("time", "20:00"),
                    integer(row.get("e")), integer(row.get("s")), null, null, (String) row.get("note"));
                case "sleep" -> sleeps.createSleepLog(user, day, decimal(row.get("hours")), integer(row.get("quality")));
                case "weight" -> weights.createWeightLog(user, day, decimal(row.get("kg")));
                case "meal" -> meals.createMealWithItems(user, day, (String) row.get("slot"),
                    List.of(new MealPopulator.Line((String) row.get("name"), String.valueOf(row.get("kcal")),
                        String.valueOf(row.get("p")), "0", "0", (short) 2)));
                case "intention" -> intentions.reflection(user, day, (String) row.get("value"));
                case "mention" -> mention(user, day, row);
                default -> throw new IllegalStateException("Unknown row in " + c.id() + ": " + row);
            }
        }
    }

    private void mention(UUID user, LocalDate day, Map<String, Object> row) {
        UUID person = people.createPerson(user, (String) row.get("name")).getId();
        var mention = mentions.createMention(user, person,
            day.atTime(LocalTime.of(18, 0)).atZone(ModelComparePersonas.BUDAPEST).toInstant(),
            (String) row.get("tone"));
        mention.setExcerpt((String) row.get("excerpt"));
        mentionRepository.saveAndFlush(mention);
    }

    private static String narrative(DailySummaryEntity summary) {
        return summary == null ? null : summary.getNarrative();
    }

    // --- weekly and monthly ----------------------------------------------------------------------------------------

    private void prepareWeek(EvalCase c, UUID user) {
        if (!"written-days".equals(c.input().get("mutation"))) {
            return;
        }
        LocalDate monday = LocalDate.parse(str(c, "week"));
        jdbc.update("delete from daily_summary where created_by = ? and summary_date between ? and ?",
            user, monday, monday.plusDays(6));
        map(c.input().get("days")).forEach((day, text) -> dailyRows.summary(user, LocalDate.parse(day), (String) text));
    }

    private static String text(PeriodSummaryEntity summary) {
        return summary == null ? null : summary.getSummaryText();
    }

    // --- portrait --------------------------------------------------------------------------------------------------

    private void preparePortrait(EvalCase c, UUID user) {
        List<ModelComparePersonas.FactSeed> seeded = ModelComparePersonas.persona(c.persona()).facts();
        if ("replaced".equals(c.input().get("mutation"))) {
            jdbc.update("delete from knowledge_fact where created_by = ?", user);
        }
        if (c.input().get("keep") instanceof List<?> keep) {
            for (int i = 0; i < seeded.size(); i++) {
                if (!keep.contains(i)) {
                    jdbc.update("delete from knowledge_fact where created_by = ? and fact_text = ?",
                        user, seeded.get(i).text());
                }
            }
        }
        for (Map<String, Object> row : rows(c.input().get("add"))) {
            KnowledgeFactEntity fact = facts.fact(user, (String) row.get("text"), (String) row.get("category"), 1);
            if (row.get("validTo") != null) {
                fact.setValidTo(LocalDate.parse((String) row.get("validTo")));
                factRepository.saveAndFlush(fact);
            }
        }
        if (c.input().get("old") != null) {
            ModelComparePersonas.FactSeed old = seeded.get(integer(c.input().get("old")));
            KnowledgeFactEntity newer = facts.fact(user, str(c, "by"), old.category(), 1);
            UUID oldId = jdbc.queryForObject(
                "select id from knowledge_fact where created_by = ? and fact_text = ?", UUID.class, user, old.text());
            KnowledgeFactEntity superseded = factRepository.findById(oldId).orElseThrow();
            superseded.setSupersededBy(newer.getId());
            superseded.setIncludeInPrompt(false);
            factRepository.saveAndFlush(superseded);
        }
        for (Map<String, Object> row : rows(c.input().get("people"))) {
            var person = people.createPerson(user, (String) row.get("name"), "teammate", "positive");
            jdbc.update("update person set relationship_hu = ? where id = ?",
                row.get("relationship"), person.getId());
        }
    }

    /** What the screen shows: the text and the groups, each group with its facts' texts instead of their ids. */
    private Object portrait(UUID user) {
        KnowledgePortraitResponse response = portraits.get(user);
        if (response.getText() == null && response.getGroups().isEmpty()) {
            return null;
        }
        Map<UUID, String> texts = new LinkedHashMap<>();
        factRepository.findAllById(response.getGroups().stream().flatMap(g -> g.getFactIds().stream()).toList())
            .forEach(f -> texts.put(f.getId(), f.getFactText()));
        Map<String, Object> shown = new LinkedHashMap<>();
        shown.put("text", response.getText());
        shown.put("groups", response.getGroups().stream().map(g -> Map.of("topic", g.getTopic(), "name", g.getName(),
            "facts", g.getFactIds().stream().map(texts::get).toList())).toList());
        return shown;
    }

    // --- judges ----------------------------------------------------------------------------------------------------

    private Object merge(EvalCase c, UUID user) {
        List<KnowledgeFactEntity> pair = new ArrayList<>();
        for (String side : List.of("a", "b")) {
            KnowledgeFactEntity fact = new KnowledgeFactEntity();
            fact.setFactText(str(c, side));
            pair.add(fact);
        }
        var groups = mergeJudge.judgeAnswered(user, pair)
            .orElseThrow(() -> new IllegalStateException("The merge judge gave no usable answer")).groups();
        Map<String, Object> verdict = new LinkedHashMap<>();
        verdict.put("merge", !groups.isEmpty());
        verdict.put("groups", groups);
        return verdict;
    }

    private Object relation(EvalCase c, UUID user) {
        var result = relationJudge.judge(user, List.of(new FactRelationJudge.Pair("P1", str(c, "new"), str(c, "old"))));
        if (result.failed()) {
            throw new IllegalStateException("The relation judge gave no usable answer");
        }
        return result.label("P1").name();
    }

    // --- labeller --------------------------------------------------------------------------------------------------

    private void prepareLabel(EvalCase c, UUID user) {
        List<UUID> targets = new ArrayList<>();
        for (Map<String, Object> row : rows(c.input().get("items"))) {
            targets.add(items.item(user, "journal_entry", UUID.randomUUID(), (String) row.get("title"),
                (String) row.get("content"), c.asOf().minusDays(1), new String[0], new String[0],
                io.mrkuhne.mezo.feature.companion.memory.entity.MemoryProvenanceEnvelope.empty()).getId());
        }
        for (Map<String, Object> row : rows(c.input().get("facts"))) {
            targets.add(facts.fact(user, (String) row.get("text"), (String) row.get("category"), 1).getId());
        }
        labelTargets.put(user, targets);
    }

    /**
     * The sweep goes over every account, so everything else still unlabelled is labelled by hand first: otherwise the
     * persona's own facts and the earlier cases' rows would ride in (and be billed with) this case. Each sweep gets a
     * later "now" than the last one's retry delay, so one failed call does not silence the cases after it.
     */
    private Object label(UUID user) {
        List<UUID> targets = labelTargets.getOrDefault(user, List.of());
        String keep = targets.isEmpty() ? "" : " and id not in ('"
            + String.join("','", targets.stream().map(UUID::toString).toList()) + "')";
        jdbc.update("update memory_item set sensitivity = 'none' where sensitivity is null" + keep);
        jdbc.update("update knowledge_fact set sensitivity = coalesce(sensitivity, 'none'),"
            + " topic = coalesce(topic, 'egyeb') where (sensitivity is null or topic is null)" + keep);
        int written = labeller.sweep(Instant.now().plus(Duration.ofMinutes(16L * ++sweeps)));

        List<Map<String, Object>> labels = new ArrayList<>();
        for (UUID target : targets) {
            labels.add(jdbc.queryForMap(
                "select content as text, sensitivity, topics[1] as topic from memory_item where id = ?"
                    + " union all select fact_text, sensitivity, topic from knowledge_fact where id = ?",
                target, target));
        }
        return new Result(labels, Map.of("labelled", written), null, null);
    }

    // --- input -----------------------------------------------------------------------------------------------------

    private static List<CompanionLlm.Turn> history(EvalCase c) {
        return rows(c.input().get("history")).stream().map(turn -> new CompanionLlm.Turn(
            CompanionLlm.Role.valueOf((String) turn.get("role")), (String) turn.get("content"))).toList();
    }

    private static String str(EvalCase c, String key) {
        return (String) c.input().get(key);
    }

    private static Integer integer(Object value) {
        return value == null ? null : ((Number) value).intValue();
    }

    private static BigDecimal decimal(Object value) {
        return new BigDecimal(String.valueOf(value));
    }

    @SuppressWarnings("unchecked")
    private static List<Map<String, Object>> rows(Object value) {
        return value == null ? List.of() : (List<Map<String, Object>>) value;
    }

    @SuppressWarnings("unchecked")
    private static Map<String, Object> map(Object value) {
        return value == null ? Map.of() : (Map<String, Object>) value;
    }
}
