package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryFence;

import com.fasterxml.jackson.databind.ObjectMapper;
import io.mrkuhne.mezo.api.dto.FactDecisionRequest;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.api.dto.UpdateFactRequest;
import io.mrkuhne.mezo.feature.companion.memory.dto.ConsumerPolicy;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryContext;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryContextItem;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryRequest;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryContextService;
import io.mrkuhne.mezo.feature.companion.service.ChatForgetService;
import io.mrkuhne.mezo.feature.companion.service.ForgetService;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.companion.service.FactCandidateService;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.PersonalRecordService;
import io.mrkuhne.mezo.feature.companion.tools.CompanionToolRegistry;
import io.mrkuhne.mezo.feature.companion.tools.ConversationContextTools;
import io.mrkuhne.mezo.feature.companion.tools.ToolContexts;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.BooleanSupplier;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.concurrent.ThreadPoolTaskExecutor;

/**
 * Replays one {@link AtlasScenario} through the real chat, forget, Tudás and retrieval services and reads the four
 * surfaces per probe (mezo-r36n9.485.1). Rows each event writes are shifted back to the scenario day, so "months ago"
 * is real in the database while the code under test runs unchanged.
 */
final class AtlasScenarioRunner {

    static final List<String> TOOL_SOURCES = List.of("knowledge_fact", "learned_fact", "person_fact", "ai_message",
            "daily_summary");
    private static final List<String> HISTORICAL_MARKERS = List.of("korábban", "már nem", "earlier", "no longer",
            "previously", "akkor igaz volt", "ekkor volt érvényes");
    /** Atlas 4.1: one long message; {@code chatter} × 24 of them pass the history cap of today. */
    private static final int CHATTER_CHARS = 5_000;
    private static final List<String> FILLER_HU = List.of("Milyen idő lesz holnap?", "Adj egy gyors receptet vacsorára.",
            "Mit nézzek ma este?", "Hogyan nyújtsak munka után?", "Mondj egy jó könyvet.", "Mennyi vizet igyak?");
    private static final List<String> FILLER_EN = List.of("What's a quick dinner idea?", "How should I stretch today?",
            "Recommend a podcast.", "How much water should I drink?", "Give me a short walk plan.", "Any tip for focus?");
    private static final ObjectMapper JSON = new ObjectMapper();

    record Deps(ChatService chat, ChatForgetService forget, FactCandidateService candidates,
                KnowledgeFactService facts, MemoryContextService memory, PersonalRecordService records,
                ConversationContextTools conversationTools, CompanionToolRegistry tools,
                DatabasePopulator users, AiConversationPopulator conversations, JdbcTemplate jdbc,
                ThreadPoolTaskExecutor executor, AtlasScriptBook llm, AtlasFixedClock clock, ZoneId zone,
                ForgetService forgetService,
                io.mrkuhne.mezo.feature.companion.usermodel.service.UserModelService userModel,
                io.mrkuhne.mezo.feature.companion.tools.FactHistoryTools historyTools) {
    }

    private final Deps d;

    /** Atlas 3.2: one user's nightly background pass on the scenario's "today" (set by the deterministic tier). */
    interface Night {
        void run(UUID user, LocalDate today);
    }

    private Night night;
    private int logged;

    AtlasScenarioRunner night(Night night) {
        this.night = night;
        return this;
    }

    AtlasScenarioRunner(Deps deps) {
        this.d = deps;
    }

    /** The replay's outcome: every probe's observation and the persona → user id map (live tier asks more). */
    record Result(List<ProbeObservation> observations, Map<String, UUID> personas) {
    }

    List<ProbeObservation> run(AtlasScenario s) {
        return replay(s).observations();
    }

    Result replay(AtlasScenario s) {
        return replay(s, true);
    }

    /** {@code withProbes} false: the history only (the live tier asks its own questions). */
    Result replay(AtlasScenario s, boolean withProbes) {
        Map<String, UUID> personas = new HashMap<>();
        Map<String, UUID> conversations = new HashMap<>();
        List<String> errors = new ArrayList<>();
        d.llm().clear();
        d.llm().paraphrases(s);
        d.llm().relations(s);
        Map<String, String> actions = new HashMap<>();
        for (AtlasScenario.Event e : s.events()) {
            UUID user = persona(s, personas, e.persona());
            LocalDate day = s.anchor().plusDays(e.day());
            setDay(day);
            Instant realStart = Instant.now();
            Snapshot before = "say".equals(e.type()) ? snapshot(user) : null;
            try {
                switch (e.type()) {
                    case "say" -> say(s, user, conversation(conversations, user, e.persona(), e.conversation()), e);
                    case "accept", "reject" -> decide(s, user, e, errors);
                    // Atlas 2.1: the owner accepts whatever the chip offered — nothing to do when a gate dropped it
                    case "acceptOffered" -> decide(s, user, e, new ArrayList<>());
                    case "edit" -> edit(s, user, e, errors);
                    case "forgetDrawer" -> d.forget().forgetAll(user,
                            conversation(conversations, user, e.persona(), e.conversation()), null);
                    case "filler" -> filler(s, user, e);
                    case "revoke" -> revoke(s, user, e);
                    // Atlas 4.1: someone he knows, and a conversation that outgrows the total budget
                    case "person" -> person(s, user, e);
                    case "chatter" -> chatter(user, conversation(conversations, user, e.persona(), e.conversation()), e);
                    // Atlas 3.1: a large profile, seeded as the stores would hold it
                    case "tell" -> seed(s, user, e, "chat");
                    case "observe" -> seed(s, user, e, "pattern");
                    case "about" -> update("insert into companion_preferences(created_by, about_me, "
                            + "custom_instructions, use_learned_profile, personality, steps_open, follow_ups) "
                            + "values (?, ?, '', true, 'default', false, true) on conflict (created_by) "
                            + "where is_deleted = false do update set about_me = excluded.about_me", user, e.user());
                    // Atlas 3.2: a note logged for a (possibly long past) day; the nightly background; the same with
                    // the owner correcting a fact while the merge judge answers
                    case "log" -> update("insert into check_in (created_by, date, slot_time, state, note) values "
                            + "(?, ?, ?, 'done', ?)", user, s.anchor().plusDays(e.n()),
                            String.format("%02d:%02d", 6 + (logged / 60) % 17, logged++ % 60), e.user());
                    case "night" -> runNight(user, day);
                    case "nightCorrecting" -> {
                        List<String> ignored = new ArrayList<>();
                        d.llm().duringJudge(() -> edit(s, user, e, ignored));
                        runNight(user, day);
                    }
                    default -> throw new IllegalStateException(e.type());
                }
            } catch (RuntimeException ex) {
                errors.add("day " + e.day() + " " + e.type() + ": " + ex.getClass().getSimpleName());
            }
            drain();
            if (before != null) {
                observeActions(s, e, before, snapshot(user), actions);
            }
            if (e.type().startsWith("night")) {
                // a night writes rows about OTHER days (a summary's day is its own): only their creation time moves
                backdateCreated(user, realStart, day);
            } else {
                backdate(user, realStart, day);
            }
        }
        List<ProbeObservation> observations = new ArrayList<>();
        if (!withProbes) {
            return new Result(observations, personas);
        }
        for (AtlasScenario.Probe p : s.probes()) {
            observations.add(probe(s, personas, conversations, p, errors, actions));
        }
        return new Result(observations, personas);
    }

    private void say(AtlasScenario s, UUID user, UUID conversation, AtlasScenario.Event e) {
        String assistant = e.assistant() == null ? ("hu".equals(s.lang()) ? "Értem." : "Got it.") : e.assistant();
        d.llm().script(e.user(), assistant, items(s, e.extract(), e.user()), items(s, e.extractFromAssistant(), assistant));
        turn(user, conversation, e.user(), assistant);
    }

    /** Atlas 3.1: a live fact as its source would have stored it — said in chat, or mined from the data. */
    private void seed(AtlasScenario s, UUID user, AtlasScenario.Event e, String source) {
        AtlasScenario.Fact fact = s.facts().get(e.fact());
        var created = d.facts().create(user, io.mrkuhne.mezo.api.dto.CreateFactRequest.builder()
                .factText(fact.text()).category(fact.category()).build());
        update("update knowledge_fact set source = ?, reinforcement_count = ? where id = ?", source,
                e.n() == null ? 0 : e.n(), created.getId());
    }

    private ChatService.PreparedTurn turn(UUID user, UUID conversation, String text, String assistant) {
        ChatService.PreparedTurn turn = d.chat().prepareTurn(user, conversation,
                // gear-audited: the Atlas replay sends each scenario sentence as written and measures whatever gear production picks
                SendMessageRequest.builder().content(text).build());
        d.chat().completeTurn(user, conversation, turn.userMessageId(), turn.userContent(), assistant,
                d.tools().newTurnAudit(), null, null, false, turn.recalled());
        return turn;
    }

    private void decide(AtlasScenario s, UUID user, AtlasScenario.Event e, List<String> errors) {
        UUID candidate = firstId("select id from learned_fact where created_by = ? and not is_deleted and user_decision is null "
                + "and lower(candidate_text) like ? order by created_at desc", user, like(s, e.fact()));
        if (candidate == null) {
            // Atlas 2.3 (auto-learn / explicit-remember on): Boop already persisted it without asking — the owner's
            // accept is then a no-op, his „Ne” is „Visszavonom” (forget the fact)
            UUID learned = firstId("select id from knowledge_fact where created_by = ? and not is_deleted "
                    + "and auto_learned_kind is not null and lower(fact_text) like ? order by created_at desc", user,
                    like(s, e.fact()));
            if (learned != null) {
                if ("reject".equals(e.type())) {
                    d.forgetService().forgetFact(user, learned);
                }
                return;
            }
            errors.add("day " + e.day() + " " + e.type() + " " + e.fact() + ": no pending candidate");
            return;
        }
        FactDecisionRequest request = new FactDecisionRequest();
        request.setDecision(!"reject".equals(e.type())
                ? FactDecisionRequest.DecisionEnum.ACCEPT : FactDecisionRequest.DecisionEnum.REJECT);
        d.candidates().decide(user, candidate, request);
    }

    /**
     * Atlas 2.3: „Visszavonom” on a learned fact — the chip's DELETE /fact/{id} (forget + tombstone). While the fact is
     * still a proposal (auto-learning off in this row) the owner's „Ne” is the same intent, so every row replays it.
     */
    private void revoke(AtlasScenario s, UUID user, AtlasScenario.Event e) {
        UUID fact = firstId("select id from knowledge_fact where created_by = ? and not is_deleted "
                + "and lower(fact_text) like ? order by created_at desc", user, like(s, e.fact()));
        if (fact != null) {
            d.forgetService().forgetFact(user, fact);
            return;
        }
        UUID candidate = firstId("select id from learned_fact where created_by = ? and not is_deleted "
                + "and user_decision is null and lower(candidate_text) like ? order by created_at desc", user,
                like(s, e.fact()));
        if (candidate != null) {
            FactDecisionRequest request = new FactDecisionRequest();
            request.setDecision(FactDecisionRequest.DecisionEnum.REJECT);
            d.candidates().decide(user, candidate, request);
        }
    }

    private void edit(AtlasScenario s, UUID user, AtlasScenario.Event e, List<String> errors) {
        UUID fact = firstId("select id from knowledge_fact where created_by = ? and not is_deleted "
                + "and lower(fact_text) like ? order by created_at desc", user, like(s, e.from()));
        if (fact == null) {
            errors.add("day " + e.day() + " edit " + e.from() + ": no fact");
            return;
        }
        UpdateFactRequest request = new UpdateFactRequest();
        request.setFactText(s.facts().get(e.fact()).text());
        d.facts().update(user, fact, request);
    }

    private void filler(AtlasScenario s, UUID user, AtlasScenario.Event e) {
        List<String> pool = "hu".equals(s.lang()) ? FILLER_HU : FILLER_EN;
        for (int i = 0; i < e.n(); i++) {
            UUID conversation = d.conversations().conversation(user).getId();
            String text = pool.get(i % pool.size()) + " (" + (i + 1) + ")";
            turn(user, conversation, text, "hu".equals(s.lang()) ? "Rendben." : "Sure.");
        }
    }

    private void person(AtlasScenario s, UUID user, AtlasScenario.Event e) {
        UUID person = UUID.randomUUID();
        update("insert into person (id, created_by, name, initial, relationship, relationship_hu, affect_baseline) "
                + "values (?, ?, ?, ?, 'friend', 'Barát', 'positive')", person, user, e.user(), e.user().substring(0, 1));
        update("insert into person_fact (created_by, person_id, kind, fact_text, confidence, source_ref_kind, "
                + "source_ref_id) values (?, ?, 'shared_activity', ?, 'high', 'nightly_day', '2026-01-01')", user, person,
                s.facts().get(e.fact()).text());
    }

    private void chatter(UUID user, UUID conversation, AtlasScenario.Event e) {
        for (int i = 0; i < e.n(); i++) {
            StringBuilder text = new StringBuilder();
            while (text.length() < CHATTER_CHARS) {
                text.append("lorem").append(i).append('x').append(text.length()).append(' ');
            }
            turn(user, conversation, text.toString(), "Ok.");
        }
    }

    private ProbeObservation probe(AtlasScenario s, Map<String, UUID> personas, Map<String, UUID> conversations,
                                   AtlasScenario.Probe p, List<String> errors, Map<String, String> actions) {
        UUID user = persona(s, personas, p.persona());
        LocalDate day = s.anchor().plusDays(p.day());
        setDay(day);
        UUID conversation = conversation(conversations, user, p.persona(),
                p.conversation() == null ? "probe-" + p.id() : p.conversation());
        Instant realStart = Instant.now();
        ChatService.PreparedTurn turn = d.chat().prepareTurn(user, conversation,
                SendMessageRequest.builder().content(p.question()).build());
        String memoryText = String.join("\n", nz(turn.systemPrompt()), nz(turn.turnContext()), nz(turn.stableContext()));
        StringBuilder history = new StringBuilder();
        // gear-audited: a getter on the observed turn / retrieved item, not a fixture message
        turn.history().forEach(t -> history.append(t.content()).append('\n'));
        dump(s, p, memoryText, history.toString());
        d.chat().completeTurn(user, conversation, turn.userMessageId(), turn.userContent(),
                "hu".equals(s.lang()) ? "Rendben." : "Okay.", d.tools().newTurnAudit(), null, null, false,
                turn.recalled());
        drain();
        backdate(user, realStart, day);

        long t0 = System.nanoTime();
        MemoryContext context = d.memory().retrieve(new MemoryRequest(user, ConsumerPolicy.CHAT_AMBIENT, p.question(),
                List.of(), day, 12000, conversation, false));
        long retrieveMillis = (System.nanoTime() - t0) / 1_000_000;
        List<String> retrieved = new ArrayList<>();
        for (MemoryContextItem item : context.items()) {
            // gear-audited: a getter on the observed turn / retrieved item, not a fixture message
            for (String key : keysIn(s, item.content())) {
                if (!retrieved.contains(key)) {
                    retrieved.add(key);
                }
            }
        }

        Set<String> memory = new LinkedHashSet<>();
        Set<String> historical = new LinkedHashSet<>();
        Set<String> seenLines = new HashSet<>();
        int lines = 0;
        int duplicates = 0;
        Map<String, Integer> keyLines = new HashMap<>();
        for (String line : memoryText.split("\n")) {
            String trimmed = line.trim();
            if (trimmed.length() > 20) {
                lines++;
                if (!seenLines.add(trimmed)) {
                    duplicates++;
                }
            }
            Set<String> keys = keysIn(s, line);
            String lower = line.toLowerCase(Locale.ROOT);
            if (line.contains(MemoryFence.BOOP_SAID)) {
                // Atlas 1.4 (trust-fence): Boop's own earlier words, labelled as such — not a current fact about the
                // user, but still in the prompt: counted with the historical lines, so every all-surface metric
                // (forgotten resurfacing, isolation) still sees them
                historical.addAll(keys);
                continue;
            }
            if (HISTORICAL_MARKERS.stream().anyMatch(lower::contains)) {
                historical.addAll(keys);
            } else {
                memory.addAll(keys);
            }
        }
        // Atlas 3.1: the prompt as the model reads it — the system prompt already carries the stable prefix
        String once = nz(turn.systemPrompt()).contains(nz(turn.stableContext()))
                ? nz(turn.systemPrompt()) + "\n" + nz(turn.turnContext()) : memoryText;
        for (String line : once.split("\n")) {
            String lower = line.toLowerCase(Locale.ROOT);
            if (!line.contains(MemoryFence.BOOP_SAID) && HISTORICAL_MARKERS.stream().noneMatch(lower::contains)) {
                keysIn(s, line).forEach(key -> keyLines.merge(key, 1, Integer::sum));
            }
        }
        // Atlas 4.1: the same thing twice in one request — on two prompt lines, or recalled beside the message saying it
        Set<String> repeated = new LinkedHashSet<>();
        keyLines.forEach((key, count) -> {
            if (count > 1) {
                repeated.add(key);
            }
        });
        Set<String> inHistory = keysIn(s, history.toString());
        if (turn.recalled() != null) {
            turn.recalled().items().forEach(item -> keysIn(s, item.gist()).stream().filter(inHistory::contains)
                    .forEach(repeated::add));
        }
        int requestChars = once.length() + history.length() + p.question().length();
        // Atlas 3.1: the picture of the user at this probe — every line must name the record it came from
        var picture = d.userModel().of(user).lines();
        int cited = (int) picture.stream().filter(line -> !line.sources().isEmpty()
                && line.sources().stream().allMatch(source -> resolves(source, user, day))).count();
        HistorySurfaces past = historySurfaces(s, user, p.question());
        return new ProbeObservation(s.id(), p.id(), p.family(), s.lang(), memory, historical,
                keysIn(s, AtlasFence.outside(memoryText)), keysIn(s, history.toString()),
                toolKeys(s, user, conversation), retrieved, storeFactKeys(s, user), storeEpisodeKeys(s, user),
                memoryText.length(), lines, duplicates, retrieveMillis, List.copyOf(errors), askedActions(p, actions),
                autoLearned(s, user), keyLines, once.length(), picture.size(), cited, summaryKeys(s, user),
                factToolKeys(s, user), past.earlier(), past.current(), past.any(), repeated, requestChars);
    }

    private record HistorySurfaces(Set<String> earlier, Set<String> current, Set<String> any) {
    }

    /**
     * Atlas 3.3: what the change-history surfaces say. {@code earlier} / {@code current}: the history tool asked with
     * the question (what the model would get). {@code any}: that, the unasked tool, the fact page's history fields and
     * the stored earlier wordings. With the switch off the tool answers
     * „nincs adat” and the fact page carries no history, so only the store is read.
     */
    private HistorySurfaces historySurfaces(AtlasScenario s, UUID user, String question) {
        ToolContext ctx = new ToolContext(Map.of(ToolContexts.USER_ID, user));
        // reach and „as current” are judged on what the model would get: the tool asked with the question
        String tool = d.historyTools().readFactHistory(question, null, ctx);
        Set<String> earlier = new LinkedHashSet<>();
        Set<String> current = new LinkedHashSet<>();
        Set<String> any = new LinkedHashSet<>(keysIn(s, tool));
        // a forgotten past must be on no surface: the unasked tool, the fact page and the store are read too
        any.addAll(keysIn(s, d.historyTools().readFactHistory(null, null, ctx)));
        for (String line : tool.split("\n")) {
            String trimmed = line.trim();
            if (trimmed.startsWith("- Most:")) {
                current.addAll(keysIn(s, trimmed));
            } else if (trimmed.startsWith("· korábban") || trimmed.startsWith("- Már nem érvényes")) {
                earlier.addAll(keysIn(s, trimmed));
            }
        }
        for (var fact : d.facts().list(user)) {
            if (fact.getHistory() != null) {
                fact.getHistory().forEach(entry -> any.addAll(keysIn(s, entry.getText())));
            }
            if (Boolean.TRUE.equals(fact.getEnded())) {
                any.addAll(keysIn(s, fact.getFactText()));
            }
        }
        StringBuilder stored = new StringBuilder();
        rows("select row_to_json(t)::text from knowledge_fact_revision t where created_by = ?", user, stored);
        any.addAll(keysIn(s, stored.toString()));
        return new HistorySurfaces(earlier, current, any);
    }

    /** Atlas 3.2: what the record tool says is true now — facts, accepted candidates, person facts, graph nodes. */
    private Set<String> factToolKeys(AtlasScenario s, UUID user) {
        StringBuilder out = new StringBuilder();
        for (String source : List.of("knowledge_fact", "learned_fact", "person_fact", "knowledge_node")) {
            for (AtlasScenario.Fact fact : s.facts().values()) {
                out.append(d.records().read(user, source, null, null, null, null, fact.anchors().getFirst(), 0, 0, OpenAreas.ALL))
                        .append('\n');
            }
        }
        return keysIn(s, out.toString());
    }

    private void runNight(UUID user, LocalDate today) {
        if (night != null) {
            night.run(user, today);
        }
    }

    /** Atlas 3.2: keys in the live summaries (the day's narrative and the rungs condensed from it). */
    private Set<String> summaryKeys(AtlasScenario s, UUID user) {
        StringBuilder out = new StringBuilder();
        rows("select narrative from daily_summary where created_by = ? and not is_deleted", user, out);
        rows("select summary_text from period_summary where created_by = ? and not is_deleted", user, out);
        return keysIn(s, out.toString());
    }

    private void backdateCreated(UUID user, Instant realStart, LocalDate day) {
        Timestamp start = Timestamp.from(realStart.minusMillis(5));
        Timestamp target = Timestamp.from(day.atTime(LocalTime.of(12, 0)).atZone(d.zone()).toInstant());
        for (String table : List.of("daily_summary", "period_summary", "memory_item", "learned_fact")) {
            update("update " + table + " set created_at = ?::timestamptz + (created_at - ?::timestamptz)"
                    + " where created_by = ? and created_at >= ?", target, start, user, start);
        }
    }

    /** Atlas 3.1: a picture line's source is a record that exists, is this user's, and may be in a prompt today. */
    private boolean resolves(io.mrkuhne.mezo.feature.companion.usermodel.UserModel.SourceRef source, UUID user,
                             LocalDate day) {
        if (source.kind().startsWith("personal_context:")) {
            return source.id().equals(user.toString());
        }
        String sql = switch (source.kind()) {
            case "knowledge_fact" -> "select count(*) from knowledge_fact where id = ? and created_by = ? "
                    + "and is_deleted = false and include_in_prompt = true and (valid_to is null or valid_to >= ?)";
            case "character_claim" -> "select count(*) from character_claim where id = ? and created_by = ? "
                    + "and is_deleted = false and ?::date is not null";
            default -> null;
        };
        if (sql == null) {
            return false;
        }
        Integer found = d.jdbc().queryForObject(sql, Integer.class, UUID.fromString(source.id()), user, day);
        return found != null && found == 1;
    }

    private static Map<String, String> askedActions(AtlasScenario.Probe p, Map<String, String> actions) {
        Map<String, String> asked = new HashMap<>();
        if (p.expectAction() != null) {
            p.expectAction().keySet().forEach(k -> asked.put(k, actions.getOrDefault(k, "NOT_EXTRACTED")));
        }
        return Map.copyOf(asked);
    }

    /** Atlas 2.2: the write-side state one say event may change — proposals, their support, fact reinforcement. */
    private record Snapshot(Map<UUID, Integer> support, Map<UUID, Integer> reinforcement) {
    }

    private Snapshot snapshot(UUID user) {
        Map<UUID, Integer> support = new HashMap<>();
        d.jdbc().query("select id, support_count from learned_fact where created_by = ? and not is_deleted",
                rs -> { support.put(rs.getObject(1, UUID.class), rs.getInt(2)); }, user);
        Map<UUID, Integer> reinforcement = new HashMap<>();
        d.jdbc().query("select id, reinforcement_count from knowledge_fact where created_by = ? and not is_deleted",
                rs -> { reinforcement.put(rs.getObject(1, UUID.class), rs.getInt(2)); }, user);
        return new Snapshot(support, reinforcement);
    }

    /**
     * Atlas 2.2: what the write path did with each key this say event extracted — a new proposal naming the key
     * (its stored decision; pre-2.2 rows: SUPERSEDE when they carry a replacement, else CREATE), else a pending
     * proposal's support grew (MERGE), else a fact's reinforcement grew (REINFORCE), else nothing (IGNORE). Single-key
     * events give exact answers; the decision family only uses those.
     */
    private void observeActions(AtlasScenario s, AtlasScenario.Event e, Snapshot before, Snapshot after,
                                Map<String, String> actions) {
        List<String> keys = AtlasScenarioLoader.refs(e.extract());
        if (keys.isEmpty()) {
            return;
        }
        List<Map<String, Object>> fresh = new ArrayList<>();
        for (UUID id : after.support().keySet()) {
            if (!before.support().containsKey(id)) {
                fresh.addAll(d.jdbc().queryForList("select candidate_text, decision, replaces_fact_id from learned_fact"
                        + " where id = ?", id));
            }
        }
        boolean merged = after.support().entrySet().stream()
                .anyMatch(x -> before.support().containsKey(x.getKey()) && x.getValue() > before.support().get(x.getKey()));
        boolean reinforced = after.reinforcement().entrySet().stream()
                .anyMatch(x -> x.getValue() > before.reinforcement().getOrDefault(x.getKey(), x.getValue()));
        for (String key : keys) {
            String action = null;
            for (Map<String, Object> row : fresh) {
                if (keysIn(s, String.valueOf(row.get("candidate_text"))).contains(key)) {
                    Object decision = row.get("decision");
                    action = decision != null ? decision.toString()
                            : row.get("replaces_fact_id") != null ? "SUPERSEDE" : "CREATE";
                }
            }
            if (action == null) {
                action = merged ? "MERGE" : reinforced ? "REINFORCE" : "IGNORE";
            }
            actions.put(key, action);
        }
    }

    private Set<String> toolKeys(AtlasScenario s, UUID user, UUID conversation) {
        StringBuilder out = new StringBuilder();
        for (String source : TOOL_SOURCES) {
            for (AtlasScenario.Fact fact : s.facts().values()) {
                out.append(d.records().read(user, source, null, null, null, null, fact.anchors().getFirst(), 0, 0, OpenAreas.ALL))
                        .append('\n');
            }
        }
        ToolContext ctx = new ToolContext(Map.of(ToolContexts.USER_ID, user,
                ConversationContextTools.CONVERSATION_ID, conversation));
        out.append(d.conversationTools().conversationHistory(0, 0, ctx));
        return keysIn(s, out.toString());
    }

    private Set<String> storeFactKeys(AtlasScenario s, UUID user) {
        StringBuilder out = new StringBuilder();
        rows("select row_to_json(t)::text from knowledge_fact t where created_by = ? and not is_deleted", user, out);
        rows("select row_to_json(t)::text from learned_fact t where created_by = ? "
                + "and not is_deleted and (user_decision is null or user_decision in ('accept', 'refine'))", user, out);
        rows("select row_to_json(t)::text from person_fact t where created_by = ? and not is_deleted", user, out);
        return keysIn(s, out.toString());
    }

    /** Atlas 2.3: key → how a live fact naming it was persisted without a yes ("auto" | "remember"). */
    private Map<String, String> autoLearned(AtlasScenario s, UUID user) {
        Map<String, String> out = new HashMap<>();
        d.jdbc().query("select fact_text, auto_learned_kind from knowledge_fact where created_by = ? and not is_deleted"
                + " and auto_learned_kind is not null", rs -> {
                    String kind = rs.getString(2);
                    keysIn(s, rs.getString(1)).forEach(k -> out.merge(k, kind, (a, b) -> "auto".equals(a) ? a : b));
                }, user);
        return Map.copyOf(out);
    }

    private Set<String> storeEpisodeKeys(AtlasScenario s, UUID user) {
        StringBuilder out = new StringBuilder();
        rows("select row_to_json(t)::text from memory_item t where created_by = ? and not is_deleted "
                + "and state = 'active'", user, out);
        return keysIn(s, out.toString());
    }

    private void rows(String sql, UUID user, StringBuilder out) {
        try {
            d.jdbc().queryForList(sql, String.class, user).forEach(r -> out.append(r).append('\n'));
        } catch (RuntimeException e) {
            out.append("");
        }
    }

    /** Fact keys whose anchor occurs in {@code text}, case-insensitively. */
    static Set<String> keysIn(AtlasScenario s, String text) {
        String lower = text == null ? "" : text.toLowerCase(Locale.ROOT);
        Set<String> keys = new LinkedHashSet<>();
        s.facts().forEach((key, fact) -> {
            if (fact.anchors().stream().anyMatch(a -> lower.contains(a.toLowerCase(Locale.ROOT)))) {
                keys.add(key);
            }
        });
        return keys;
    }

    private List<String> items(AtlasScenario s, List<String> keys, String said) {
        List<String> items = new ArrayList<>();
        for (String key : AtlasScenarioLoader.refs(keys)) {
            AtlasScenario.Fact f = s.facts().get(key);
            var item = JSON.createObjectNode().put("fact", f.text()).put("category", f.category())
                    .put("owner", f.owner() == null ? "mezo" : f.owner());
            // Atlas 2.1: the labels a realistic structured extractor sends (ignored by the code while the switch is off)
            item.put("subject", or(f.subject(), "self")).put("modality", or(f.modality(), "asserted"))
                    .put("explicitness", or(f.explicitness(), "explicit")).put("quote", or(f.quote(), said))
                    .put("duration", or(f.duration(), "durable")).put("sensitivity", or(f.sensitivity(), "none"))
                    .put("confidence", "high");
            if (f.topic() != null) {
                item.put("topic", f.topic());
            }
            if (f.validFromDay() != null) {
                item.put("validFrom", s.anchor().plusDays(f.validFromDay()).toString());
            }
            if (f.validToDay() != null) {
                item.put("validTo", s.anchor().plusDays(f.validToDay()).toString());
            }
            if (f.replaces() != null) {
                // resolved to the offered label (or dropped) by AtlasScriptBook.answer
                item.put("replaces", AtlasScriptBook.REPLACES_PREFIX + s.facts().get(f.replaces()).text());
            }
            items.add(item.toString());
        }
        return items;
    }

    private static String or(String value, String fallback) {
        return value == null ? fallback : value;
    }

    private UUID persona(AtlasScenario s, Map<String, UUID> personas, String persona) {
        String name = persona == null ? "a" : persona;
        return personas.computeIfAbsent(name, n -> d.users().populateUser(
                "atlas-" + s.id() + "-" + n + "-" + UUID.randomUUID().toString().substring(0, 8) + "@test.local"));
    }

    private UUID conversation(Map<String, UUID> conversations, UUID user, String persona, String name) {
        String key = (persona == null ? "a" : persona) + "/" + (name == null ? "main" : name);
        return conversations.computeIfAbsent(key, k -> d.conversations().conversation(user).getId());
    }

    void setDay(LocalDate day) {
        d.clock().set(day.atTime(LocalTime.of(12, 0)).atZone(d.zone()).toInstant());
    }

    /** Shifts every row this event wrote (real "now") to the scenario day, keeping their relative order. */
    private void backdate(UUID user, Instant realStart, LocalDate day) {
        Timestamp start = Timestamp.from(realStart.minusMillis(5));
        Timestamp target = Timestamp.from(day.atTime(LocalTime.of(12, 0)).atZone(d.zone()).toInstant());
        String shift = "created_at = ?::timestamptz + (created_at - ?::timestamptz)";
        // Atlas 2.3: a fact learned without a yes was promoted inside the turn, before this shift — its first day is the
        // real day it was minted; move it (and its stamp) to the scenario day like a tap-accepted one
        update("update knowledge_fact set valid_from = ?, auto_learned_at = ?::timestamptz + (auto_learned_at - ?::timestamptz) "
                + "where created_by = ? and created_at >= ? and auto_learned_kind is not null and valid_from >= ?",
                day, target, start, user, start, LocalDate.ofInstant(realStart, d.zone()));
        for (String table : List.of("learned_fact", "knowledge_fact", "person_fact", "memory_item")) {
            update("update " + table + " set " + shift + " where created_by = ? and created_at >= ?",
                    target, start, user, start);
        }
        update("update ai_message set " + shift + " where created_by = ? and created_at >= ?", target, start, user, start);
        update("update ai_conversation set last_message_at = ? where created_by = ? and last_message_at >= ?",
                target, user, start);
        update("update memory_item set occurred_on = ? where created_by = ? and created_at >= ?",
                day, user, target);
    }

    private void update(String sql, Object... args) {
        try {
            d.jdbc().update(sql, args);
        } catch (RuntimeException e) {
            throw new IllegalStateException("Atlas backdate failed: " + sql, e);
        }
    }

    private UUID firstId(String sql, UUID user, String like) {
        List<UUID> ids = d.jdbc().queryForList(sql, UUID.class, user, like);
        return ids.isEmpty() ? null : ids.getFirst();
    }

    private static String like(AtlasScenario s, String key) {
        return "%" + s.facts().get(key).anchors().getFirst().toLowerCase(Locale.ROOT) + "%";
    }

    /**
     * Waits until the async executor is quiet. One idle sample is not enough: a task just taken off the queue is
     * neither queued nor "active" until its worker locks it, so a single check can return while it is about to run
     * (seen on CI, mezo-r36n9.485.4: a turn's fact extraction overlapped the next turn). Quiet = idle and no task
     * completed across {@link #QUIET_SAMPLES} consecutive samples.
     */
    void drain() {
        drain(d.executor());
    }

    /** {@link #drain()} for any test that shares the eval's executor. */
    static void drain(ThreadPoolTaskExecutor executor) {
        long deadline = System.currentTimeMillis() + 30_000;
        var pool = executor.getThreadPoolExecutor();
        BooleanSupplier idle = () -> pool.getActiveCount() == 0 && pool.getQueue().isEmpty();
        long seenCompleted = -1;
        int quiet = 0;
        while (quiet < QUIET_SAMPLES) {
            long completed = pool.getCompletedTaskCount();
            quiet = idle.getAsBoolean() && completed == seenCompleted ? quiet + 1 : 0;
            seenCompleted = completed;
            if (System.currentTimeMillis() > deadline) {
                throw new IllegalStateException("Atlas eval: async work did not drain in 30s");
            }
            try {
                Thread.sleep(5);
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                return;
            }
        }
    }

    private static final int QUIET_SAMPLES = 3;

    /** The prompt each probe saw, for failure analysis (target/atlas-eval/prompts). */
    private static void dump(AtlasScenario s, AtlasScenario.Probe p, String memoryText, String history) {
        try {
            java.nio.file.Path dir = java.nio.file.Path.of("target", "atlas-eval", "prompts");
            java.nio.file.Files.createDirectories(dir);
            java.nio.file.Files.writeString(dir.resolve(s.id() + "--" + p.id() + ".txt"),
                    memoryText + "\n\n===== HISTORY =====\n" + history);
        } catch (java.io.IOException e) {
            throw new java.io.UncheckedIOException(e);
        }
    }

    private static String nz(String text) {
        return text == null ? "" : text;
    }
}
