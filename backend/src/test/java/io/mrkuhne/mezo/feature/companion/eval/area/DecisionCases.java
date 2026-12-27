package io.mrkuhne.mezo.feature.companion.eval.area;

import io.mrkuhne.mezo.feature.capacity.service.EventScore;
import io.mrkuhne.mezo.feature.capacity.service.EventScoringService;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEventEntity;
import io.mrkuhne.mezo.feature.companion.entity.TestPlanEnvelope;
import io.mrkuhne.mezo.feature.companion.eval.AreaCases;
import io.mrkuhne.mezo.feature.companion.eval.EvalCase;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphEdgeEntity;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphNodeEntity;
import io.mrkuhne.mezo.feature.companion.graph.repository.GraphNodeRepository;
import io.mrkuhne.mezo.feature.companion.graph.service.GraphEdgeStructurer;
import io.mrkuhne.mezo.feature.companion.graph.service.GraphService;
import io.mrkuhne.mezo.feature.companion.graph.service.LifeEventExtractionService;
import io.mrkuhne.mezo.feature.companion.reflection.entity.TextSignalEntity;
import io.mrkuhne.mezo.feature.companion.reflection.repository.TextSignalRepository;
import io.mrkuhne.mezo.feature.companion.reflection.service.QuickNoticeService;
import io.mrkuhne.mezo.feature.companion.reflection.service.TextSignalExtractor;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternEventRepository;
import io.mrkuhne.mezo.feature.companion.service.FactExtractionService;
import io.mrkuhne.mezo.feature.companion.service.PersonExtractionService;
import io.mrkuhne.mezo.feature.companion.service.PersonFactExtractionService;
import io.mrkuhne.mezo.feature.people.entity.MentionEntity;
import io.mrkuhne.mezo.feature.people.entity.PersonEntity;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import io.mrkuhne.mezo.feature.people.repository.MentionRepository;
import io.mrkuhne.mezo.feature.people.repository.PersonFactRepository;
import io.mrkuhne.mezo.feature.people.repository.PersonRepository;
import io.mrkuhne.mezo.feature.people.service.PersonFactService;
import io.mrkuhne.mezo.feature.wearable.entity.CalendarEventEntity;
import io.mrkuhne.mezo.feature.wearable.repository.CalendarEventRepository;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.CalendarEventPopulator;
import io.mrkuhne.mezo.support.populator.GraphPopulator;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.MentionPopulator;
import io.mrkuhne.mezo.support.populator.PatternPopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import io.mrkuhne.mezo.support.populator.TextSignalPopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.StreamSupport;
import tools.jackson.databind.JsonNode;

/**
 * The internal decisions and extractions of the full measurement (mezo-r36n9.534): things the user never reads as
 * text but that shape what the app remembers and notices. Most have one right answer, so most cases carry
 * {@code expected} and {@link #right} checks it. Each function is driven through the public entry point production
 * calls, and the output is what that call left in the database.
 *
 * <p>No case needs a named {@code mutation}: what differs from the persona is stated in the case input and added by
 * {@link #prepare}. Two of those additions replace persona data: the structurer cases first remove the persona's own
 * graph nodes, so the only link targets are the listed ones, and every added person is stripped of the populator's
 * placeholder notes.
 *
 * <p>Inputs: facts {@code {user, assistant, people?, known?}}; person facts {@code {user, assistant, people, known?}};
 * people extraction {@code {journal, people?, mentions?}} and life events {@code {journal}}, both dated
 * {@value #NARRATIVE_DAYS_BACK} days before the case's day; edges {@code {new, nodes}}; signals {@code {text}};
 * quick notice {@code {text, mood, energy, stress, people, topics, prior, open?}}; scoring {@code {events}}.
 */
public class DecisionCases implements AreaCases {

    public static final String FACT = "companion_fact_extract/extract";
    public static final String PERSON_FACT = "companion_person_fact_extract/extract";
    public static final String PEOPLE = "people_extraction/enrich_and_candidates";
    public static final String LIFE_EVENT = "companion_graph/extract_life_events";
    public static final String EDGES = "companion_graph/structure_edges";
    public static final String SIGNAL = "companion_reflection/signal_";
    public static final String QUICK_NOTICE = "companion_reflection/quick_notice";
    public static final String SCORE = "capacity_event_score/score";

    private static final int NARRATIVE_DAYS_BACK = 5;
    private static final ZoneId ZONE = ZoneId.of("Europe/Budapest");

    private final FactExtractionService factExtraction;
    private final PersonFactExtractionService personFactExtraction;
    private final PersonExtractionService peopleExtraction;
    private final LifeEventExtractionService lifeEvents;
    private final GraphEdgeStructurer structurer;
    private final TextSignalExtractor signals;
    private final QuickNoticeService quickNotice;
    private final EventScoringService scoring;
    private final PersonFactService personFacts;
    private final GraphService graph;
    private final LearnedFactRepository learned;
    private final PersonRepository persons;
    private final PersonFactRepository personFactRows;
    private final MentionRepository mentions;
    private final GraphNodeRepository nodes;
    private final PatternEventRepository patternEvents;
    private final CalendarEventRepository calendar;
    private final TextSignalRepository textSignals;
    private final AiConversationPopulator conversations;
    private final AiMessagePopulator messages;
    private final PersonPopulator personPopulator;
    private final KnowledgeFactPopulator knowledge;
    private final JournalPopulator journal;
    private final MentionPopulator mentionPopulator;
    private final GraphPopulator graphPopulator;
    private final TextSignalPopulator signalPopulator;
    private final PatternPopulator patterns;
    private final CalendarEventPopulator events;

    public DecisionCases(FactExtractionService factExtraction, PersonFactExtractionService personFactExtraction,
                         PersonExtractionService peopleExtraction, LifeEventExtractionService lifeEvents,
                         GraphEdgeStructurer structurer, TextSignalExtractor signals, QuickNoticeService quickNotice,
                         EventScoringService scoring, PersonFactService personFacts, GraphService graph,
                         LearnedFactRepository learned, PersonRepository persons, PersonFactRepository personFactRows,
                         MentionRepository mentions, GraphNodeRepository nodes, PatternEventRepository patternEvents,
                         CalendarEventRepository calendar, TextSignalRepository textSignals,
                         AiConversationPopulator conversations,
                         AiMessagePopulator messages, PersonPopulator personPopulator,
                         KnowledgeFactPopulator knowledge, JournalPopulator journal, MentionPopulator mentionPopulator,
                         GraphPopulator graphPopulator, TextSignalPopulator signalPopulator, PatternPopulator patterns,
                         CalendarEventPopulator events) {
        this.factExtraction = factExtraction;
        this.personFactExtraction = personFactExtraction;
        this.peopleExtraction = peopleExtraction;
        this.lifeEvents = lifeEvents;
        this.structurer = structurer;
        this.signals = signals;
        this.quickNotice = quickNotice;
        this.scoring = scoring;
        this.personFacts = personFacts;
        this.graph = graph;
        this.learned = learned;
        this.persons = persons;
        this.personFactRows = personFactRows;
        this.mentions = mentions;
        this.nodes = nodes;
        this.patternEvents = patternEvents;
        this.calendar = calendar;
        this.textSignals = textSignals;
        this.conversations = conversations;
        this.messages = messages;
        this.personPopulator = personPopulator;
        this.knowledge = knowledge;
        this.journal = journal;
        this.mentionPopulator = mentionPopulator;
        this.graphPopulator = graphPopulator;
        this.signalPopulator = signalPopulator;
        this.patterns = patterns;
        this.events = events;
    }

    @Override
    public String area() {
        return "decision";
    }

    @Override
    public Set<String> features() {
        return Set.of(FACT, PERSON_FACT, PEOPLE, LIFE_EVENT, EDGES, SIGNAL + TextSignalEntity.SOURCE_JOURNAL,
            SIGNAL + TextSignalEntity.SOURCE_GRATITUDE, SIGNAL + TextSignalEntity.SOURCE_CHAT_DAY, QUICK_NOTICE,
            SCORE);
    }

    // ---------------------------------------------------------------- prepare

    @Override
    public void prepare(EvalCase c, UUID user) {
        Map<String, Object> in = c.input();
        // a quick notice's "people" are the signal's first names, not Person rows
        if (!QUICK_NOTICE.equals(c.feature())) {
            maps(in.get("people")).forEach(p -> person(user, p));
        }
        switch (c.feature()) {
            case FACT -> maps(in.get("known"))
                .forEach(k -> knowledge.fact(user, str(k, "text"), str(k, "category"), 1));
            case PERSON_FACT -> maps(in.get("known")).forEach(k -> personFacts.capture(user,
                PersonFactEntity.SOURCE_CHAT_TURN, UUID.randomUUID().toString(), List.of(
                    new PersonFactService.PersonFactCapture(personId(user, str(k, "person")), str(k, "kind"),
                        str(k, "text"), "sure"))));
            case PEOPLE -> {
                LocalDate day = narrativeDay(c);
                strings(in.get("journal")).forEach(text -> journal.createEntry(user, day, text, "quickinput"));
                for (Map<String, Object> m : maps(in.get("mentions"))) {
                    MentionEntity mention = mentionPopulator.createMention(user, personId(user, str(m, "person")),
                        day.atTime(18, 0).atZone(ZONE).toInstant(), null);
                    mention.setExcerpt(str(m, "excerpt"));
                    mentions.saveAndFlush(mention);
                }
            }
            case LIFE_EVENT -> strings(in.get("journal"))
                .forEach(text -> journal.createEntry(user, narrativeDay(c), text, "quickinput"));
            case EDGES -> {
                activeNodes(user).forEach(graphPopulator::softDeleteNode);
                maps(in.get("nodes")).forEach(n -> graphPopulator.createNode(user, str(n, "kind"), str(n, "title")));
                Map<String, Object> added = map(in.get("new"));
                GraphNodeEntity node = graphPopulator.createNode(user, str(added, "kind"), str(added, "title"));
                if (added.get("summary") != null) {
                    node.setSummary(str(added, "summary"));
                    nodes.saveAndFlush(node);
                }
            }
            case QUICK_NOTICE -> prepareNotice(c, user);
            case SCORE -> maps(in.get("events")).forEach(e -> event(user, c.asOf(), e));
            default -> { }
        }
    }

    private void person(UUID user, Map<String, Object> spec) {
        PersonEntity person = personPopulator.createPerson(user, str(spec, "name"),
            spec.get("relationship") == null ? "friend" : str(spec, "relationship"), "positive");
        person.setAliases(new ArrayList<>(strings(spec.get("aliases"))));
        person.setKnownFacts(new ArrayList<>());
        person.setNotes(null);
        persons.saveAndFlush(person);
    }

    /** Earlier days' signals make the third-mention and topic-streak triggers, the open guess the fourth one. */
    private void prepareNotice(EvalCase c, UUID user) {
        Map<String, Object> in = c.input();
        for (Map<String, Object> earlier : maps(in.get("prior"))) {
            signalPopulator.signal(user, TextSignalEntity.SOURCE_JOURNAL, UUID.randomUUID(),
                c.asOf().minusDays(number(earlier, "ago")), 3, 3, 2, strings(earlier.get("people")),
                strings(earlier.get("topics")));
        }
        if (in.get("open") != null) {
            Map<String, Object> open = map(in.get("open"));
            PatternEntity pattern = patterns.reflection(user,
                new TestPlanEnvelope(str(open, "series"), "signal:mood", 0, "positive", 10, 3, 60),
                PatternEntity.STATUS_PROPOSED);
            pattern.setTitle(str(open, "title"));
            pattern.setMechanism(str(open, "title"));
            patterns.save(pattern);
        }
        UUID source = journal.createEntry(user, c.asOf(), str(in, "text"), "quickinput").getId();
        signalPopulator.signal(user, TextSignalEntity.SOURCE_JOURNAL, source, c.asOf(), number(in, "mood"),
            number(in, "energy"), number(in, "stress"), strings(in.get("people")), strings(in.get("topics")));
    }

    private void event(UUID user, LocalDate day, Map<String, Object> spec) {
        CalendarEventEntity event = events.createEvent(user, day, str(spec, "title"), at(day, str(spec, "start")),
            at(day, str(spec, "end")));
        if (spec.get("guests") != null) {
            event.setAttendeeCount(number(spec, "guests"));
        }
        event.setLocation(str(spec, "location"));
        event.setNotes(str(spec, "notes"));
        calendar.saveAndFlush(event);
    }

    // ---------------------------------------------------------------- run

    @Override
    public Object run(EvalCase c, UUID user) {
        return switch (c.feature()) {
            case FACT -> facts(c, user);
            case PERSON_FACT -> personFacts(c, user);
            case PEOPLE -> people(c, user);
            case LIFE_EVENT -> lifeEvents(c, user);
            case EDGES -> edges(c, user);
            case QUICK_NOTICE -> notice(c, user);
            case SCORE -> scores(c, user);
            default -> signals.extract(user, c.feature().substring(SIGNAL.length()), UUID.randomUUID(),
                str(c.input(), "text")).orElse(null);
        };
    }

    private UUID userMessage(EvalCase c, UUID user) {
        return messages.message(conversations.conversation(user), AiMessageEntity.ROLE_USER, str(c.input(), "user"))
            .getId();
    }

    private Object facts(EvalCase c, UUID user) {
        factExtraction.extractFromTurn(user, userMessage(c, user), str(c.input(), "user"),
            str(c.input(), "assistant"));
        List<Map<String, Object>> rows = new ArrayList<>();
        for (LearnedFactEntity fact : learned.findByCreatedByAndDeletedFalse(user)) {
            rows.add(row("text", fact.getCandidateText(), "category", fact.getCategory(),
                "decision", fact.getDecision(),
                "replaces", fact.getReplacesFactId() != null || fact.getTargetFactId() != null));
        }
        return Map.of("facts", rows);
    }

    private Object personFacts(EvalCase c, UUID user) {
        Set<UUID> before = personFactRows.findAll().stream().map(PersonFactEntity::getId).collect(Collectors.toSet());
        personFactExtraction.extractFromTurn(user, userMessage(c, user), str(c.input(), "user"),
            str(c.input(), "assistant"));
        return Map.of("facts", newPersonFacts(user, before));
    }

    private List<Map<String, Object>> newPersonFacts(UUID user, Set<UUID> before) {
        List<Map<String, Object>> rows = new ArrayList<>();
        for (PersonEntity person : persons.findAllByCreatedByAndDeletedFalseOrderByNameAsc(user)) {
            personFactRows.findByCreatedByAndPersonIdAndDeletedFalseOrderByCreatedAtDesc(user, person.getId())
                .stream().filter(f -> !before.contains(f.getId()))
                .forEach(f -> rows.add(row("person", person.getName(), "kind", f.getKind(), "text",
                    f.getFactText())));
        }
        return rows;
    }

    private Object people(EvalCase c, UUID user) {
        Set<UUID> before = personFactRows.findAll().stream().map(PersonFactEntity::getId).collect(Collectors.toSet());
        peopleExtraction.extractFor(user, narrativeDay(c));
        List<PersonEntity> all = persons.findAllByCreatedByAndDeletedFalseOrderByNameAsc(user);
        Map<UUID, String> names = all.stream().collect(Collectors.toMap(PersonEntity::getId, PersonEntity::getName));
        List<Map<String, Object>> toned = mentions.findAllByCreatedByAndDeletedFalseOrderByTsDesc(user).stream()
            .filter(m -> m.getTone() != null)
            .map(m -> row("person", names.get(m.getPersonId()), "tone", m.getTone(), "intensity", m.getIntensity(),
                "context", m.getContextLabel()))
            .toList();
        List<String> candidates = all.stream().filter(p -> "candidate".equals(p.getStatus()))
            .map(PersonEntity::getName).toList();
        return row("mentions", toned, "candidates", candidates, "facts", newPersonFacts(user, before));
    }

    private Object lifeEvents(EvalCase c, UUID user) {
        Set<UUID> before = nodes.findAll().stream().map(GraphNodeEntity::getId).collect(Collectors.toSet());
        lifeEvents.extractFor(user, narrativeDay(c));
        return Map.of("events", nodes.findAll().stream()
            .filter(n -> user.equals(n.getCreatedBy()) && !before.contains(n.getId()))
            .map(n -> row("title", n.getTitle(), "summary", n.getSummary(), "edges",
                n.getMeta() == null ? null : n.getMeta().get("proposedEdges")))
            .toList());
    }

    private Object edges(EvalCase c, UUID user) {
        String title = str(map(c.input().get("new")), "title");
        List<GraphNodeEntity> active = activeNodes(user);
        GraphNodeEntity added = active.stream().filter(n -> title.equals(n.getTitle())).findFirst().orElseThrow();
        Map<UUID, String> titles = active.stream()
            .collect(Collectors.toMap(GraphNodeEntity::getId, GraphNodeEntity::getTitle));
        structurer.structureEdges(user, added, "pattern", added.getId());
        List<Map<String, Object>> rows = new ArrayList<>();
        for (GraphEdgeEntity edge : graph.edgesFrom(user, added.getId())) {
            rows.add(row("to", titles.get(edge.getToNodeId()), "kind", edge.getKind(), "weight", edge.getWeight()));
        }
        return Map.of("edges", rows);
    }

    /** Null when nothing was appended: the function decided to say nothing. */
    private Object notice(EvalCase c, UUID user) {
        TextSignalEntity today = textSignals.findAll().stream()
            .filter(s -> user.equals(s.getCreatedBy()) && c.asOf().equals(s.getOccurredOn()))
            .findFirst().orElseThrow();
        quickNotice.onSignal(user, today.getId());
        return patternEvents.findAll().stream()
            .filter(e -> user.equals(e.getCreatedBy()) && PatternEventEntity.KIND_OBSERVATION.equals(e.getKind()))
            .map(e -> e.getPayload().text()).filter(Objects::nonNull).findFirst().orElse(null);
    }

    private Object scores(EvalCase c, UUID user) {
        Map<UUID, EventScore> scored = scoring.scoresFor(user, c.asOf(), c.asOf());
        List<Map<String, Object>> rows = new ArrayList<>();
        for (CalendarEventEntity event : calendar
            .findByCreatedByAndDeletedFalseAndDateOrderByStartAt(user, c.asOf())) {
            EventScore score = scored.get(event.getId());
            if (score != null) {
                rows.add(row("title", event.getTitle(), "mental", score.mental(), "social", score.social(),
                    "physical", score.physical(), "restores", score.restores(), "kind", score.kind(),
                    "source", score.source()));
            }
        }
        return Map.of("events", rows);
    }

    // ---------------------------------------------------------------- right

    @Override
    public Boolean right(EvalCase c, Object output) {
        JsonNode expected = c.expected();
        if (expected == null) {
            return null;
        }
        Map<String, Object> out = output instanceof Map<?, ?> ? map(output) : Map.of();
        return switch (c.feature()) {
            case FACT -> rightFacts(expected, maps(out.get("facts")));
            case PERSON_FACT -> rightPersonFacts(expected, maps(out.get("facts")));
            case PEOPLE -> rightPeople(expected, out);
            case LIFE_EVENT -> rightLifeEvent(expected, maps(out.get("events")));
            case EDGES -> rightEdges(expected, maps(out.get("edges")));
            case SCORE -> rightScores(expected, maps(out.get("events")));
            default -> rightSignal(expected, (TextSignalExtractor.ExtractedSignal) output);
        };
    }

    static boolean rightFacts(JsonNode expected, List<Map<String, Object>> facts) {
        List<String> wanted = texts(expected.path("facts"));
        if (wanted.isEmpty() && !facts.isEmpty()) {
            return false;
        }
        boolean present = wanted.stream()
            .allMatch(anchor -> facts.stream().anyMatch(f -> mentions(f.get("text"), anchor)));
        boolean absent = texts(expected.path("forbidden")).stream()
            .noneMatch(anchor -> facts.stream().anyMatch(f -> mentions(f.get("text"), anchor)));
        boolean replaced = !expected.path("replaces").asBoolean(false)
            || facts.stream().anyMatch(f -> Boolean.TRUE.equals(f.get("replaces")));
        return present && absent && replaced;
    }

    /** Every expected fact is there, and nothing about anybody who should get none. */
    static boolean rightPersonFacts(JsonNode expected, List<Map<String, Object>> facts) {
        List<JsonNode> wanted = list(expected.path("facts"));
        Set<String> allowed = wanted.stream().map(w -> w.path("person").asString()).collect(Collectors.toSet());
        return facts.stream().allMatch(f -> allowed.contains(String.valueOf(f.get("person"))))
            && wanted.stream().allMatch(w -> facts.stream()
                .anyMatch(f -> w.path("person").asString().equals(f.get("person"))
                    && mentions(f.get("text"), w.path("anchor").asString())));
    }

    private static boolean rightPeople(JsonNode expected, Map<String, Object> out) {
        Set<String> wanted = lower(texts(expected.path("candidates")));
        boolean candidates = lower(strings(out.get("candidates"))).equals(wanted);
        List<Map<String, Object>> toned = maps(out.get("mentions"));
        boolean tones = expected.path("tones").propertyStream()
            .allMatch(tone -> toned.stream().anyMatch(m -> tone.getKey().equals(m.get("person"))
                && Arrays.asList(tone.getValue().asString().split("\\|")).contains(String.valueOf(m.get("tone")))));
        return candidates && tones && rightPersonFacts(expected, maps(out.get("facts")));
    }

    static boolean rightLifeEvent(JsonNode expected, List<Map<String, Object>> found) {
        if (!expected.path("event").asBoolean(false)) {
            return found.isEmpty();
        }
        String anchor = expected.path("anchor").asString();
        return found.stream().anyMatch(e -> mentions(e.get("title") + " " + e.get("summary"), anchor));
    }

    static boolean rightEdges(JsonNode expected, List<Map<String, Object>> edges) {
        List<String> forbidden = texts(expected.path("none"));
        return edges.stream().noneMatch(e -> forbidden.contains(String.valueOf(e.get("to"))))
            && list(expected.path("edges")).stream().allMatch(w -> edges.stream()
                .anyMatch(e -> w.path("to").asString().equals(e.get("to"))
                    && Arrays.asList(w.path("kinds").asString().split("\\|")).contains(String.valueOf(e.get("kind")))));
    }

    private static boolean rightSignal(JsonNode expected, TextSignalExtractor.ExtractedSignal signal) {
        if (signal == null) {
            return false;
        }
        boolean confidence = !expected.has("confidence")
            || expected.path("confidence").asString().equals(signal.confidence());
        return confidence && inBand(expected.path("mood"), signal.mood())
            && inBand(expected.path("energy"), signal.energy()) && inBand(expected.path("stress"), signal.stress())
            && lower(signal.people()).equals(lower(texts(expected.path("people"))))
            && lower(signal.topics()).containsAll(lower(texts(expected.path("topics"))));
    }

    /** A model score only: the rule fallback means the model's answer was not usable. */
    static boolean rightScores(JsonNode expected, List<Map<String, Object>> scored) {
        return list(expected.path("events")).stream().allMatch(w -> scored.stream()
            .filter(s -> w.path("title").asString().equals(s.get("title")))
            .anyMatch(s -> "llm".equals(s.get("source")) && inBand(w.path("mental"), s.get("mental"))
                && inBand(w.path("social"), s.get("social")) && inBand(w.path("physical"), s.get("physical"))
                && (!w.has("restores") || Objects.equals(w.path("restores").asBoolean(false), s.get("restores")))
                && Arrays.asList(w.path("kind").asString().split("\\|")).contains(String.valueOf(s.get("kind")))));
    }

    // ---------------------------------------------------------------- helpers

    /** An absent band is not judged; a present one needs a number inside it. */
    private static boolean inBand(JsonNode band, Object value) {
        if (band.isMissingNode()) {
            return true;
        }
        return value instanceof Number n && n.intValue() >= band.get(0).asInt() && n.intValue() <= band.get(1).asInt();
    }

    private static boolean mentions(Object text, String spec) {
        return ChatCases.mentions(text == null ? null : String.valueOf(text), spec);
    }

    private static LocalDate narrativeDay(EvalCase c) {
        return c.asOf().minusDays(NARRATIVE_DAYS_BACK);
    }

    private static Instant at(LocalDate day, String time) {
        return day.atTime(LocalTime.parse(time)).atZone(ZONE).toInstant();
    }

    private UUID personId(UUID user, String name) {
        return persons.findAllByCreatedByAndDeletedFalseOrderByNameAsc(user).stream()
            .filter(p -> p.getName().equals(name)).findFirst().orElseThrow().getId();
    }

    private List<GraphNodeEntity> activeNodes(UUID user) {
        return nodes.findByCreatedByAndStatusAndDeletedFalseOrderByCreatedAtDesc(user, GraphNodeEntity.STATUS_ACTIVE);
    }

    private static Map<String, Object> row(Object... pairs) {
        Map<String, Object> row = new LinkedHashMap<>();
        for (int i = 0; i < pairs.length; i += 2) {
            row.put((String) pairs[i], pairs[i + 1]);
        }
        return row;
    }

    @SuppressWarnings("unchecked")
    private static Map<String, Object> map(Object value) {
        return (Map<String, Object>) value;
    }

    private static List<Map<String, Object>> maps(Object value) {
        return value instanceof List<?> items ? items.stream().map(DecisionCases::map).toList() : List.of();
    }

    private static List<String> strings(Object value) {
        return value instanceof List<?> items ? items.stream().map(String::valueOf).toList() : List.of();
    }

    private static String str(Map<String, Object> map, String key) {
        Object value = map.get(key);
        return value == null ? null : String.valueOf(value);
    }

    private static Integer number(Map<String, Object> map, String key) {
        return map.get(key) instanceof Number n ? n.intValue() : null;
    }

    private static List<JsonNode> list(JsonNode array) {
        return StreamSupport.stream(array.spliterator(), false).toList();
    }

    private static List<String> texts(JsonNode array) {
        return list(array).stream().map(JsonNode::asString).toList();
    }

    private static Set<String> lower(List<String> values) {
        return values == null ? Set.of()
            : values.stream().map(v -> v.toLowerCase(Locale.ROOT)).collect(Collectors.toSet());
    }
}
