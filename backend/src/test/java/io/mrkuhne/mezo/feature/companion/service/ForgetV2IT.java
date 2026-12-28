package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;

import io.mrkuhne.mezo.api.dto.FactDecisionRequest;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity;
import io.mrkuhne.mezo.feature.companion.entity.PeriodSummaryEntity;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.repository.ForgetPropagationQuery;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.DailySummaryPopulator;
import io.mrkuhne.mezo.support.populator.LearnedFactPopulator;
import io.mrkuhne.mezo.support.populator.PeriodSummaryPopulator;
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
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.PageRequest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 1.3 (mezo-r36n9.485.3) with {@code forget-v2} on: a forget reaches the proposals, the summaries of the
 * forgotten day, the model's history and cannot be relearned by a paraphrase; "felejtsd el mindent" asks for the scope.
 * Not transactional: the propagation runs after commit.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.companion.atlas.forget-v2=true")
class ForgetV2IT extends AbstractIntegrationTest {

    @Autowired private ChatForgetService chatForget;
    @Autowired private ChatService chat;
    @Autowired private ForgetService forgetService;
    @Autowired private ForgetVetoVectors vetoVectors;
    @Autowired private FactExtractionService extraction;
    @Autowired private AiMessageRepository messageRepository;
    @Autowired private OwnerToday ownerToday;
    @Autowired private DatabasePopulator users;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private LearnedFactPopulator candidates;
    @Autowired private DailySummaryPopulator dailySummaries;
    @Autowired private PeriodSummaryPopulator periodSummaries;
    @Autowired private WeightLogPopulator weights;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private ForgetPropagationQuery propagationQuery;
    @Autowired private PeriodSummaryService periodSummaryService;
    @Autowired private FactCandidateService candidateService;
    @Autowired private PersonalRecordService personalRecords;
    @Autowired private io.mrkuhne.mezo.support.populator.PersonPopulator people;
    @Autowired private io.mrkuhne.mezo.support.populator.MentionPopulator mentions;
    @Autowired private AboutMeService aboutMe;
    @Autowired private io.mrkuhne.mezo.feature.people.service.PersonFactService personFacts;
    @Autowired private io.mrkuhne.mezo.feature.people.repository.PersonFactRepository personFactRepository;
    @Autowired private io.mrkuhne.mezo.support.populator.AppNotificationPopulator notifications;
    @Autowired private io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator facts;
    @Autowired private io.mrkuhne.mezo.support.populator.PatternPopulator patterns;

    @Test
    void testForgetLatest_shouldPurgeProposal_staleTheDaysSummaries_regenerate_andEmbedTheVeto() {
        UUID user = users.populateUser("atlas13-propagate@test.local");
        LocalDate day = ownerToday.today().minusDays(3);
        LocalDate week = day.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        AiConversationEntity conversation = conversations.conversation(user);
        AiMessageEntity said = messages.message(conversation, AiMessageEntity.ROLE_USER, "A párom például Bence, szakács.");
        backdate(said, day);
        LearnedFactEntity candidate = candidates.candidate(user, "A párod Bence, szakács", "life", said.getId());
        UUID oldDaily = dailySummaries.summary(user, day, "Bencével főztetek vacsorát.").getId();
        UUID oldWeek = periodSummaries.periodSummary(user, PeriodSummaryEntity.GRANULARITY_WEEK, week).getId();
        weights.createWeightLog(user, day, new BigDecimal("70.0")); // the day keeps other material to summarise

        List<?> forgotten = chatForget.forgetLatest(user, conversation.getId());

        assertThat(forgotten).hasSize(1);
        await().atMost(Duration.ofSeconds(20)).untilAsserted(() -> {
            assertThat(deleted("daily_summary", oldDaily)).isTrue();
            assertThat(deleted("period_summary", oldWeek)).isTrue();
            assertThat(jdbc.queryForObject("select count(*) from daily_summary where created_by = ? and summary_date = ?"
                    + " and not is_deleted", Integer.class, user, day)).as("regenerated from what remains").isEqualTo(1);
            assertThat(jdbc.queryForObject("select count(*) from memory_forget_veto where created_by = ? and domain = ?"
                    + " and embedding is not null", Integer.class, user, MemoryForgetVetoEntity.DOMAIN_FACT_TEXT))
                    .isEqualTo(1);
        });
        assertThat(jdbc.queryForObject("select narrative from daily_summary where created_by = ? and summary_date = ?"
                + " and not is_deleted", String.class, user, day)).doesNotContain("Bence");
        assertThat(deleted("learned_fact", candidate.getId())).as("the rejected proposal leaves tool reads").isTrue();
    }

    /** Atlas memória review A1: forgetting an accepted fact blocks the chat turn it was learned from. */
    @Test
    void testForgetFact_shouldBlockTheSourceTurn_hideItFromHistoryAndToolReads_andStaleItsDay() {
        UUID user = users.populateUser("a1-source-turn@test.local");
        LocalDate day = ownerToday.today().minusDays(2);
        AiConversationEntity conversation = conversations.conversation(user);
        AiMessageEntity bystander = messages.message(conversation, AiMessageEntity.ROLE_USER, "Teniszezni szeretek.");
        AiMessageEntity said = messages.message(conversation, AiMessageEntity.ROLE_USER, "Kvarcforras: reggelente úszom.");
        AiMessageEntity reply = messages.message(conversation, AiMessageEntity.ROLE_ASSISTANT, "Kvarcforras: jó reggeli mozgás.");
        backdate(bystander, day.minusDays(4));
        backdate(said, day);
        jdbc.update("update ai_message set created_at = created_at + interval '1 minute' where id = ?", reply.getId());
        UUID oldDaily = dailySummaries.summary(user, day, "Úsztál reggel.").getId();
        weights.createWeightLog(user, day, new BigDecimal("71.0"));
        LearnedFactEntity candidate = candidates.candidate(user, "Reggelente úszol", "life", said.getId());
        FactDecisionRequest accept = new FactDecisionRequest();
        accept.setDecision(FactDecisionRequest.DecisionEnum.ACCEPT);
        candidateService.decide(user, candidate.getId(), accept);
        UUID factId = jdbc.queryForObject("select promoted_fact_id from learned_fact where id = ?", UUID.class,
                candidate.getId());
        assertThat(factId).isNotNull();

        forgetService.forgetFact(user, factId);

        assertThat(messageRepository.findById(said.getId()).orElseThrow().isExtractionBlocked()).isTrue();
        assertThat(messageRepository.findById(bystander.getId()).orElseThrow().isExtractionBlocked()).isFalse();
        List<String> window = messageRepository.historyForModel(conversation.getId(), user, PageRequest.of(0, 20))
                .stream().map(AiMessageEntity::getContent).toList();
        assertThat(window).containsExactly("Teniszezni szeretek.");
        assertThat(window).doesNotContain(reply.getContent());
        assertThat(personalRecords.read(user, "ai_message", null, null, null, null, null, 0, 0, OpenAreas.ALL))
                .doesNotContain("Kvarcforras").contains("Teniszezni");
        await().atMost(Duration.ofSeconds(20)).untilAsserted(() ->
                assertThat(deleted("daily_summary", oldDaily)).as("the source turn's day is re-derived").isTrue());
    }

    /** mezo-r36n9.485.33: the bell kept the forgotten sentence („Megjegyeztem: …”) in its old messages. */
    @Test
    void testForgetFact_shouldRemoveTheNotificationsThatQuoteIt_ofThisOwnerOnly() {
        UUID user = users.populateUser("atlas53-bell@test.local");
        UUID other = users.populateUser("atlas53-bell-other@test.local");
        String text = "Kvarccsengő: keddenként kerámiázik.";
        UUID fact = facts.fact(user, text, "life", 2).getId();
        LearnedFactEntity proposal = candidates.candidate(user, text, "life", null);
        UUID byFactRef = notifications.quoting(user, "fact_reinforced", "Egy korábbi megfogalmazása", fact).getId();
        UUID byProposalRef = notifications.quoting(user, "fact_candidate", "A javaslat szövege", proposal.getId()).getId();
        UUID byText = notifications.quoting(user, "observation_new", "kvarccsengő:  KEDDENKÉNT kerámiázik.", null).getId();
        UUID unrelated = notifications.quoting(user, "fact_reinforced", "Szerdánként teniszezik.", UUID.randomUUID()).getId();
        UUID others = notifications.quoting(other, "fact_reinforced", text, UUID.randomUUID()).getId();

        forgetService.forgetFact(user, fact);

        assertThat(notificationIds(user)).containsExactly(unrelated).doesNotContain(byFactRef, byProposalRef, byText);
        assertThat(notificationIds(other)).as("another owner's message stays").containsExactly(others);
    }

    /** mezo-r36n9.485.33: a stored message is cut at 300 characters, so a long sentence is quoted without its end. */
    @Test
    void testForgetFact_shouldRemoveANotificationThatHoldsOnlyTheBeginningOfALongText() {
        UUID user = users.populateUser("atlas53-bell-long@test.local");
        String text = "Kvarchosszú: " + "a kertben paradicsomot és paprikát ültet, ".repeat(9) + "és ősszel szed.";
        assertThat(text.length()).isGreaterThan(300);
        UUID fact = facts.fact(user, text, "life", 1).getId();
        notifications.quoting(user, "fact_reinforced", text, null);
        UUID sameStart = notifications.quoting(user, "fact_reinforced", "Kvarchosszú: a kertben", null).getId();

        forgetService.forgetFact(user, fact);

        assertThat(notificationIds(user)).containsExactly(sameStart);
    }

    /** Review of 5.3: a message cut right after the quotation began says nothing about whose sentence it was. */
    @Test
    void testForgetFact_shouldKeepANotificationCutBeforeItsQuotationSaysAnything() {
        UUID user = users.populateUser("atlas53-bell-cut@test.local");
        UUID fact = facts.fact(user, "Kvarcvágás: kedden kosarazik.", "life", 1).getId();
        UUID cut = notifications.quoting(user, "fact_reinforced", "x", null).getId();
        String body = "Két észrevételed is van. ".repeat(20).substring(0, 295) + " „Kv";
        jdbc.update("update app_notification set body = ? where id = ?", body, cut);

        forgetService.forgetFact(user, fact);

        assertThat(notificationIds(user)).containsExactly(cut);
    }

    /** Review of 5.3: „felejtsd el” on a person fact cleans the messages about its „Rólam is” copy too. */
    @Test
    void testForgetLatest_shouldRemoveTheNotificationsAboutTheRolamIsCopy_ofAPersonFact() {
        UUID user = users.populateUser("atlas53-bell-rolam@test.local");
        UUID dori = people.createPerson(user, "Dóri").getId();
        AiConversationEntity conversation = conversations.conversation(user);
        AiMessageEntity said = messages.message(conversation, AiMessageEntity.ROLE_USER, "Dórival keramikázunk.");
        var origin = personFacts.capture(user, io.mrkuhne.mezo.feature.people.entity.PersonFactEntity.SOURCE_CHAT_TURN,
                said.getId().toString(), List.of(new io.mrkuhne.mezo.feature.people.service.PersonFactService
                        .PersonFactCapture(dori, io.mrkuhne.mezo.feature.people.entity.PersonFactEntity.KIND_PREFERENCE,
                        "Kvarcpár: együtt keramikáztok", "high"))).getFirst();
        UUID copy = aboutMe.add(user, origin.getId());
        String copyText = jdbc.queryForObject("select fact_text from knowledge_fact where id = ?", String.class, copy);
        assertThat(copyText).as("the copy leads with the name").isNotEqualTo("Kvarcpár: együtt keramikáztok");
        notifications.quoting(user, "fact_reinforced", "Egy korábbi megfogalmazása", copy);
        notifications.quoting(user, "observation_new", copyText, null);
        notifications.quoting(user, "observation_new", "Kvarcpár: együtt keramikáztok", null);
        UUID unrelated = notifications.quoting(user, "fact_reinforced", "Szerdánként teniszezik.", UUID.randomUUID()).getId();

        assertThat(chatForget.forgetLatest(user, conversation.getId())).hasSize(1);

        assertThat(notificationIds(user)).containsExactly(unrelated);
    }

    /** mezo-r36n9.485.33: a forgotten observation takes the messages about it and about its drift question along. */
    @Test
    void testForgetObservation_shouldRemoveItsNotifications() {
        UUID user = users.populateUser("atlas53-bell-pattern@test.local");
        var pattern = patterns.reflectionNoPlan(user, "monitoring");
        var other = patterns.reflectionNoPlan(user, "monitoring");
        notifications.quoting(user, "observation_new", "Kvarcminta egy másik mondattal", pattern.getId());
        UUID kept = notifications.quoting(user, "observation_new", "Más észrevétel", other.getId()).getId();

        forgetService.forgetObservation(user, pattern.getId());

        assertThat(notificationIds(user)).containsExactly(kept);
    }

    private List<UUID> notificationIds(UUID owner) {
        return jdbc.queryForList("select id from app_notification where created_by = ?", UUID.class, owner);
    }

    /** Final review: the blocked source turn's people mentions go too — the re-written day summary quotes their excerpts. */
    @Test
    void testForgetFact_shouldForgetTheSourceTurnsMentions() {
        UUID user = users.populateUser("a1-mentions@test.local");
        AiConversationEntity conversation = conversations.conversation(user);
        AiMessageEntity said = messages.message(conversation, AiMessageEntity.ROLE_USER, "Kvarcmention: Zalánnal úszom.");
        AiMessageEntity other = messages.message(conversation, AiMessageEntity.ROLE_USER, "Zalán jól van.");
        UUID person = people.createPerson(user, "Zalán").getId();
        UUID quoted = mentions.createChatMention(user, person, java.time.Instant.now(), "Zalánnal úszom.", said.getId()).getId();
        UUID kept = mentions.createChatMention(user, person, java.time.Instant.now(), "Zalán jól van.", other.getId()).getId();
        LearnedFactEntity candidate = candidates.candidate(user, "Zalánnal úszol", "life", said.getId());
        FactDecisionRequest accept = new FactDecisionRequest();
        accept.setDecision(FactDecisionRequest.DecisionEnum.ACCEPT);
        candidateService.decide(user, candidate.getId(), accept);
        UUID factId = jdbc.queryForObject("select promoted_fact_id from learned_fact where id = ?", UUID.class,
                candidate.getId());

        forgetService.forgetFact(user, factId);

        assertThat(deleted("mention", quoted)).as("the forgotten turn's mention").isTrue();
        assertThat(deleted("mention", kept)).as("another turn's mention stays").isFalse();
    }

    /**
     * Final review: forgetting a fact purges the proposals that TARGET it — but not an accepted one that became a
     * different, live fact (a „rákérdezés” with a related fact): that fact keeps its chip and its source link.
     */
    @Test
    void testForgetFact_shouldKeepAnAcceptedProposalThatBecameAnotherFact() {
        UUID user = users.populateUser("a1-target-purge@test.local");
        AiConversationEntity conversation = conversations.conversation(user);
        AiMessageEntity first = messages.message(conversation, AiMessageEntity.ROLE_USER, "Kvarctarget: heti 3-szor edzek.");
        AiMessageEntity second = messages.message(conversation, AiMessageEntity.ROLE_USER, "Kvarctarget: heti 5-ször edzek.");
        FactDecisionRequest accept = new FactDecisionRequest();
        accept.setDecision(FactDecisionRequest.DecisionEnum.ACCEPT);
        LearnedFactEntity three = candidates.candidate(user, "Heti 3-szor edzel", "train", first.getId());
        candidateService.decide(user, three.getId(), accept);
        UUID oldFact = jdbc.queryForObject("select promoted_fact_id from learned_fact where id = ?", UUID.class, three.getId());
        LearnedFactEntity five = candidates.candidate(user, "Heti 5-ször edzel", "train", second.getId());
        candidateService.decide(user, five.getId(), accept);
        UUID newFact = jdbc.queryForObject("select promoted_fact_id from learned_fact where id = ?", UUID.class, five.getId());
        assertThat(newFact).isNotNull().isNotEqualTo(oldFact);
        jdbc.update("update learned_fact set target_fact_id = ? where id = ?", oldFact, five.getId());

        forgetService.forgetFact(user, oldFact);

        assertThat(deleted("learned_fact", three.getId())).isTrue();
        assertThat(deleted("learned_fact", five.getId())).as("it became another, live fact").isFalse();
    }

    /** Atlas memória review A6: the chat forget embeds the fact's CURRENT text, not the proposal's candidate wording. */
    @Test
    void testForgetLatest_shouldEmbedTheEditedFactText_notTheCandidateWording() {
        UUID user = users.populateUser("a6-edited-text@test.local");
        AiConversationEntity conversation = conversations.conversation(user);
        AiMessageEntity said = messages.message(conversation, AiMessageEntity.ROLE_USER, "Kvarcedit: kerámiázom.");
        LearnedFactEntity candidate = candidates.candidate(user, "Kerámiázol [fake-embed:1 0]", "life", said.getId());
        FactDecisionRequest accept = new FactDecisionRequest();
        accept.setDecision(FactDecisionRequest.DecisionEnum.ACCEPT);
        candidateService.decide(user, candidate.getId(), accept);
        UUID factId = jdbc.queryForObject("select promoted_fact_id from learned_fact where id = ?", UUID.class,
                candidate.getId());
        String edited = "Hétvégente agyagozol [fake-embed:0 1]";
        jdbc.update("update knowledge_fact set fact_text = ? where id = ?", edited, factId);

        assertThat(chatForget.forgetLatest(user, conversation.getId())).hasSize(1);

        await().atMost(Duration.ofSeconds(20)).untilAsserted(() ->
                assertThat(jdbc.queryForObject("select count(*) from memory_forget_veto where created_by = ? and domain = ?"
                        + " and veto_key = ? and embedding is not null", Integer.class, user,
                        MemoryForgetVetoEntity.DOMAIN_FACT_TEXT, MemoryForgetVetoEntity.factTextVetoKey(edited)))
                        .as("the veto of the edited text has its vector").isEqualTo(1));
    }

    @Test
    void testRelearn_shouldDropAParaphrase_keepANewFact_andForgetTheRestatingMessage() {
        UUID user = users.populateUser("atlas13-relearn@test.local");
        String forgottenText = "A húgod Dorka, Pécsen tanul [fake-embed:1 0.05]";
        forgetService.vetoFactText(user, forgottenText);
        assertThat(vetoVectors.embed(user, List.of(forgottenText))).isEqualTo(1);
        assertThat(vetoVectors.relearns(user, "Dorka a kishúgod [fake-embed:0.98 0.1]")).isTrue();
        assertThat(vetoVectors.relearns(user, "Futni jársz [fake-embed:0 1]")).isFalse();

        AiConversationEntity conversation = conversations.conversation(user);
        AiMessageEntity said = messages.message(conversation, AiMessageEntity.ROLE_USER, "Dorka, a kishúgom...");
        String script = "[fake-facts:[{\"fact\":\"Dorka a kishúgod [fake-embed:0.98 0.1]\",\"category\":\"life\"},"
                + "{\"fact\":\"Futni jársz [fake-embed:0 1]\",\"category\":\"train\"}]]";

        int saved = extraction.extractFromTurn(user, said.getId(), script, "Értem.");

        assertThat(saved).isEqualTo(1);
        assertThat(jdbc.queryForList("select candidate_text from learned_fact where created_by = ? and not is_deleted",
                String.class, user)).containsExactly("Futni jársz [fake-embed:0 1]");
        assertThat(messageRepository.findById(said.getId()).orElseThrow().isExtractionBlocked())
                .as("the restating message is forgotten").isTrue();
    }

    @Test
    void testRelearn_shouldForgetAWordForWordRestatement_butNotARejectedProposal() {
        UUID user = users.populateUser("atlas13-exact@test.local");
        String forgottenText = "A bátyád Ábel, Győrben él [fake-embed:1 0.05]";
        forgetService.vetoFactText(user, forgottenText);
        vetoVectors.embed(user, List.of(forgottenText)); // a forget embeds its veto
        String rejectedText = "Szereted a spenótot [fake-embed:0 1]";
        forgetService.vetoFactText(user, rejectedText); // a rejected proposal: vetoed, never embedded
        AiConversationEntity conversation = conversations.conversation(user);
        AiMessageEntity restated = messages.message(conversation, AiMessageEntity.ROLE_USER, "A bátyám Ábel...");
        AiMessageEntity rejected = messages.message(conversation, AiMessageEntity.ROLE_USER, "Spenót...");

        extraction.extractFromTurn(user, restated.getId(),
                "[fake-facts:[{\"fact\":\"" + forgottenText + "\",\"category\":\"life\"}]]", "Értem.");
        extraction.extractFromTurn(user, rejected.getId(),
                "[fake-facts:[{\"fact\":\"" + rejectedText + "\",\"category\":\"food\"}]]", "Értem.");

        assertThat(messageRepository.findById(restated.getId()).orElseThrow().isExtractionBlocked()).isTrue();
        assertThat(messageRepository.findById(rejected.getId()).orElseThrow().isExtractionBlocked()).isFalse();
    }

    @Test
    void testStalePeriods_shouldIncludeTheMonthOfTheDaysWeek_andARewriteHealsAStuckRung() {
        UUID user = users.populateUser("atlas13-rungs@test.local");
        LocalDate sunday = LocalDate.of(2026, 2, 1); // its week starts Mon 26 Jan: that week feeds January's rung
        UUID january = periodSummaries.periodSummary(user, PeriodSummaryEntity.GRANULARITY_MONTH,
                LocalDate.of(2026, 1, 1)).getId();
        UUID week = periodSummaries.periodSummary(user, PeriodSummaryEntity.GRANULARITY_WEEK,
                LocalDate.of(2026, 1, 26)).getId();

        List<ForgetPropagationQuery.Period> stale = propagationQuery.stalePeriodSummaries(user, List.of(sunday));

        assertThat(stale).containsExactly(
                new ForgetPropagationQuery.Period(PeriodSummaryEntity.GRANULARITY_WEEK, LocalDate.of(2026, 1, 26)),
                new ForgetPropagationQuery.Period(PeriodSummaryEntity.GRANULARITY_MONTH, LocalDate.of(2026, 1, 1)));
        assertThat(deleted("period_summary", january)).isTrue();
        // the propagation died here: the soft-deleted week must not block its rewrite (uq_period_summary)
        dailySummaries.summary(user, sunday, "Hosszú séta a parton.");
        assertThat(periodSummaryService.generateWeek(user, LocalDate.of(2026, 1, 26))).isNotNull();
        assertThat(jdbc.queryForObject("select count(*) from period_summary where id = ?", Integer.class, week))
                .isZero();
    }

    @Test
    void testHistoryForModel_shouldDropTheForgottenTurnAndItsReply_only() {
        UUID user = users.populateUser("atlas13-history@test.local");
        AiConversationEntity conversation = conversations.conversation(user);
        messages.message(conversation, AiMessageEntity.ROLE_USER, "Teniszezni szeretek.");
        messages.message(conversation, AiMessageEntity.ROLE_ASSISTANT, "Szuper, a tenisz jó mozgás.");
        AiMessageEntity secret = messages.message(conversation, AiMessageEntity.ROLE_USER, "Ábel a bátyám.");
        messages.message(conversation, AiMessageEntity.ROLE_ASSISTANT, "Értem, Ábel a bátyád.");
        secret.setExtractionBlocked(true);
        messageRepository.saveAndFlush(secret);

        List<String> window = messageRepository.historyForModel(conversation.getId(), user, PageRequest.of(0, 20))
                .stream().map(AiMessageEntity::getContent).toList();

        assertThat(window).containsExactly("Szuper, a tenisz jó mozgás.", "Teniszezni szeretek.");
    }

    @Test
    void testForgetEverything_shouldForgetNothing_andAskTheScope() {
        UUID user = users.populateUser("atlas13-scope@test.local");
        AiConversationEntity conversation = conversations.conversation(user);
        AiMessageEntity said = messages.message(conversation, AiMessageEntity.ROLE_USER, "Kerámiázom hétvégente.");
        LearnedFactEntity candidate = candidates.candidate(user, "Kerámiázol hétvégente", "life", said.getId());

        ChatService.PreparedTurn turn = chat.prepareTurn(user, conversation.getId(),
                // gear-audited: a fixed forget command, the gear is irrelevant to what is asserted
                SendMessageRequest.builder().content("Felejtsd el mindent!").build());

        assertThat(turn.turnContext()).contains("SEMMIT nem felejtettél el");
        assertThat(jdbc.queryForObject("select user_decision from learned_fact where id = ?", String.class,
                candidate.getId())).isNull();
        assertThat(messageRepository.findById(said.getId()).orElseThrow().isExtractionBlocked()).isFalse();
    }

    /** Soft-deleted or gone: a stale week/month rung is hard-deleted right before its rewrite (uq_period_summary). */
    private boolean deleted(String table, UUID id) {
        return jdbc.queryForObject("select count(*) from " + table + " where id = ? and not is_deleted",
                Integer.class, id) == 0;
    }

    private void backdate(AiMessageEntity message, LocalDate day) {
        jdbc.update("update ai_message set created_at = ? where id = ?",
                Timestamp.from(day.atTime(LocalTime.NOON).atZone(ownerToday.zone()).toInstant()), message.getId());
    }
    /**
     * Review 2026-12-27, A1 (mezo-r36n9.485.47): a „Rólam is” copy is the person fact's own sentence. Forgetting the copy
     * forgets the origin too, as the chat forget does from the other side: the person fact is retired (its inactive row
     * is its veto) and the turn it was captured from is hidden. Taking it off „Rólam is” stays the mild way.
     */
    @Test
    void testForgetFact_shouldRetireThePersonFactBehindARolamIsCopy_andBlockItsSourceTurn() {
        UUID user = users.populateUser("atlas-a1-rolam@test.local");
        UUID dori = people.createPerson(user, "Dóri").getId();
        AiConversationEntity conversation = conversations.conversation(user);
        AiMessageEntity said = messages.message(conversation, AiMessageEntity.ROLE_USER, "Dóri vegetáriánus, és én is.");
        var origin = personFacts.capture(user, io.mrkuhne.mezo.feature.people.entity.PersonFactEntity.SOURCE_CHAT_TURN,
                said.getId().toString(), List.of(new io.mrkuhne.mezo.feature.people.service.PersonFactService
                        .PersonFactCapture(dori, io.mrkuhne.mezo.feature.people.entity.PersonFactEntity.KIND_PREFERENCE,
                        "Vegetáriánus", "high"))).getFirst();
        UUID copy = aboutMe.add(user, origin.getId());

        forgetService.forgetFact(user, copy);

        assertThat(personFactRepository.findById(origin.getId()).orElseThrow().isActive())
                .as("the person memory no longer says it either").isFalse();
        assertThat(messageRepository.findById(said.getId()).orElseThrow().isExtractionBlocked())
                .as("the turn it came from is hidden").isTrue();
    }

    @Test
    void testAboutMeRemove_shouldKeepThePersonFact_whenHeOnlyTakesItOffRolamIs() {
        UUID user = users.populateUser("atlas-a1-toggle@test.local");
        UUID dori = people.createPerson(user, "Dóri").getId();
        var origin = personFacts.capture(user, io.mrkuhne.mezo.feature.people.entity.PersonFactEntity.SOURCE_CHAT_TURN,
                UUID.randomUUID().toString(), List.of(new io.mrkuhne.mezo.feature.people.service.PersonFactService
                        .PersonFactCapture(dori, io.mrkuhne.mezo.feature.people.entity.PersonFactEntity.KIND_PREFERENCE,
                        "Vegetáriánus", "high"))).getFirst();
        aboutMe.add(user, origin.getId());

        aboutMe.remove(user, origin.getId());

        assertThat(personFactRepository.findById(origin.getId()).orElseThrow().isActive()).isTrue();
    }

}
