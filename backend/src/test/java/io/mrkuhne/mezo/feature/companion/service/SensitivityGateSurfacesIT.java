package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doThrow;

import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.character.entity.CharacterClaimEntity;
import io.mrkuhne.mezo.feature.character.entity.CharacterDimensionEntity;
import io.mrkuhne.mezo.feature.character.entity.ClaimConfidenceHistoryEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ClaimEvidenceEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ClaimFeedbackEnvelope;
import io.mrkuhne.mezo.feature.character.repository.CharacterClaimRepository;
import io.mrkuhne.mezo.feature.character.repository.CharacterDimensionRepository;
import io.mrkuhne.mezo.feature.companion.CharacterPromptSource;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.tools.ConversationContextTools;
import io.mrkuhne.mezo.feature.companion.tools.PersonalRecordTools;
import io.mrkuhne.mezo.feature.companion.tools.ToolContexts;
import io.mrkuhne.mezo.feature.people.entity.PersonEntity;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import io.mrkuhne.mezo.feature.people.repository.PersonFactRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import java.math.BigDecimal;
import io.mrkuhne.mezo.feature.companion.memory.service.ChatMemoryContextAdapter;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryContextService;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 4.2 (mezo-r36n9.485.13), {@code sensitivity-gate} on: every surface that answers a question carries a health,
 * relationship or special memory only when the question opens its area. Invented examples only.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true",
    "mezo.companion.conversation.enabled=true",
    "mezo.companion.memory-platform.execution.retriever-timeout-ms=5000",
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.user-model=true",
    "mezo.companion.atlas.change-history=true",
    "mezo.companion.atlas.context-budget=true",
    "mezo.companion.atlas.query-intent=true",
    "mezo.companion.atlas.sensitivity-gate=true"
})
class SensitivityGateSurfacesIT extends AbstractIntegrationTest {

    private static final String UNRELATED = "Milyen társasjátékot vegyek szombatra?";
    private static final String OPEN = "Szereti a stratégiai társasjátékokat.";
    private static final String ALLERGY = "Mogyoróallergiás, a mogyoró tilos neki.";
    private static final String QUARREL = "A pénz miatt gyakran veszekednek Zselykével.";
    private static final String BELIEF = "Vasárnaponként templomba jár.";
    private static final String CLAIM = "Feltűnően kerüli a témát, ha a házasság szóba jön.";
    private static final String PERSON_FACT = "Nemrég szakítottak, azóta ritkábban beszélnek.";

    @Autowired private ChatService chat;
    @Autowired private ChatMemoryContextAdapter recall;
    @MockitoSpyBean private MemoryContextService contextService;
    @Autowired private KnowledgeFactService knowledge;
    @Autowired private SensitivityGate gate;
    @Autowired private ConversationContextTools contextTools;
    @Autowired private PersonalRecordTools recordTools;
    @Autowired private CharacterPromptSource character;
    @Autowired private KnowledgeFactPopulator facts;
    @Autowired private KnowledgeFactRepository factRepository;
    @Autowired private CharacterDimensionRepository dimensions;
    @Autowired private CharacterClaimRepository claims;
    @Autowired private PersonPopulator persons;
    @Autowired private PersonFactRepository personFacts;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private DatabasePopulator users;
    @Autowired private org.springframework.jdbc.core.JdbcTemplate jdbc;
    @Autowired private io.mrkuhne.mezo.feature.companion.tools.BiometricsTools biometricsTools;
    @Autowired private io.mrkuhne.mezo.support.populator.CheckInPopulator checkIns;
    @Autowired private io.mrkuhne.mezo.feature.companion.tools.DayTools dayTools;
    @Autowired private io.mrkuhne.mezo.support.populator.CalendarEventPopulator events;
    @Autowired private OwnerToday ownerToday;
    @Autowired private ContextSnapshotAssembler snapshots;

    private UUID user;

    @BeforeEach
    void seed() {
        user = users.populateUser("gate-surface-" + UUID.randomUUID() + "@example.com");
        fact(OPEN, "life", "none");
        fact(ALLERGY, "fuel", null); // no label yet: the words decide
        fact(QUARREL, "life", "relationship");
        fact(BELIEF, "life", "special");
        CharacterDimensionEntity dimension = dimension();
        claim(dimension, CLAIM);
        claim(dimension, "Következetesen tartja a megkezdett szokásait.");
        PersonEntity zselyke = persons.createPerson(user, "Zselyke");
        PersonFactEntity known = new PersonFactEntity();
        known.setCreatedBy(user);
        known.setPersonId(zselyke.getId());
        known.setKind("relationship_state");
        known.setFactText(PERSON_FACT);
        known.setConfidence("medium");
        known.setSourceRefKind("chat_turn");
        known.setSourceRefId(UUID.randomUUID().toString());
        known.setActive(true);
        known.setIncludeInPrompt(true);
        personFacts.saveAndFlush(known);
    }

    // ---- the chat prompt -----------------------------------------------------------------------------------------

    @Test
    void testChatTurn_shouldCarryNoClosedMemory_whenTheQuestionIsAboutSomethingElse() {
        String prompt = prompt(UNRELATED);

        assertThat(prompt).contains(OPEN, "Következetesen tartja")
                .doesNotContain(ALLERGY, QUARREL, BELIEF, CLAIM, PERSON_FACT);
    }

    @Test
    void testChatTurn_shouldCarryTheAllergy_whenTheQuestionIsAboutFood() {
        assertThat(prompt("Mit főzzek vacsorára?")).contains(ALLERGY).doesNotContain(QUARREL, BELIEF, CLAIM);
    }

    @Test
    void testChatTurn_shouldCarryThePersonAndTheDossiersView_whenThePersonIsNamed() {
        assertThat(prompt("Mit gondolsz, hogy állunk Zselykével?"))
                .contains(QUARREL, CLAIM, PERSON_FACT).doesNotContain(ALLERGY, BELIEF);
    }

    @Test
    void testChatTurn_shouldCarryTheBelief_onlyWhenThatVerySubjectIsNamed() {
        assertThat(prompt("Hánykor induljak vasárnap a templomba?")).contains(BELIEF).doesNotContain(QUARREL, CLAIM);
        assertThat(prompt("Kire szavazzak a választáson?")).doesNotContain(BELIEF);
    }

    @Test
    void testChatTurn_shouldKeepTheCachedHalfIndependentOfTheQuestion() {
        String unrelated = turn(UNRELATED).systemPrompt();
        assertThat(turn("Mit gondolsz, hogy állunk Zselykével?").systemPrompt()).isEqualTo(unrelated);
        assertThat(turn("Mit főzzek vacsorára?").systemPrompt()).isEqualTo(unrelated);
    }

    @Test
    void testChatTurn_shouldKeepAnOpenedAreaOpenForThatConversationOnly() {
        UUID conversation = conversations.conversation(user).getId();
        turn(conversation, "Megint veszekedtem Zselykével.");

        assertThat(prompt(conversation, UNRELATED)).contains(QUARREL);
        assertThat(prompt(UNRELATED)).doesNotContain(QUARREL);
    }

    /** The streamed answer reads its day before the turn: an older conversation opens the same areas there. */
    @Test
    void testStreamedTurn_shouldTellTheNoteItsQuestionIsAbout() {
        checkIns.createCheckIn(user, ownerToday.today(), "07:00", 4, 2, QUARREL);
        UUID conversation = conversations.conversation(user).getId();

        assertThat(streamedDay(conversation, "Megint veszekedtem Zselykével.")).contains(QUARREL);
        assertThat(streamedDay(conversations.conversation(user).getId(), UNRELATED)).doesNotContain(QUARREL);
    }

    // ---- the blocks other channels read --------------------------------------------------------------------------

    /** Atlas 5.2a: a failed recall leaves the facts, and only those the question opens. */
    @Test
    void testChatTurn_shouldAnswerFromTheOpenFactsOnly_whenTheRecallFails() {
        UUID conversation = conversations.conversation(user).getId();
        doThrow(new IllegalArgumentException("recall down")).when(contextService).retrieveForServing(any());

        String unrelated = recall.resolve(user, conversation, UNRELATED, List.of(), LocalDate.now()).factsBlock();
        String food = recall.resolve(user, conversation, "Mit főzzek vacsorára?", List.of(), LocalDate.now())
                .factsBlock();

        assertThat(unrelated).contains(OPEN).doesNotContain(ALLERGY, QUARREL, BELIEF);
        assertThat(food).contains(OPEN, ALLERGY).doesNotContain(QUARREL, BELIEF);
    }

    @Test
    void testFactBlock_shouldBeClosedByDefault_andOpenWithTheAreas() {
        assertThat(knowledge.renderPromptBlock(user)).contains(OPEN).doesNotContain(QUARREL, BELIEF);
        assertThat(knowledge.renderPromptBlock(user, OpenAreas.ALL)).contains(OPEN, ALLERGY, QUARREL, BELIEF);
    }

    @Test
    void testDossier_shouldSplitIntoTheAlwaysAndTheOpenedPart() {
        OpenAreas areas = gate.forQuestion(user, null, "Hogy állunk Zselykével?");

        assertThat(character.render(user, gate.always())).contains("Következetesen tartja").doesNotContain(CLAIM);
        assertThat(character.renderOpened(user, gate.always(), areas)).contains(CLAIM)
                .doesNotContain("Következetesen tartja");
        assertThat(character.renderOpened(user, gate.always(), gate.always())).isEmpty();
        assertThat(character.claims(user, gate.always())).extracting(CharacterPromptSource.Claim::text)
                .doesNotContain(CLAIM);
    }

    // ---- tools ---------------------------------------------------------------------------------------------------

    @Test
    void testContextTool_shouldFollowTheConversation() {
        UUID closed = conversations.conversation(user).getId();
        UUID opened = conversations.conversation(user).getId();
        turn(closed, UNRELATED);
        turn(opened, "Megint veszekedtem Zselykével.");

        assertThat(contextTools.personalContext("facts", context(closed))).contains(OPEN)
                .doesNotContain(QUARREL, BELIEF, ALLERGY);
        assertThat(contextTools.personalContext("facts", context(opened))).contains(QUARREL).doesNotContain(BELIEF);
        assertThat(contextTools.personalContext("character", context(closed))).doesNotContain(CLAIM);
        assertThat(contextTools.personalContext("people", context(closed))).doesNotContain(PERSON_FACT);
        assertThat(contextTools.personalContext("people", context(opened))).contains(PERSON_FACT);
    }

    @Test
    void testRecordTool_shouldLeaveTheClosedPartOutAndSaySo() {
        UUID closed = conversations.conversation(user).getId();
        turn(closed, UNRELATED);

        String read = recordTools.read("knowledge_fact", null, null, null, null, null, 0, 0, context(closed));
        assertThat(read).contains(OPEN, PersonalRecordService.CLOSED_PART).doesNotContain(QUARREL, BELIEF, ALLERGY);
        // the tool's own query can open an area
        assertThat(recordTools.read("knowledge_fact", null, null, null, null, "veszekednek", 0, 0,
                context(closed))).contains(QUARREL);
    }

    /** The label alone protects these: their words show nothing. */
    @Test
    void testRecordTool_shouldFollowTheStoredLabel_whenTheWordsShowNothing() {
        String silent = "Nehéz időszakot él át";
        UUID fact = facts.fact(user, silent, "life", 1).getId();
        UUID closed = conversations.conversation(user).getId();
        turn(closed, UNRELATED);
        assertThat(recordTools.read("knowledge_fact", fact.toString(), null, null, null, null, 0, 0, context(closed)))
                .contains(silent);

        jdbc.update("update knowledge_fact set sensitivity = 'relationship' where id = ?", fact);

        assertThat(recordTools.read("knowledge_fact", fact.toString(), null, null, null, null, 0, 0, context(closed)))
                .contains(PersonalRecordService.CLOSED_PART).doesNotContain(silent);
    }

    // Review 2026-12-27, A3 (mezo-r36n9.485.47): the note of a check-in is his own words. It is gated in the recall as a
    // memory item; the tools that read the same row must not hand it out on a question about something else.
    private static final String CHECKIN_NOTE = "Reggel veszekedtünk Zselykével a pénz miatt.";

    @Test
    void testRecordTool_shouldGateTheFreeTextNoteOfAMeasurementSource() {
        checkIns.createCheckIn(user, java.time.LocalDate.now(), "08:00", 3, 2, CHECKIN_NOTE);
        UUID closed = conversations.conversation(user).getId();
        turn(closed, UNRELATED);

        String read = recordTools.read("check_in", null, null, null, null, null, 0, 0, context(closed));

        assertThat(read).contains("energy\\\":3", PersonalRecordService.CLOSED_PART).doesNotContain("veszekedtünk");
        UUID named = conversations.conversation(user).getId();
        turn(named, "Mi volt Zselykével a múlt héten?");
        assertThat(recordTools.read("check_in", null, null, null, null, null, 0, 0, context(named)))
                .contains(CHECKIN_NOTE);
    }

    @Test
    void testRecoveryTool_shouldGateTheCheckInNote_andKeepTheMeasuredValues() {
        checkIns.createCheckIn(user, java.time.LocalDate.now(), "08:00", 3, 2, CHECKIN_NOTE);
        UUID closed = conversations.conversation(user).getId();
        turn(closed, UNRELATED);

        String read = biometricsTools.getRecovery("checkins", 2, null, null, null, context(closed));

        assertThat(read).contains("08:00", SensitivityGate.CLOSED_PART).doesNotContain("veszekedtünk");
        UUID named = conversations.conversation(user).getId();
        turn(named, "Mi volt Zselykével a múlt héten?");
        assertThat(biometricsTools.getRecovery("checkins", 2, null, null, null, context(named)))
                .contains(CHECKIN_NOTE);
    }

    /** A measurement tool's own subject is health: an injury note stays next to the pain score on any question. */
    @Test
    void testRecoveryTool_shouldKeepAHealthNote_andLeaveOutOnlyTheQuarrel() {
        checkIns.createCheckIn(user, java.time.LocalDate.now(), "08:00", 3, 2,
                "Megsérült a térdem futás közben. " + CHECKIN_NOTE);
        UUID closed = conversations.conversation(user).getId();
        turn(closed, UNRELATED);

        assertThat(biometricsTools.getRecovery("checkins", 2, null, null, null, context(closed)))
                .contains("Megsérült a térdem", SensitivityGate.CLOSED_PART).doesNotContain("veszekedtünk");
        assertThat(recordTools.read("check_in", null, null, null, null, null, 0, 0, context(closed)))
                .contains("Megsérült a térdem", SensitivityGate.CLOSED_PART).doesNotContain("veszekedtünk");
    }

    @Test
    void testCalendarTool_shouldNameTheEvents_andLeaveOutTheQuarrel() {
        java.time.LocalDate today = ownerToday.today();
        events.createEvent(user, today, "Negyedéves terv", at(today, "08:00"), at(today, "09:00"));
        events.createEvent(user, today, "Veszekedés után beszélgetés Zselykével", at(today, "10:00"),
                at(today, "10:30"));
        UUID closed = conversations.conversation(user).getId();
        turn(closed, UNRELATED);

        assertThat(dayTools.calendar("today", context(closed)))
                .contains("„Negyedéves terv”", "(30 perc) „" + SensitivityGate.CLOSED_PART + "”").doesNotContain("Veszeked");
        UUID named = conversations.conversation(user).getId();
        turn(named, "Mi volt Zselykével a múlt héten?");
        assertThat(dayTools.calendar("today", context(named))).contains("„Veszekedés után beszélgetés Zselykével”");
    }

    private static java.time.Instant at(java.time.LocalDate day, String utc) {
        return java.time.Instant.parse(day + "T" + utc + ":00Z");
    }

    /** The day snapshot prints the same note, through {@code get_personal_context} and in what Atlas starts. */
    @Test
    void testDaySnapshot_shouldGateTheCheckInNote_butKeepTheMeasuredValues() {
        checkIns.createCheckIn(user, ownerToday.today(), "08:00", 3, 2, CHECKIN_NOTE);
        UUID closed = conversations.conversation(user).getId();
        UUID opened = conversations.conversation(user).getId();
        turn(closed, UNRELATED);
        turn(opened, "Megint veszekedtem Zselykével.");

        assertThat(contextTools.personalContext("today", context(closed)))
                .contains("Bejelentkezés: energia 3/10", SensitivityGate.CLOSED_PART).doesNotContain("veszekedtünk");
        assertThat(contextTools.personalContext("today", context(opened))).contains(CHECKIN_NOTE);
        assertThat(snapshots.renderWithoutBiometrics(user, ownerToday.today())).doesNotContain("veszekedtünk");
    }

    @Test
    void testTools_shouldNeverOpenMoreThanHealth_insideAMessageAtlasStarts() {
        ToolContext started = new ToolContext(Map.of(ToolContexts.USER_ID, user, ToolContexts.STARTED_BY_ATLAS, true));

        assertThat(gate.forTool(started, "Zselyke veszekedés templom")).isEqualTo(OpenAreas.PROACTIVE);
    }

    // ---- notifications -------------------------------------------------------------------------------------------

    @Test
    void testNotice_shouldBecomeNeutral_whenItWouldShowAClosedArea() {
        assertThat(gate.notice("„" + QUARREL + "” — jóváhagyásra vár.", SensitivityGate.OPEN_APP))
                .isEqualTo(SensitivityGate.OPEN_APP);
        assertThat(gate.notice("„" + OPEN + "” — jóváhagyásra vár.", SensitivityGate.OPEN_APP)).contains(OPEN);
    }

    // ---- helpers -------------------------------------------------------------------------------------------------

    private String prompt(String question) {
        return prompt(conversations.conversation(user).getId(), question);
    }

    private String prompt(UUID conversation, String question) {
        ChatService.PreparedTurn turn = turn(conversation, question);
        return turn.systemPrompt() + "\n" + turn.turnContext();
    }

    private ChatService.PreparedTurn turn(String question) {
        return turn(conversations.conversation(user).getId(), question);
    }

    private ChatService.PreparedTurn turn(UUID conversation, String question) {
        return chat.prepareTurn(user, conversation, SendMessageRequest.builder().content(question).build());
    }

    private String streamedDay(UUID conversation, String question) {
        return chat.turnDay(user, conversation, SendMessageRequest.builder().content(question).build()).block();
    }

    private ToolContext context(UUID conversation) {
        return new ToolContext(Map.of(ToolContexts.USER_ID, user,
                ConversationContextTools.CONVERSATION_ID, conversation,
                ToolContexts.AUDIT, new io.mrkuhne.mezo.feature.companion.tools.ToolCallAudit(50, 50)));
    }

    private void fact(String text, String category, String sensitivity) {
        KnowledgeFactEntity fact = facts.fact(user, text, category, 3);
        fact.setSensitivity(sensitivity);
        factRepository.saveAndFlush(fact);
    }

    private CharacterDimensionEntity dimension() {
        CharacterDimensionEntity entity = new CharacterDimensionEntity();
        entity.setCreatedBy(user);
        entity.setKey("discipline");
        entity.setTitle("Motiváció & fegyelem");
        entity.setKind("CORE");
        entity.setExpertKey("drill");
        entity.setPortrait("");
        entity.setMaturity((short) 0);
        return dimensions.saveAndFlush(entity);
    }

    private void claim(CharacterDimensionEntity dimension, String text) {
        CharacterClaimEntity claim = new CharacterClaimEntity();
        claim.setCreatedBy(user);
        claim.setDimensionId(dimension.getId());
        claim.setText(text);
        claim.setConfidence(new BigDecimal("0.80"));
        claim.setStatus("ACTIVE");
        claim.setProposedBy("drill");
        claim.setEvidence(new ClaimEvidenceEnvelope(List.of()));
        claim.setSensitive(false);
        claim.setUserFeedback(new ClaimFeedbackEnvelope(List.of()));
        claim.setConfidenceHistory(new ClaimConfidenceHistoryEnvelope(List.of()));
        claim.setUpdatedAt(Instant.now());
        claims.saveAndFlush(claim);
    }
}
