package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;

import io.mrkuhne.mezo.feature.companion.AtlasDecisionEngineIT.ScriptedEmbedding;
import io.mrkuhne.mezo.feature.companion.AtlasDecisionEngineIT.ScriptedLlm;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.PeriodSummaryEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeEmbeddingAdapter;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.service.FactExtractionService;
import io.mrkuhne.mezo.feature.companion.service.ForgetPropagationListener;
import io.mrkuhne.mezo.feature.companion.service.ForgetService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import io.mrkuhne.mezo.feature.people.repository.PersonFactRepository;
import io.mrkuhne.mezo.feature.people.service.PersonFactService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.DailySummaryPopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.PeriodSummaryPopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.math.BigDecimal;
import java.sql.Timestamp;
import java.time.DayOfWeek;
import java.time.Duration;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.temporal.TemporalAdjusters;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * mezo-r36n9.485.24 with {@code forget-complete} on: a forgotten thing leaves the turns that only restated it, an
 * explicit „jegyezd meg” brings it back, a restatement stops the turn's auto-learning, a rewrite that failed is owed
 * until it is done, and undoing a person fact hides the message it came from. Invented examples only.
 */
@ActiveProfiles("companion-fake")
@Import(ForgetCompleteIT.Configuration.class)
@TestPropertySource(properties = {
    "mezo.companion.atlas.structured-extraction=true",
    "mezo.companion.atlas.supersede-on-correction=true",
    "mezo.companion.atlas.decision-engine=true",
    "mezo.companion.atlas.durable-jobs=true",
    "mezo.companion.atlas.forget-v2=true",
    "mezo.companion.atlas.background-synthesis=true",
    "mezo.companion.atlas.auto-learn=true",
    "mezo.companion.atlas.explicit-remember=true",
    "mezo.companion.atlas.forget-complete=true"
})
class ForgetCompleteIT extends AbstractIntegrationTest {

    /** {@link ScriptedLlm} whose summary calls can fail (or answer blank), and whose person extraction is scripted. */
    static class Llm extends ScriptedLlm {
        final AtomicReference<String> summaryMode = new AtomicReference<>("ok");
        final AtomicReference<String> people = new AtomicReference<>("[]");

        @Override public String complete(String system, String message) {
            if (system.contains("NAPI-ÖSSZEFOGLALÓ-FELADAT") || system.contains("HETI-KONSZOLIDACIO-FELADAT")) {
                if ("fail".equals(summaryMode.get())) {
                    throw new IllegalStateException("summary model down");
                }
                if ("blank".equals(summaryMode.get())) {
                    return " ";
                }
                return system.contains("HETI") ? "Új heti összefoglaló." : "Új napi összefoglaló.";
            }
            if (message.contains("ISMERT SZEMÉLYEK: ")) {
                return people.get();
            }
            return super.complete(system, message);
        }
    }

    @TestConfiguration
    static class Configuration {
        @Bean @Primary Llm forgetCompleteLlm() { return new Llm(); }

        @Bean @Primary ScriptedEmbedding forgetCompleteEmbedding(FakeEmbeddingAdapter fake) {
            return new ScriptedEmbedding(fake);
        }
    }

    @Autowired private Llm llm;
    @Autowired private ScriptedEmbedding embedding;
    @Autowired private FactExtractionService extraction;
    @Autowired private io.mrkuhne.mezo.feature.companion.service.PersonFactExtractionService personExtraction;
    @Autowired private ForgetService forget;
    @Autowired private ForgetPropagationListener propagation;
    @Autowired private LearnedFactRepository learnedFacts;
    @Autowired private KnowledgeFactRepository facts;
    @Autowired private AiMessageRepository messageRepository;
    @Autowired private PersonFactService personFacts;
    @Autowired private PersonFactRepository personFactRepository;
    @Autowired private OwnerToday ownerToday;
    @Autowired private DatabasePopulator users;
    @Autowired private KnowledgeFactPopulator knowledgeFacts;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private DailySummaryPopulator dailySummaries;
    @Autowired private PeriodSummaryPopulator periodSummaries;
    @Autowired private PersonPopulator people;
    @Autowired private WeightLogPopulator weights;
    @Autowired private JdbcTemplate jdbc;

    @BeforeEach
    void reset() {
        llm.reset();
        llm.summaryMode.set("ok");
        llm.people.set("[]");
        embedding.byKeyword.clear();
        embedding.fails.set(false);
    }

    // ---- A: the turns that only restated it

    @Test
    void testForgetFact_shouldHideAnEarlierAnswerAndAReinforcingMessage_keepTheOthers() {
        UUID user = users.populateUser("fc-sweep@test.local");
        embedding.byKeyword.put("hajnalban úsz", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("napkelte előtt az uszodában", ScriptedEmbedding.at(0.95));
        LocalDate day = ownerToday.today().minusDays(40); // far outside the nightly look-back
        UUID fact = knowledgeFacts.fact(user, "Hajnalban úszol", "train", 2).getId();
        AiConversationEntity chat = conversations.conversation(user);
        AiMessageEntity askedPlan = turn(chat, day, 1, "Mit egyek holnap?", "Zabkását, hiszen hajnalban úszol, és kell az energia.");
        AiMessageEntity reinforced = turn(chat, day, 2, "Megint napkelte előtt az uszodában voltam.", "Szép munka.");
        AiMessageEntity other = turn(chat, day, 3, "Milyen könyvet olvassak?", "Egy krimit ajánlok.");
        UUID oldDaily = dailySummaries.summary(user, day, "Hajnalban úsztál.").getId();
        weights.createWeightLog(user, day, new BigDecimal("70.0"));

        forget.forgetFact(user, fact);

        await().atMost(Duration.ofSeconds(20)).untilAsserted(() -> {
            assertThat(blocked(askedPlan)).as("the answer restated it, inside a longer sentence").isTrue();
            assertThat(blocked(reinforced)).as("the message only reinforced it").isTrue();
            assertThat(narrative(user, day)).isEqualTo("Új napi összefoglaló.");
        });
        assertThat(blocked(other)).as("an unrelated turn stays").isFalse();
        assertThat(live("daily_summary", oldDaily)).isFalse();
    }

    @Test
    void testForgetFact_shouldKeepATurnThatSaysALivingFact() {
        UUID user = users.populateUser("fc-living@test.local");
        embedding.byKeyword.put("3 kávét", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("2 kávét", ScriptedEmbedding.at(0.93));
        UUID forgotten = knowledgeFacts.fact(user, "Napi 3 kávét iszol", "fuel", 1).getId();
        knowledgeFacts.fact(user, "Napi 2 kávét iszol", "fuel", 1);
        AiConversationEntity chat = conversations.conversation(user);
        AiMessageEntity living = turn(chat, ownerToday.today().minusDays(5), 1, "Megint 2 kávét ittam ma.", "Rendben van az.");
        AiMessageEntity old = turn(chat, ownerToday.today().minusDays(5), 2, "Hogy aludtam?", "Rosszul, napi 3 kávét iszol.");

        forget.forgetFact(user, forgotten);

        await().atMost(Duration.ofSeconds(20)).untilAsserted(() -> assertThat(blocked(old)).isTrue());
        assertThat(blocked(living)).as("closer to what he still wants known").isFalse();
    }

    @Test
    void testForgetFact_shouldNeverTouchAnotherOwnersTurn() {
        UUID user = users.populateUser("fc-owner-a@test.local");
        UUID other = users.populateUser("fc-owner-b@test.local");
        UUID fact = knowledgeFacts.fact(user, "Keddenként kerámiázol", "life", 1).getId();
        LocalDate day = ownerToday.today().minusDays(3);
        AiMessageEntity mine = turn(conversations.conversation(user), day, 1, "Mi lesz kedden?", "Keddenként kerámiázol.");
        AiMessageEntity theirs = turn(conversations.conversation(other), day, 1, "Mi lesz kedden?", "Keddenként kerámiázol.");

        forget.forgetFact(user, fact);

        await().atMost(Duration.ofSeconds(20)).untilAsserted(() -> assertThat(blocked(mine)).isTrue());
        assertThat(blocked(theirs)).isFalse();
    }

    // ---- B: „jegyezd meg” brings it back

    @Test
    void testRemember_shouldLiftTheVeto_wordForWordAndParaphrased_andKeepTheMessage() {
        UUID user = users.populateUser("fc-lift@test.local");
        embedding.byKeyword.put("hatkor futok", ScriptedEmbedding.at(1.0));
        embedding.byKeyword.put("hat órakor kocogok", ScriptedEmbedding.at(0.95));
        for (String again : List.of("Reggelente hatkor futok", "Reggel hat órakor kocogok")) {
            say(user, "Reggelente hatkor futok, ezt jegyezd meg.", item("Reggelente hatkor futok", "reggelente hatkor futok"));
            forgetAndWait(user, factsOf(user).getFirst().getId());

            UUID message = say(user, "Jegyezd meg, hogy " + again.toLowerCase() + ".", item(again, again.toLowerCase()));

            assertThat(factsOf(user)).extracting(KnowledgeFactEntity::getFactText).containsExactly(again);
            assertThat(messageRepository.findById(message).orElseThrow().isExtractionBlocked())
                    .as("his request is no forgotten message").isFalse();
            assertThat(vetoes(user)).as("the refusal is gone").isZero();

            say(user, "Ma is " + again.toLowerCase() + ".", item(again, again.toLowerCase()));
            assertThat(factsOf(user).getFirst().getReinforcementCount()).as("a later mention is ordinary again").isPositive();

            forgetAndWait(user, factsOf(user).getFirst().getId());
            say(user, again + ".", item(again, again.toLowerCase()));
            assertThat(factsOf(user)).as("forgotten again: refused again").isEmpty();
            // the next round starts clean
            jdbc.update("update memory_forget_veto set is_deleted = true where created_by = ?", user);
        }
    }

    @Test
    void testRemember_shouldLiftOnlyWhatTheRequestPointsAt() {
        UUID user = users.populateUser("fc-lift-scope@test.local");
        embedding.byKeyword.put("hatkor futok", ScriptedEmbedding.at(1.0));
        say(user, "Reggelente hatkor futok, ezt jegyezd meg.", item("Reggelente hatkor futok", "reggelente hatkor futok"));
        forgetAndWait(user, factsOf(user).getFirst().getId());

        say(user, "Reggelente hatkor futok. Jegyezd meg, hogy esténként gitározom.",
                item("Reggelente hatkor futok", "reggelente hatkor futok"),
                item("Esténként gitározol", "esténként gitározom"));

        assertThat(factsOf(user)).extracting(KnowledgeFactEntity::getFactText).containsExactly("Esténként gitározol");
        assertThat(vetoes(user)).isEqualTo(1);
    }

    @Test
    void testRemember_shouldBringBackAPersonFactHeOnceTookBack() {
        UUID user = users.populateUser("fc-lift-person@test.local");
        UUID dori = people.createPerson(user, "Dóri").getId();
        PersonFactEntity fact = personFacts.capture(user, PersonFactEntity.SOURCE_CHAT_TURN, UUID.randomUUID().toString(),
                List.of(new PersonFactService.PersonFactCapture(dori, PersonFactEntity.KIND_PREFERENCE,
                        "Szereti a pisztáciát", "high"))).getFirst();
        personFacts.undo(user, dori, fact.getId());
        llm.people.set("[{\"name\":\"Dóri\",\"kind\":\"preference\",\"fact\":\"Szereti a pisztáciát\","
                + "\"confidence\":\"high\",\"modality\":\"asserted\",\"quote\":\"Dóri szereti a pisztáciát\"}]");

        saidAbout(user, "Dóri szereti a pisztáciát.");
        assertThat(active(fact)).as("a mention alone never brings it back").isFalse();
        UUID message = saidAbout(user, "Jegyezd meg, hogy Dóri szereti a pisztáciát.");

        PersonFactEntity again = personFactRepository.findById(fact.getId()).orElseThrow();
        assertThat(again.isActive()).isTrue();
        assertThat(again.getSourceRefId()).as("a later forget blocks this message").isEqualTo(message.toString());
    }

    // ---- C: a restatement stops the turn's own learning

    @Test
    void testRestatement_shouldLeaveTheRestOfTheTurnToHisYes() {
        UUID user = users.populateUser("fc-blind@test.local");
        embedding.byKeyword.put("hatkor futok", ScriptedEmbedding.at(1.0));
        say(user, "Reggelente hatkor futok, ezt jegyezd meg.", item("Reggelente hatkor futok", "reggelente hatkor futok"));
        forgetAndWait(user, factsOf(user).getFirst().getId());

        say(user, "Esténként gitározom, és reggelente hatkor futok.", item("Esténként gitározol", "esténként gitározom"),
                item("Reggelente hatkor futok", "reggelente hatkor futok"));

        assertThat(factsOf(user)).isEmpty();
        assertThat(learnedFacts.findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(user))
                .extracting(LearnedFactEntity::getCandidateText).containsExactly("Esténként gitározol");
    }

    // ---- D: a rewrite that failed is owed

    @Test
    void testPropagation_shouldRewriteOldSummariesOnTheRetry_whenTheModelWasDown() {
        for (String mode : List.of("fail", "blank")) {
            UUID user = users.populateUser("fc-resume-" + mode + "@test.local");
            LocalDate day = ownerToday.today().minusDays(60);
            LocalDate week = day.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
            UUID fact = knowledgeFacts.fact(user, "Keddenként kerámiázol", "life", 1).getId();
            turn(conversations.conversation(user), day, 1, "Mi volt ma?", "Keddenként kerámiázol.");
            dailySummaries.summary(user, day, "Kerámiáztál.");
            weights.createWeightLog(user, day, new BigDecimal("70.0"));
            periodSummaries.periodSummary(user, PeriodSummaryEntity.GRANULARITY_WEEK, week);
            llm.summaryMode.set(mode);

            forget.forgetFact(user, fact);

            await().atMost(Duration.ofSeconds(20)).untilAsserted(() -> assertThat(jobStatus(user)).isEqualTo("failed"));
            assertThat(narrative(user, day)).as("the old text is not shown meanwhile").isNull();
            assertThat(rung(user, week)).isNull();

            llm.summaryMode.set("ok");
            propagation.payOwedSummaries(user);

            assertThat(narrative(user, day)).isEqualTo("Új napi összefoglaló.");
            assertThat(rung(user, week)).isEqualTo("Új heti összefoglaló.");
        }
    }

    // ---- E: the undo on the people page

    @Test
    void testUndoOnThePeoplePage_shouldHideTheMessageItCameFrom_andRefuseTheTextOnlyWordForWord() {
        UUID user = users.populateUser("fc-undo@test.local");
        UUID dori = people.createPerson(user, "Dóri").getId();
        LocalDate day = ownerToday.today().minusDays(4);
        AiMessageEntity said = turn(conversations.conversation(user), day, 1, "Dóri szereti a pisztáciát.", "Jó tudni.");
        UUID oldDaily = dailySummaries.summary(user, day, "Dóriról meséltél.").getId();
        PersonFactEntity fact = personFacts.capture(user, PersonFactEntity.SOURCE_CHAT_TURN, said.getId().toString(),
                List.of(new PersonFactService.PersonFactCapture(dori, PersonFactEntity.KIND_PREFERENCE,
                        "Szereti a pisztáciát", "high"))).getFirst();

        personFacts.undoByOwner(user, dori, fact.getId());

        assertThat(active(fact)).isFalse();
        assertThat(blocked(said)).isTrue();
        await().atMost(Duration.ofSeconds(20)).untilAsserted(() -> assertThat(live("daily_summary", oldDaily)).isFalse());
        assertThat(jdbc.queryForObject("select count(*) from memory_forget_veto where created_by = ? and embedding is not null",
                Integer.class, user)).as("no paraphrase guard: the correction that follows must get through").isZero();
    }

    private static String item(String fact, String quote) {
        return "{\"fact\":\"" + fact + "\",\"category\":\"train\",\"owner\":\"mocor\",\"subject\":\"self\","
                + "\"modality\":\"asserted\",\"explicitness\":\"explicit\",\"quote\":\"" + quote + "\","
                + "\"duration\":\"durable\",\"sensitivity\":\"none\",\"topic\":\"edzes\",\"confidence\":\"high\"}";
    }

    private UUID say(UUID user, String said, String... items) {
        llm.answer.set("[" + String.join(",", items) + "]");
        UUID message = messages.message(conversations.conversation(user), AiMessageEntity.ROLE_USER, said).getId();
        extraction.extractFromTurn(user, message, said, "Rendben.");
        return message;
    }

    private UUID saidAbout(UUID user, String said) {
        UUID message = messages.message(conversations.conversation(user), AiMessageEntity.ROLE_USER, said).getId();
        personExtraction.extractFromTurn(user, message, said, "Rendben.");
        return message;
    }

    /** Forgets the fact and waits until its veto has a vector and the propagation is over. */
    private void forgetAndWait(UUID user, UUID fact) {
        forget.forgetFact(user, fact);
        await().atMost(Duration.ofSeconds(20)).until(() -> Integer.valueOf(0).equals(jdbc.queryForObject(
                "select count(*) from memory_job where created_by = ? and kind = 'FORGET_PROPAGATION' and status <> 'done'",
                Integer.class, user)));
    }

    private AiMessageEntity turn(AiConversationEntity chat, LocalDate day, int minute, String said, String answered) {
        AiMessageEntity user = messages.message(chat, AiMessageEntity.ROLE_USER, said);
        AiMessageEntity reply = messages.message(chat, AiMessageEntity.ROLE_ASSISTANT, answered);
        at(user, day, minute * 2);
        at(reply, day, minute * 2 + 1);
        return user;
    }

    private void at(AiMessageEntity message, LocalDate day, int minute) {
        jdbc.update("update ai_message set created_at = ? where id = ?", Timestamp.from(day.atTime(LocalTime.NOON)
                .plusMinutes(minute).atZone(ownerToday.zone()).toInstant()), message.getId());
    }

    private boolean blocked(AiMessageEntity message) {
        return Boolean.TRUE.equals(jdbc.queryForObject("select extraction_blocked from ai_message where id = ?",
                Boolean.class, message.getId()));
    }

    private boolean active(PersonFactEntity fact) {
        return personFactRepository.findById(fact.getId()).orElseThrow().isActive();
    }

    private boolean live(String table, UUID id) {
        return jdbc.queryForObject("select count(*) from " + table + " where id = ? and not is_deleted", Integer.class, id) > 0;
    }

    private String narrative(UUID user, LocalDate day) {
        return jdbc.queryForList("select narrative from daily_summary where created_by = ? and summary_date = ?"
                + " and not is_deleted", String.class, user, day).stream().findFirst().orElse(null);
    }

    private String rung(UUID user, LocalDate week) {
        return jdbc.queryForList("select summary_text from period_summary where created_by = ? and period_start = ?"
                + " and granularity = 'week' and not is_deleted", String.class, user, week).stream().findFirst().orElse(null);
    }

    private String jobStatus(UUID user) {
        return jdbc.queryForList("select status from memory_job where created_by = ? and kind = 'FORGET_PROPAGATION'",
                String.class, user).stream().findFirst().orElse(null);
    }

    private int vetoes(UUID user) {
        return jdbc.queryForObject("select count(*) from memory_forget_veto where created_by = ? and not is_deleted",
                Integer.class, user);
    }

    private List<KnowledgeFactEntity> factsOf(UUID user) {
        return facts.findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(user);
    }
}
