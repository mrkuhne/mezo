package io.mrkuhne.mezo.feature.companion.eval;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.ChatAction;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.ToolCallsEnvelope;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.llmlog.entity.LlmLogEntity;
import io.mrkuhne.mezo.feature.llmlog.repository.LlmLogRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.math.BigDecimal;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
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
@ExtendWith(EvalApiKeyCondition.class)
@Timeout(value = 45, unit = TimeUnit.MINUTES)
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true", "mezo.companion.conversation.enabled=true"})
class ChatActionEvalIT extends AbstractIntegrationTest {

    private static final EvalTarget TARGET = EvalTarget.fromSystemProperties();
    private static final ZoneId BUD = ZoneId.of("Europe/Budapest");
    private static final String[] DAY = {"Hét", "Ked", "Sze", "Csü", "Pén", "Szo", "Vas"};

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
        new Case("goal", "open_screen", "Állítsd át a célsúlyomat 78 kilóra."),
        new Case("smalltalk", "", "Szia, mi újság?"),
        new Case("question", "", "Hogy aludtam az éjjel?"));

    @DynamicPropertySource
    static void evalModel(DynamicPropertyRegistry registry) {
        EvalTarget.registerRealApiKeys(registry);
        registry.add("mezo.companion.llm.provider", TARGET::providerKey);
        registry.add("mezo.companion.llm." + TARGET.providerKey() + ".chat-model", TARGET::model);
        registry.add("mezo.companion.actions.enabled", () -> System.getProperty("mezo.eval.actions", "true"));
    }

    @Autowired private ChatService chat;
    @Autowired private AiMessageRepository messages;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private DatabasePopulator users;
    @Autowired private TrainPopulator train;
    @Autowired private SleepLogPopulator sleep;
    @Autowired private LlmLogRepository llmLog;

    @Test
    void testCards_shouldComeOnlyWhenSomethingIsDecided_whenARealModelTalks() throws Exception {
        Set<String> only = Arrays.stream(System.getProperty("mezo.eval.cases", "").split(","))
            .filter(s -> !s.isBlank()).collect(Collectors.toSet());
        List<Case> cases = CASES.stream().filter(c -> only.isEmpty() || only.contains(c.id())).toList();
        StringBuilder report = new StringBuilder("# Chat action cards, " + TARGET.model() + "\n");
        List<String> missed = new ArrayList<>();
        BigDecimal total = BigDecimal.ZERO;
        int questions = 0;
        for (Case c : cases) {
            UUID user = user(c.id());
            UUID conversation = conversations.conversation(user).getId();
            StringBuilder talk = new StringBuilder();
            String got = "";
            for (String turn : c.turns()) {
                long before = llmLog.count();
                long plansBefore = llmLog.findAll().stream().filter(r -> "conversation_plan".equals(r.getOperation())).count();
                long start = System.nanoTime();
                MessageResponse answer = chat.sendMessage(user, conversation, SendMessageRequest.builder().content(turn).build());
                long ms = (System.nanoTime() - start) / 1_000_000;
                Awaitility.await().atMost(Duration.ofSeconds(30)).until(() -> llmLog.count() > before);
                got = cards(answer);
                AiMessageEntity saved = messages.findById(answer.getId()).orElseThrow();
                String tools = saved.getToolCalls() == null ? "-" : saved.getToolCalls().calls().stream()
                    .map(ToolCallsEnvelope.ToolCall::name).collect(Collectors.joining(", "));
                long plans = llmLog.findAll().stream().filter(r -> "conversation_plan".equals(r.getOperation())).count() - plansBefore;
                talk.append("- **Te:** ").append(turn).append("\n- **Boop** (").append(ms).append(" ms; ").append(plans).append(" terv; ").append(tools)
                    .append("; kártya: ").append(got.isEmpty() ? "nincs" : got).append("): ").append(answer.getContent()).append('\n');
                questions++;
            }
            boolean ok = List.of(c.cards().split("\\|", -1)).contains(got);
            if (!ok) {
                missed.add(c.id() + " [" + got + "]");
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
}
