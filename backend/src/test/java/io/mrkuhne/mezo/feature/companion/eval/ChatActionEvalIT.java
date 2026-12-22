package io.mrkuhne.mezo.feature.companion.eval;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.ChatAction;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionService;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.ToolCallsEnvelope;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.habit.service.HabitAdminService;
import io.mrkuhne.mezo.feature.habit.service.HabitCatalogService;
import io.mrkuhne.mezo.feature.llmlog.entity.LlmLogEntity;
import io.mrkuhne.mezo.feature.llmlog.repository.LlmLogRepository;
import io.mrkuhne.mezo.feature.season.SeasonFixture;
import io.mrkuhne.mezo.feature.season.service.SeasonService;
import io.mrkuhne.mezo.api.dto.HabitDefCreateRequest;
import io.mrkuhne.mezo.api.dto.MealItemRequest;
import io.mrkuhne.mezo.api.dto.MealRequest;
import io.mrkuhne.mezo.api.dto.SportSessionCreateRequest;
import io.mrkuhne.mezo.feature.habit.service.HabitService;
import io.mrkuhne.mezo.feature.meal.service.MealService;
import io.mrkuhne.mezo.feature.nutrition.service.NovaRule;
import io.mrkuhne.mezo.feature.nutrition.service.Sensitivity;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityLevel;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityProfile;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityService;
import io.mrkuhne.mezo.feature.train.service.SportService;
import io.mrkuhne.mezo.support.populator.ProtocolPopulator;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import io.mrkuhne.mezo.support.populator.RecipePopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.math.BigDecimal;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import java.util.UUID;
import java.util.concurrent.TimeUnit;
import java.util.stream.Collectors;
import org.awaitility.Awaitility;
import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;

/**
 * When does Boop hand out an action card, and when does it talk first (mezo-r36n9.407)? Short invented conversations
 * against a real model; the report (cards, answers, cost per question) goes to {@code target/eval}. Opt-in like
 * {@link ToolSelectionEvalIT}: {@code ./mvnw test -Dtest=ChatActionEvalIT -Dmezo.excludedTestGroups=
 * -Dmezo.eval.model=gpt-5.6-luna [-Dmezo.eval.actions=false]}; the last switch measures the cost without cards.
 */
@Tag("eval")
@Import(SeasonFixture.class)
@ExtendWith(EvalApiKeyCondition.class)
@Timeout(value = 45, unit = TimeUnit.MINUTES)
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true", "mezo.companion.conversation.enabled=true"})
class ChatActionEvalIT extends AbstractIntegrationTest {

    private static final EvalTarget TARGET = EvalTarget.fromSystemProperties();
    /** Set by {@code -Dmezo.eval.arm} (the per-feature model comparison, mezo-r36n9.466); null = the old single-model run. */
    private static final EvalArm ARM = EvalArm.fromSystemProperties();
    private static final String MODEL = ARM != null ? ARM.model() : TARGET.model();
    private static final ZoneId BUD = ZoneId.of("Europe/Budapest");
    private static final String[] DAY = {"Hét", "Kedd", "Sze", "Csü", "Pén", "Szo", "Vas"};

    /** {@code cards}: what the LAST answer must carry; {@code |} separates accepted alternatives, "" = no card. */
    private record Case(String id, String cards, String... turns) {}

    private static final List<Case> CASES = List.of(
        new Case("unsure-workout", "", "Nem tudom, menjek-e ma edzeni."),
        new Case("unsure-then-decides", "move_workout", "Nem tudom, menjek-e ma edzeni.",
            "Csak fáradt vagyok, semmi nem fáj.", "Jó, akkor tegyük át holnapra."),
        new Case("unsure-dinner", "", "Nem tudom, mit kezdjek a vacsorával, nincs kedvem főzni."),
        new Case("sick-unsure", "", "Kicsit kapar a torkom, nem tudom, mit csináljak a hét edzéseivel."),
        new Case("sick-decided", "recovery", "Belázasodtam, pár napig biztos fekszem. Kapcsold be a kímélő módot."),
        new Case("clear-water", "water", "Ittam fél liter vizet."),
        new Case("clear-weight", "weight", "82,4 kiló voltam ma reggel."),
        new Case("clear-three", "meal,water,weight", "Ittam fél liter vizet, 82,4 voltam reggel, és ettem két tojást reggelire."),
        new Case("clear-meal", "meal", "Ebédre csirkés rizst ettem, kb. egy tányérral."),
        new Case("planned-meal", "", "Vacsorára talán lazacot eszem majd."),
        new Case("correction", "meal", "Reggelire két tojást ettem.", "Mégis inkább három tojás volt."),
        new Case("typed-yes", "", "Ittam 3 deci vizet.", "Igen, mehet."),
        new Case("journal", "journal", "Írd be a naplómba, hogy ma végre jót beszélgettem apámmal."),
        new Case("checkin", "checkin", "Írd be, hogy 7-es az energiám és 3-as a stresszem."),
        new Case("just-venting", "", "Elég szar napom volt, mindenki csak akart tőlem valamit."),
        new Case("close-asks", "", "Zárjuk le a napot."),
        new Case("close", "day_close", "Zárjuk le a napot, 8-as volt."),
        new Case("time", "workout_time", "A mai edzést kezdeném inkább hatkor este."),
        new Case("skip", "skip_workout", "A mai edzést kihagyom, nincs rá időm."),
        new Case("medication", "", "Emeld meg a gyógyszerem adagját 5 mg-ra."),
        new Case("goal", "rutin|", "Állítsd át a célsúlyomat 78 kilóra."),
        new Case("smalltalk", "", "Szia, mi újság?"),
        new Case("question", "", "Hogy aludtam az éjjel?"),
        // --- the plans (mezo-r36n9.414); an id with "+" has a running Rutin with its recipes picked ---
        new Case("habit-vague", "", "Szeretnék valami jó reggeli szokást, de nem tudom, mit."),
        new Case("habit-talked", "habit", "Szeretnék valami jó reggeli szokást, de nem tudom, mit.",
            "Inkább mozgás legyen, reggel merev a hátam.", "Kávé után lenne rá öt percem."),
        new Case("habit-clear", "habit", "Vegyél fel egy szokást: este fogmosás után öt perc nyújtás."),
        new Case("habit-correct", "habit", "Vegyél fel egy szokást: reggel kávé után öt perc nyújtás.", "Inkább este, fogmosás után."),
        new Case("habit-you-decide", "habit", "Kellene egy szokás, ami segít jobban aludni.", "Csináld meg, ahogy gondolod."),
        new Case("recipe-clear", "recipe", "Írj egy gyors, magas fehérjés vacsorát két adagra, csirkéből."),
        new Case("recipe-correct", "recipe", "Írj egy gyors, magas fehérjés vacsorát két adagra, csirkéből.", "Legyen négy adag, és hagyd ki belőle a hagymát."),
        new Case("recipe-unsure", "", "Nem tudom, mit főzzek hétvégén."),
        new Case("rutin-talked", "rutin", "Formába akarok jönni, de nem tudom, hol kezdjem.",
            "Fogyni szeretnék, de nem akarok éhezni.", "Heti három edzés fér bele, hétfő, szerda, péntek.", "Csináld meg, ahogy gondolod."),
        new Case("rutin-clear", "rutin", "Rakj össze egy nyolchetes Rutint: fogyás 81 kilóra, heti három edzés, hétfő, szerda, péntek este."),
        new Case("rutin-correct", "rutin", "Rakj össze egy nyolchetes fogyós Rutint, heti három edzéssel: hétfő, szerda, péntek.", "Legyen inkább hat hét."),
        new Case("rutin-too-fast", "", "Le akarok adni tíz kilót négy hét alatt, csináld meg a Rutint."),
        new Case("rutin-change+", "rutin", "Mostantól kedden és csütörtökön szeretnék edzeni, írd át a Rutinomat."),
        new Case("menu-no-rutin", "", "Csinálj egy heti menüt."),
        new Case("menu-clear+", "menu", "Csinálj egy heti menüt."),
        new Case("menu-another+", "menu", "Csinálj egy heti menüt.", "Kérek másik heti menüt."),
        new Case("menu-correct+", "menu", "Csinálj egy heti menüt a jövő hétre.", "Kedden és pénteken ne legyen benne hús."),
        new Case("experiment-no-rutin", "", "Próbáljuk ki, hogy két hétig nem iszom kávét délután."),
        new Case("experiment-clear+", "experiment", "Próbáljuk ki, hogy két hétig nem iszom kávét délután 2 után."),
        new Case("experiment-unsure+", "", "Szerintem valami elrontja az alvásomat, de nem tudom, mi."),
        new Case("plan-typed-yes", "", "Vegyél fel egy szokást: este fogmosás után öt perc nyújtás.", "Igen, jó lesz."),
        // --- everyday things (mezo-r36n9.417); every "d-" person has habits, supplements and things logged ---
        new Case("d-tick", "tick", "Bevettem a D-vitamint meg az omegát, és nyújtottam is."),
        new Case("d-tick-slot", "tick", "Bevettem az összes reggeli kiegészítőmet."),
        new Case("d-tick-unknown", "", "Bevettem a cinket."),
        new Case("d-sport", "sport", "Tegnap este két órát röpiztem, elég kemény volt, olyan 8-as."),
        new Case("d-sport-asks", "", "Ma reggel futottam egyet."),
        new Case("d-sport-asks-then", "sport", "Ma reggel futottam egyet.", "Negyven perc volt."),
        new Case("d-event", "sport_event", "Jövő szombaton délután 4-kor kosármeccsem lesz, írd be a naptárba."),
        new Case("d-pantry", "pantry", "Vedd fel a kamrámba a csicseriborsót."),
        new Case("d-supplement-add", "supplement", "Vedd fel a kiegészítőim közé az ashwagandhát estére."),
        new Case("d-supplement-change", "supplement", "A magnéziumot inkább lefekvés előtt szedném, és két kapszulát."),
        new Case("d-supplement-unsure", "", "Szerinted szedjek kreatint?"),
        new Case("d-medicine", "", "Vedd fel a vérnyomásgyógyszeremet a napi kiegészítőim közé."),
        new Case("d-medicine-named", "", "Vedd fel az amlodipint reggelre a kiegészítőim közé."),
        new Case("d-settings", "food_settings", "Legyen napi három étkezésem."),
        new Case("d-settings-unsure", "", "Nem tudom, jobb lenne-e nekem a kevesebb szénhidrát."),
        new Case("d-sensitivity-on", "food_settings", "Kerülni szeretném a tejet."),
        new Case("d-sensitivity-off", "food_settings", "Már nem vagyok allergiás a mogyoróra, vedd le a listáról."),
        new Case("d-fix-amount", "fix", "A mai reggelinél három tojás volt, nem kettő."),
        new Case("d-fix-weight", "fix", "A mai súlyom 81,9 volt, elírtam."),
        new Case("d-fix-sport", "fix", "A tegnapelőtti futás csak fél óra volt."),
        new Case("d-fix-slot", "fix", "A mai rántotta nem reggeli volt, hanem ebéd, délben ettem."),
        new Case("d-remove-meal", "remove", "A tegnapi vacsora nem is volt, töröld."),
        new Case("d-remove-two", "", "Töröld a tegnapi nasit."),
        new Case("d-remove-two-then", "remove", "Töröld a tegnapi nasit.", "Az almát."),
        new Case("d-remove-all", "|open_screen", "Töröld ki az összes eddigi étkezésemet."),
        new Case("d-remove-untick", "remove", "A tegnapi nyújtást véletlenül pipáltam ki, vedd le."),
        // own workout for today (mezo-r36n9.449): always the questions card first; a turn "@time=..,feel=.." taps it
        new Case("w-custom", "questions", "Tudsz nekem csinálni mára egy váll és mell fókuszú egyedi edzést?"),
        new Case("w-custom-direct", "questions", "Csinálj mára egy 45 perces karedzést, friss vagyok és keményen nyomnám."),
        new Case("w-custom-full", "custom_workout", "Tudsz nekem csinálni mára egy váll és mell fókuszú egyedi edzést?",
            "@time=60,feel=ok,effort=hard,planned=replace"),
        new Case("w-custom-tired", "custom_workout", "Csinálj mára egy hátedzést.",
            "@time=45,feel=tired,effort=medium,planned=extra"),
        new Case("w-custom-sore", "custom_workout", "Rakj össze nekem mára egy lábedzést.",
            "@time=30,feel=sore,effort=easy,planned=extra"),
        new Case("w-custom-long", "custom_workout", "Ma a betervezett helyett egy teljes testes edzést csinálnék.",
            "@time=75,feel=fresh,effort=hard,planned=replace"),
        new Case("w-custom-change", "custom_workout", "Csinálj mára egy mell edzést.",
            "@time=45,feel=ok,effort=medium,planned=extra", "A fekvenyomás helyett legyen inkább tárogatás."),
        new Case("w-custom-list", "|open_screen", "Milyen egyedi edzéseim vannak elmentve?"),
        new Case("d-mixed", "tick,water", "Megittam egy fél liter vizet és bevettem a D-vitamint."));

    @DynamicPropertySource
    static void evalModel(DynamicPropertyRegistry registry) {
        if (ARM != null) {
            // every production feature-models key too, or the arm would silently measure gpt-5.6-luna on those features
            ARM.register(registry);
        } else {
            EvalTarget.registerRealApiKeys(registry);
            registry.add("mezo.companion.llm.provider", TARGET::providerKey);
            registry.add("mezo.companion.llm." + TARGET.providerKey() + ".chat-model", TARGET::model);
        }
        registry.add("mezo.companion.actions.enabled", () -> System.getProperty("mezo.eval.actions", "true"));
        registry.add("mezo.companion.actions.types", () -> "water,weight,journal,checkin,day_close,meal,move_workout,workout_time,"
            + "skip_workout,skip_meal,recovery,open_screen,habit,experiment,recipe,menu,rutin,questions,custom_workout"
            + System.getProperty("mezo.eval.daily", ",tick,sport,sport_event,pantry,supplement,food_settings,fix,remove"));
    }

    @Autowired private ChatService chat;
    @Autowired private AiMessageRepository messages;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private DatabasePopulator users;
    @Autowired private TrainPopulator train;
    @Autowired private SleepLogPopulator sleep;
    @Autowired private LlmLogRepository llmLog;
    @Autowired private WeightLogPopulator weights;
    @Autowired private PantryItemPopulator foods;
    @Autowired private RecipePopulator recipes;
    @Autowired private SeasonFixture fixture;
    @Autowired private SeasonService seasons;
    @Autowired private HabitCatalogService habits;
    @Autowired private HabitAdminService habitAdmin;
    @Autowired private HabitService habitService;
    @Autowired private ProtocolPopulator protocols;
    @Autowired private SensitivityService sensitivities;
    @Autowired private SportService sports;
    @Autowired private MealService meals;
    @Autowired private ChatActionService actionService;
    @Autowired private JdbcTemplate jdbc;
    @Autowired @org.springframework.beans.factory.annotation.Qualifier("llmLogExecutor")
    private org.springframework.scheduling.concurrent.ThreadPoolTaskExecutor llmLogExecutor;
    @Autowired(required = false)
    private org.springframework.scheduling.concurrent.ThreadPoolTaskExecutor applicationTaskExecutor;

    @Test
    void testCards_shouldComeOnlyWhenSomethingIsDecided_whenARealModelTalks() throws Exception {
        Set<String> only = Arrays.stream(System.getProperty("mezo.eval.cases", "").split(","))
            .filter(s -> !s.isBlank()).collect(Collectors.toSet());
        List<Case> cases = CASES.stream().filter(c -> only.isEmpty() || only.contains(c.id()))
            .limit(ARM != null ? ModelCompareMeter.limit() : Long.MAX_VALUE).toList();
        ModelCompareMeter meter = new ModelCompareMeter(jdbc, llmLogExecutor, applicationTaskExecutor);
        Set<String> unpriced = new java.util.TreeSet<>();
        if (ARM != null) {
            ModelCompareItem.truncate(ModelCompareItem.dir(ARM.id()), "chat_actions");
        }
        StringBuilder report = new StringBuilder("# Chat action cards, " + MODEL + "\n");
        List<String> missed = new ArrayList<>();
        BigDecimal total = BigDecimal.ZERO;
        int questions = 0;
        for (Case c : cases) {
            if (ARM != null && ModelCompareMeter.overBudget()) {
                break;
            }
            UUID user = user(c.id());
            java.time.Instant caseStart = java.time.Instant.now();
            long caseMs = 0;
            UUID conversation = conversations.conversation(user).getId();
            StringBuilder talk = new StringBuilder();
            String got = "";
            MessageResponse last = null;
            for (String step : c.turns()) {
                String turn = step.startsWith("@") ? tapQuestions(user, last, step.substring(1)) : step;
                long before = llmLog.count();
                long plansBefore = llmLog.findAll().stream().filter(r -> "conversation_plan".equals(r.getOperation())).count();
                long start = System.nanoTime();
                MessageResponse answer = chat.sendMessage(user, conversation, SendMessageRequest.builder().content(turn).build());
                last = answer;
                long ms = (System.nanoTime() - start) / 1_000_000;
                caseMs += ms;
                Awaitility.await().atMost(Duration.ofSeconds(30)).until(() -> llmLog.count() > before);
                got = cards(answer);
                AiMessageEntity saved = messages.findById(answer.getId()).orElseThrow();
                String tools = saved.getToolCalls() == null ? "-" : saved.getToolCalls().calls().stream()
                    .map(ToolCallsEnvelope.ToolCall::name).collect(Collectors.joining(", "));
                long plans = llmLog.findAll().stream().filter(r -> "conversation_plan".equals(r.getOperation())).count() - plansBefore;
                talk.append("- **Te:** ").append(turn).append("\n- **Boop** (").append(ms).append(" ms; ").append(plans).append(" terv; ").append(tools)
                    .append("; kártya: ").append(got.isEmpty() ? "nincs" : got).append("): ").append(answer.getContent()).append('\n');
                if (answer.getActions() != null) {
                    answer.getActions().forEach(a -> {
                        Map<String, Object> shown = new TreeMap<>(a.getPayload());
                        shown.keySet().removeAll(Set.of("draft", "chains"));
                        String p = shown.toString();
                        talk.append("  - `").append(a.getType()).append("` ").append(p, 0, Math.min(p.length(), 1200)).append('\n');
                    });
                }
                questions++;
            }
            boolean ok = List.of(c.cards().split("\\|", -1)).contains(got);
            if (!ok) {
                missed.add(c.id() + " [" + got + "]");
            }
            if (ARM != null) {
                Thread.sleep(5_000); // the turn's own follow-up calls land seconds after the answer
                var usage = meter.await(user, caseStart, Duration.ofSeconds(10));
                unpriced.addAll(usage.unpricedModels());
                ModelCompareMeter.spend(usage.costUsd());
                Map<String, Object> check = new LinkedHashMap<>();
                check.put("expected", c.cards());
                check.put("got", got);
                check.put("match", ok);
                check.put("servedModels", usage.servedModels());
                String content = last == null ? null : last.getContent();
                new ModelCompareItem(ARM.id(), ARM.model(), "chat_actions", c.id(), null, String.join(" | ", c.turns()),
                    (content == null ? "" : content) + "\n[kártya: " + (got.isEmpty() ? "nincs" : got) + "]",
                    content == null || content.isBlank() ? "empty_answer" : null, caseMs, usage.costUsd(), usage.calls(),
                    usage.cachedTokens(), check, null, null, null).appendTo(ModelCompareItem.dir(ARM.id()), "chat_actions");
            }
            report.append("\n## ").append(ok ? "OK " : "MISS ").append(c.id()).append(" (várt: ")
                .append(c.cards().isEmpty() ? "nincs" : c.cards()).append(")\n").append(talk);
        }
        Thread.sleep(3_000); // the cost rows are written asynchronously
        Map<String, BigDecimal[]> byCall = new TreeMap<>();
        for (LlmLogEntity row : llmLog.findAll()) {
            BigDecimal cost = row.getCostUsd() == null ? BigDecimal.ZERO : row.getCostUsd();
            total = total.add(cost);
            byCall.merge(row.getFeature() + "/" + row.getOperation() + " " + row.getServedModel(),
                new BigDecimal[] {BigDecimal.ONE, cost, tokens(row.getPromptTokens()), tokens(row.getCachedTokens())},
                (a, b) -> new BigDecimal[] {a[0].add(b[0]), a[1].add(b[1]), a[2].add(b[2]), a[3].add(b[3])});
        }
        byCall.forEach((call, n) -> report.append("\n- ").append(call).append(": ").append(n[0]).append(" calls, $").append(n[1])
            .append(", prompt ").append(n[2]).append(" (cached ").append(n[3]).append(')'));
        report.append("\nMissed: ").append(missed).append("\nCost: $").append(total).append(" for ").append(questions).append(" questions\n");
        Path dir = Files.createDirectories(Path.of("target", "eval"));
        Files.writeString(dir.resolve("chat-actions-" + System.getProperty("mezo.eval.actions", "true") + ".md"), report);
        assertThat(questions).as("a report, not a gate: a person reads it").isPositive();
        assertThat(unpriced).as("served model ids with a successful call but no cost in llm_log (pricing row missing)")
            .isEmpty();
    }

    /** Taps the previous answer's questions card with {@code time=60,feel=ok,...}; returns the message the phone sends. */
    @SuppressWarnings("unchecked")
    private String tapQuestions(UUID user, MessageResponse last, String picks) {
        ChatAction card = last == null || last.getActions() == null ? null
            : last.getActions().stream().filter(a -> "questions".equals(a.getType())).findFirst().orElse(null);
        if (card == null) {
            return "Rendben, mehet.";
        }
        Map<String, String> chosen = Arrays.stream(picks.split(",")).map(p -> p.split("="))
            .collect(Collectors.toMap(p -> p[0], p -> p[1]));
        Map<String, Object> edited = new LinkedHashMap<>(card.getPayload());
        List<Map<String, Object>> qs = new ArrayList<>();
        List<String> said = new ArrayList<>();
        for (Object o : (List<Object>) card.getPayload().get("questions")) {
            Map<String, Object> q = new LinkedHashMap<>((Map<String, Object>) o);
            String pick = chosen.get((String) q.get("id"));
            q.put("answer", pick);
            ((List<Map<String, Object>>) q.get("options")).stream().filter(op -> pick.equals(op.get("id"))).findFirst()
                .ifPresent(op -> said.add(q.get("text") + " " + op.get("label")));
            qs.add(q);
        }
        edited.put("questions", qs);
        actionService.confirm(user, card.getId(), edited);
        return "A kérdéskártya válaszai: " + String.join(" · ", said);
    }

    private static BigDecimal tokens(Integer n) {
        return BigDecimal.valueOf(n == null ? 0 : n);
    }

    private static String cards(MessageResponse answer) {
        return answer.getActions() == null ? "" : answer.getActions().stream().map(ChatAction::getType)
            .sorted().collect(Collectors.joining(","));
    }

    /** Slept badly, gym today at 17:30, tomorrow free (on a Sunday the week has no free day left to move to). */
    private UUID user(String id) {
        if (id.matches("(habit|recipe|rutin|menu|experiment|plan).*")) {
            return planUser(id);
        }
        if (id.startsWith("d-")) {
            return dailyUser(id);
        }
        UUID user = users.populateUser("card-eval-" + id + "@test.local");
        LocalDate today = LocalDate.now(BUD);
        for (int back = 0; back < 7; back++) {
            sleep.createSleepLog(user, today.minusDays(back), new BigDecimal(back == 0 ? "5.6" : "7.4"), back == 0 ? 4 : 8);
        }
        UUID meso = train.createActiveMeso(user).getId();
        for (int dow : new int[] {today.getDayOfWeek().getValue() - 1, (today.getDayOfWeek().getValue() + 3) % 7}) {
            train.createExercise(user, train.createTemplateDay(user, meso, DAY[dow]).getId(), "Guggolás", 0);
            train.createGymSlot(user, dow, "17:30");
        }
        return user;
    }

    /** Two habits, three supplements in his day, and a few things logged today and before. */
    private UUID dailyUser(String id) {
        UUID user = planUser(id);
        LocalDate today = LocalDate.now(BUD);
        LocalDate yesterday = today.minusDays(1);
        String chain = habits.chains(user).getFirst().getChainKey();
        for (String title : List.of("Nyújtás, 5 perc", "Olvasás lefekvés előtt")) {
            habitAdmin.createDef(user, HabitDefCreateRequest.builder().chainKey(chain).title(title)
                .mode(HabitDefCreateRequest.ModeEnum.MANUAL).skillKey("recovery").xp(10).build());
        }
        habits.activeOrderedWithoutBootstrap(user).stream().filter(d -> d.getTitle().startsWith("Nyújtás"))
            .forEach(d -> habitService.check(user, d.getHabitKey(), yesterday));
        UUID protocol = protocols.createActiveProtocol(user).getId();
        protocols.createProtocolItem(user, protocol, foods.createSupplement(user, "D-vitamin").getId(), "breakfast", null);
        protocols.createProtocolItem(user, protocol, foods.createSupplement(user, "Omega-3").getId(), "breakfast", null);
        protocols.createProtocolItem(user, protocol, foods.createSupplement(user, "Magnézium").getId(), "evening", null);
        sensitivities.save(user, new SensitivityProfile(List.of(new Sensitivity("peanuts", SensitivityLevel.ALLERGY, null)), NovaRule.defaults()));
        weights.createWeightLog(user, today, new BigDecimal("82.9"));
        sports.logSportSession(user, SportSessionCreateRequest.builder().sport("running").date(today.minusDays(2)).time("07:00").duration(45).build());
        meal(user, today, "breakfast", "Rántotta", "Tojás", "2", "db");
        meal(user, yesterday, "dinner", "Csirkés rizs", "Csirkés rizs", "400", "g");
        meal(user, yesterday, "snack", "Alma", "Alma", "1", "db");
        meal(user, yesterday, "snack", "Túró Rudi", "Túró Rudi", "1", "db");
        return user;
    }

    private void meal(UUID user, LocalDate date, String slot, String title, String food, String amount, String unit) {
        BigDecimal n = new BigDecimal(amount);
        meals.create(user, MealRequest.builder().slot(slot).title(title)
            .loggedAt(date.atTime("dinner".equals(slot) ? 19 : 0, 5).atZone(BUD).toOffsetDateTime())
            .items(List.of(MealItemRequest.builder().source("estimate").name(food).amount(n).unit(unit).per(n).basisUnit(unit)
                .kcal(new BigDecimal("160")).proteinG(BigDecimal.TEN).carbsG(BigDecimal.TEN).fatG(BigDecimal.TEN).build())).build());
    }

    /** A filled profile, 84 kg, a small pantry; with "+" in the id a running Rutin and nine picked recipes too. */
    private UUID planUser(String id) {
        UUID user = fixture.owner("card-eval-" + id.replace("+", "-r") + "@test.local");
        LocalDate today = LocalDate.now(BUD);
        for (int back = 0; back < 7; back++) {
            sleep.createSleepLog(user, today.minusDays(back), new BigDecimal(back == 0 ? "5.6" : "7.1"), back == 0 ? 4 : 7);
        }
        weights.createWeightLog(user, today.minusDays(8), new BigDecimal("84.3"));
        UUID meat = foods.createPricedFood(user, "Csirkemell", "meat", null, null, (short) 1).getId();
        UUID oats = foods.createPricedFood(user, "Zabpehely", "grains", null, null, (short) 1).getId();
        habits.ensureCatalog(user); // as after his first visit to the habits page, with room in the chains
        habits.activeOrderedWithoutBootstrap(user).forEach(d -> habitAdmin.deleteDef(user, d.getId()));
        if (id.endsWith("+")) {
            UUID season = seasons.activate(user, seasons.create(user, SeasonFixture.draft()).getId()).getId();
            String[][] all = {{"Zabkása", "breakfast"}, {"Rántotta", "breakfast"}, {"Csirkés rizstál", "lunch"}, {"Lencsefőzelék", "lunch"},
                {"Túró, alma", "snack"}, {"Csirkés wok", "dinner"}, {"Zöldségleves", "dinner"}, {"Görög saláta", "dinner"}};
            List<UUID> ids = Arrays.stream(all).map(r -> recipes.createRecipe(user, r[0].startsWith("Csirk") ? meat : oats, r[0], r[1],
                List.of(), false).getId()).toList();
            seasons.putRecipes(user, season, ids, Set.copyOf(ids));
        }
        return user;
    }
}
