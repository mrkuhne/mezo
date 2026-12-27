package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.service.PersonFactExtractionService;
import io.mrkuhne.mezo.feature.people.entity.PersonEntity;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import io.mrkuhne.mezo.feature.people.repository.PersonFactRepository;
import io.mrkuhne.mezo.feature.people.service.PersonFactService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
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
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas memória people-memory fix (mezo-r36n9.485.29): the person extractor sees the user's explicit remember request,
 * the previous message and the person's current facts, and a named {@code replaces} is the only thing that retires a
 * fact on that path. Invented names only.
 */
@ActiveProfiles("companion-fake")
@Import(PersonFactLinkedContextIT.Configuration.class)
@TestPropertySource(properties = {
    "mezo.companion.atlas.structured-extraction=true",
    "mezo.companion.atlas.explicit-remember=true",
    "mezo.companion.atlas.user-only-evidence=true"
})
class PersonFactLinkedContextIT extends AbstractIntegrationTest {

    /** Records what the person extractor was sent and answers the test's JSON. */
    static class CapturingLlm extends FakeCompanionLlm {
        final AtomicReference<String> answer = new AtomicReference<>("[]");
        final AtomicReference<String> system = new AtomicReference<>();
        final AtomicReference<String> transcript = new AtomicReference<>();

        @Override public String complete(String system, String message) {
            if (system.startsWith(PersonFactExtractionService.PERSON_FACT_MARKER)) {
                this.system.set(system);
                this.transcript.set(message);
                return answer.get();
            }
            return super.complete(system, message);
        }
    }

    @TestConfiguration
    static class Configuration {
        @Bean @Primary CapturingLlm capturingLlm() { return new CapturingLlm(); }
    }

    @Autowired private PersonFactExtractionService extraction;
    @Autowired private PersonFactService personFacts;
    @Autowired private PersonFactRepository factRepository;
    @Autowired private AiMessageRepository messageRepository;
    @Autowired private PersonPopulator people;
    @Autowired private DatabasePopulator users;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private CapturingLlm llm;

    @BeforeEach
    void reset() {
        llm.answer.set("[]");
        llm.system.set(null);
        llm.transcript.set(null);
    }

    private static PersonFactService.PersonFactCapture cap(UUID person, String kind, String text) {
        return new PersonFactService.PersonFactCapture(person, kind, text, "medium");
    }

    private PersonFactEntity seed(UUID user, UUID person, String kind, String text, String sourceRefId) {
        return personFacts.capture(user, PersonFactEntity.SOURCE_CHAT_TURN, sourceRefId, List.of(cap(person, kind, text)))
                .getFirst();
    }

    private boolean active(PersonFactEntity fact) {
        return factRepository.findById(fact.getId()).orElseThrow().isActive();
    }

    private List<PersonFactEntity> all(UUID user, PersonEntity person) {
        return factRepository.findByCreatedByAndPersonIdAndDeletedFalseOrderByCreatedAtDesc(user, person.getId());
    }

    private AiMessageEntity say(AiConversationEntity conversation, String content) {
        return messages.message(conversation, AiMessageEntity.ROLE_USER, content);
    }

    private int run(UUID user, AiMessageEntity message, String answer) {
        llm.answer.set(answer);
        return extraction.extractFromTurn(user, message.getId(), message.getContent(), "Rendben.");
    }

    // ---- 2: the explicit request reaches the extractor ----

    @Test
    void testTranscript_shouldCarryTheRememberScope_whenTheUserAskedToRemember() {
        UUID user = users.populateUser("plc-scope@test.local");
        people.createPerson(user, "Zalán");
        AiMessageEntity turn = say(conversations.conversation(user), "Jegyezd meg, hogy Zalán szőke.");

        run(user, turn, "[]");

        assertThat(llm.transcript.get()).contains("KIFEJEZETT KÉRÉS").contains("Zalán szőke");
    }

    @Test
    void testTranscript_shouldHaveNoScopeLine_whenTheUserDidNotAskToRemember() {
        UUID user = users.populateUser("plc-noscope@test.local");
        people.createPerson(user, "Zalán");
        AiMessageEntity turn = say(conversations.conversation(user), "Zalán szőke.");

        run(user, turn, "[]");

        assertThat(llm.transcript.get()).doesNotContain("KIFEJEZETT KÉRÉS");
    }

    // ---- 3: linked context ----

    @Test
    void testTranscript_shouldCarryThePreviousMessage_asContextOnly() {
        UUID user = users.populateUser("plc-prev@test.local");
        people.createPerson(user, "Zalán");
        AiConversationEntity conversation = conversations.conversation(user);
        say(conversation, "Zalán kedden nálam alszik.");
        AiMessageEntity turn = say(conversation, "Bocs, szerdán alszik itt.");

        run(user, turn, "[]");

        assertThat(llm.transcript.get()).contains("ELŐZMÉNY").contains("Zalán kedden nálam alszik.");
        assertThat(llm.system.get()).contains("replaces").contains("retract");
    }

    @Test
    void testTranscript_shouldHaveNoPreviousMessage_whenThereIsNone() {
        UUID user = users.populateUser("plc-noprev@test.local");
        people.createPerson(user, "Zalán");
        AiMessageEntity turn = say(conversations.conversation(user), "Zalán szőke.");

        run(user, turn, "[]");

        assertThat(llm.transcript.get()).doesNotContain("ELŐZMÉNY");
    }

    @Test
    void testTranscript_shouldNotShowABlockedPreviousMessage() {
        UUID user = users.populateUser("plc-blocked-prev@test.local");
        people.createPerson(user, "Zalán");
        AiConversationEntity conversation = conversations.conversation(user);
        AiMessageEntity previous = say(conversation, "Zalán titkos dolga.");
        previous.setExtractionBlocked(true);
        messageRepository.saveAndFlush(previous);
        AiMessageEntity turn = say(conversation, "Zalán szőke.");

        run(user, turn, "[]");

        assertThat(llm.transcript.get()).doesNotContain("ELŐZMÉNY").doesNotContain("titkos");
    }

    @Test
    void testTranscript_shouldListTheActiveFactsOfTheNamedPerson_numbered() {
        UUID user = users.populateUser("plc-facts@test.local");
        PersonEntity zalan = people.createPerson(user, "Zalán");
        PersonEntity bori = people.createPerson(user, "Bori");
        seed(user, zalan.getId(), PersonFactEntity.KIND_PREFERENCE, "Szereti a tengert", "old");
        seed(user, bori.getId(), PersonFactEntity.KIND_PREFERENCE, "Szereti a havat", "old");
        AiMessageEntity turn = say(conversations.conversation(user), "Zalán szőke.");

        run(user, turn, "[]");

        assertThat(llm.transcript.get()).contains("EDDIGI TÉNYEK").contains("1. Zalán — preference — Szereti a tengert")
                .doesNotContain("havat");
    }

    @Test
    void testTranscript_shouldHaveNoFactList_whenThePersonHasNoActiveFact() {
        UUID user = users.populateUser("plc-nofacts@test.local");
        people.createPerson(user, "Zalán");
        AiMessageEntity turn = say(conversations.conversation(user), "Zalán szőke.");

        run(user, turn, "[]");

        assertThat(llm.transcript.get()).doesNotContain("EDDIGI TÉNYEK");
    }

    @Test
    void testTranscript_shouldListFactsCapturedFromThePreviousMessage_evenWhenNoNameIsInThisOne() {
        UUID user = users.populateUser("plc-source@test.local");
        PersonEntity zalan = people.createPerson(user, "Zalán");
        AiConversationEntity conversation = conversations.conversation(user);
        AiMessageEntity previous = say(conversation, "Ő kedden nálam alszik.");
        seed(user, zalan.getId(), PersonFactEntity.KIND_SHARED_ACTIVITY, "Kedden nála alszik",
                previous.getId().toString());
        AiMessageEntity turn = say(conversation, "Bocs, szerdán alszik itt.");

        run(user, turn, "[]");

        assertThat(llm.transcript.get()).contains("1. Zalán — shared_activity — Kedden nála alszik");
    }

    @Test
    void testExtract_shouldRetireTheNamedFact_whenTheUserOnlyWithdrawsIt() {
        UUID user = users.populateUser("plc-retract@test.local");
        PersonEntity zalan = people.createPerson(user, "Zalán");
        AiConversationEntity conversation = conversations.conversation(user);
        AiMessageEntity previous = say(conversation, "Zalán kedden nálam alszik.");
        PersonFactEntity wrong = seed(user, zalan.getId(), PersonFactEntity.KIND_SHARED_ACTIVITY,
                "Kedden nála alszik", previous.getId().toString());
        AiMessageEntity turn = say(conversation, "Bocs, szerdán alszik itt.");

        int saved = run(user, turn,
                "[{\"name\":\"Zalán\",\"kind\":\"shared_activity\",\"fact\":\"\",\"confidence\":\"high\","
                        + "\"modality\":\"asserted\",\"quote\":\"szerdán alszik itt\",\"replaces\":1,\"retract\":true}]");

        assertThat(saved).isZero();
        assertThat(active(wrong)).isFalse();
        assertThat(all(user, zalan)).hasSize(1);
    }

    @Test
    void testExtract_shouldRetireTheNamedFactAndSaveTheNewOne_whenReplaced() {
        UUID user = users.populateUser("plc-replace@test.local");
        PersonEntity zalan = people.createPerson(user, "Zalán");
        seed(user, zalan.getId(), PersonFactEntity.KIND_PREFERENCE, "Szereti a tengert", "old");
        PersonFactEntity other = seed(user, zalan.getId(), PersonFactEntity.KIND_PREFERENCE, "Szereti a hegyet", "old");
        AiMessageEntity turn = say(conversations.conversation(user), "Zalán már a tengert sem szereti.");

        int saved = run(user, turn,
                "[{\"name\":\"Zalán\",\"kind\":\"preference\",\"fact\":\"Nem szereti a tengert\","
                        + "\"confidence\":\"high\",\"modality\":\"asserted\",\"quote\":\"a tengert sem szereti\",\"replaces\":2}]");

        // the list is newest first: 1 = hegy, 2 = tenger
        assertThat(saved).isEqualTo(1);
        assertThat(all(user, zalan)).extracting(PersonFactEntity::getFactText, PersonFactEntity::isActive)
                .containsExactlyInAnyOrder(
                        org.assertj.core.groups.Tuple.tuple("Szereti a tengert", false),
                        org.assertj.core.groups.Tuple.tuple("Szereti a hegyet", true),
                        org.assertj.core.groups.Tuple.tuple("Nem szereti a tengert", true));
        assertThat(active(other)).isTrue();
    }

    @Test
    void testExtract_shouldIgnoreReplaces_whenTheNumberIsUnknownOrTheFactBelongsToAnotherPerson() {
        UUID user = users.populateUser("plc-foreign@test.local");
        PersonEntity zalan = people.createPerson(user, "Zalán");
        PersonEntity bori = people.createPerson(user, "Bori");
        PersonFactEntity zalanFact = seed(user, zalan.getId(), PersonFactEntity.KIND_PREFERENCE, "Szereti a tengert", "old");
        PersonFactEntity boriFact = seed(user, bori.getId(), PersonFactEntity.KIND_PREFERENCE, "Szereti a havat", "old");
        AiMessageEntity turn = say(conversations.conversation(user), "Zalán és Bori: Zalán szőke, Bori magas.");

        // numbers: 1 and 2 are the two listed facts; one belongs to Bori whichever way they are ordered
        run(user, turn, "[]");
        String list = llm.transcript.get();
        int boriNumber = list.indexOf("Bori — preference") < list.indexOf("Zalán — preference") ? 1 : 2;

        int saved = run(user, turn, "[{\"name\":\"Zalán\",\"kind\":\"preference\",\"fact\":\"Utálja a hideget\","
                + "\"confidence\":\"high\",\"modality\":\"asserted\",\"quote\":\"Zalán szőke\",\"replaces\":" + boriNumber + "},"
                + "{\"name\":\"Zalán\",\"kind\":\"sensitivity\",\"fact\":\"Érzékeny a zajra\","
                + "\"confidence\":\"high\",\"modality\":\"asserted\",\"quote\":\"Bori magas\",\"replaces\":99}]");

        assertThat(saved).isEqualTo(2);
        assertThat(active(boriFact)).isTrue();
        assertThat(active(zalanFact)).isTrue();
    }

    @Test
    void testExtract_shouldStillRetireTheOldFact_whenTheReplacementTextIsAlreadyVetoed() {
        UUID user = users.populateUser("plc-veto@test.local");
        PersonEntity zalan = people.createPerson(user, "Zalán");
        PersonFactEntity vetoed = seed(user, zalan.getId(), PersonFactEntity.KIND_PREFERENCE, "Nem szereti a tengert", "old");
        personFacts.undo(user, zalan.getId(), vetoed.getId());
        PersonFactEntity old = seed(user, zalan.getId(), PersonFactEntity.KIND_PREFERENCE, "Szereti a tengert", "old");
        AiMessageEntity turn = say(conversations.conversation(user), "Zalán nem szereti a tengert.");

        int saved = run(user, turn, "[{\"name\":\"Zalán\",\"kind\":\"preference\",\"fact\":\"Nem szereti a tengert\","
                + "\"confidence\":\"high\",\"modality\":\"asserted\",\"quote\":\"nem szereti a tengert\",\"replaces\":1}]");

        assertThat(saved).isZero();
        assertThat(active(old)).isFalse();
    }

    @Test
    void testExtract_shouldNotRetireAnything_whenTheTurnIsBlocked() {
        UUID user = users.populateUser("plc-gate@test.local");
        PersonEntity zalan = people.createPerson(user, "Zalán");
        PersonFactEntity old = seed(user, zalan.getId(), PersonFactEntity.KIND_PREFERENCE, "Szereti a tengert", "old");
        AiMessageEntity turn = say(conversations.conversation(user), "Zalán nem szereti a tengert.");
        turn.setExtractionBlocked(true);
        messageRepository.saveAndFlush(turn);

        int saved = run(user, turn, "[{\"name\":\"Zalán\",\"kind\":\"preference\",\"fact\":\"Nem szereti a tengert\","
                + "\"confidence\":\"high\",\"modality\":\"asserted\",\"quote\":\"nem szereti a tengert\",\"replaces\":1}]");

        assertThat(saved).isZero();
        assertThat(active(old)).isTrue();
    }

    @Test
    void testExtract_shouldKeepTheEarlierRelationshipState_whenTheNewOneNamesNoReplaces() {
        UUID user = users.populateUser("plc-volatile@test.local");
        PersonEntity zalan = people.createPerson(user, "Zalán");
        PersonFactEntity core = seed(user, zalan.getId(), PersonFactEntity.KIND_RELATIONSHIP_STATE,
                "Zalán a barátom", "old");
        AiMessageEntity turn = say(conversations.conversation(user),
                "Jegyezd meg, hogy Zalán az életem egyik legfontosabb része.");

        int saved = run(user, turn, "[{\"name\":\"Zalán\",\"kind\":\"relationship_state\","
                + "\"fact\":\"Zalán az életem egyik legfontosabb része\",\"confidence\":\"high\",\"modality\":\"asserted\"}]");

        assertThat(saved).isEqualTo(1);
        assertThat(active(core)).isTrue();
    }

    @Test
    void testServiceCapture_shouldStillRetireByKind_forTheLegacyCaller() {
        UUID user = users.populateUser("plc-legacy@test.local");
        PersonEntity zalan = people.createPerson(user, "Zalán");
        PersonFactEntity first = seed(user, zalan.getId(), PersonFactEntity.KIND_RELATIONSHIP_STATE, "Zalán a barátom", "old");

        seed(user, zalan.getId(), PersonFactEntity.KIND_RELATIONSHIP_STATE, "Zalán a párom", "old2");

        assertThat(active(first)).isFalse();
    }

    // ---- final review ----

    /** 4: a muted fact (include_in_prompt = false) is never sent to a model — not in EDDIGI TÉNYEK either. */
    @Test
    void testTranscript_shouldNotListAMutedFact() {
        UUID user = users.populateUser("plc-muted@test.local");
        PersonEntity zalan = people.createPerson(user, "Zalán");
        PersonFactEntity muted = seed(user, zalan.getId(), PersonFactEntity.KIND_PREFERENCE, "Szereti a kvarcot", "old");
        muted.setIncludeInPrompt(false);
        factRepository.saveAndFlush(muted);
        seed(user, zalan.getId(), PersonFactEntity.KIND_PREFERENCE, "Szereti a hegyet", "old");

        run(user, say(conversations.conversation(user), "Zalán ma jókedvű volt."), "[]");

        assertThat(llm.transcript.get()).contains("Szereti a hegyet").doesNotContain("kvarcot");
    }

    /** 6: one answer retires at most two facts, however many it names. */
    @Test
    void testExtract_shouldRetireAtMostTwoFactsPerTurn() {
        UUID user = users.populateUser("plc-cap@test.local");
        PersonEntity zalan = people.createPerson(user, "Zalán");
        seed(user, zalan.getId(), PersonFactEntity.KIND_PREFERENCE, "Szereti a tengert", "old");
        seed(user, zalan.getId(), PersonFactEntity.KIND_PREFERENCE, "Szereti a hegyet", "old");
        seed(user, zalan.getId(), PersonFactEntity.KIND_PREFERENCE, "Szereti a teát", "old");
        String retract = "{\"name\":\"Zalán\",\"kind\":\"preference\",\"fact\":\"\",\"confidence\":\"high\","
                + "\"modality\":\"asserted\",\"quote\":\"semmit sem szeret ezekből\",\"retract\":true,\"replaces\":";

        run(user, say(conversations.conversation(user), "Zalán már semmit sem szeret ezekből."),
                "[" + retract + "1}," + retract + "2}," + retract + "3}]");

        assertThat(all(user, zalan)).filteredOn(PersonFactEntity::isActive).hasSize(1);
    }

    /** 6: a replacement retires only a fact of its own kind — a preference never retires a sensitivity. */
    @Test
    void testExtract_shouldNotRetireAFactOfAnotherKind() {
        UUID user = users.populateUser("plc-kind@test.local");
        PersonEntity zalan = people.createPerson(user, "Zalán");
        PersonFactEntity sensitive = seed(user, zalan.getId(), PersonFactEntity.KIND_SENSITIVITY,
                "Érzékeny a munkájára", "old");

        int saved = run(user, say(conversations.conversation(user), "Zalán szereti a teát."),
                "[{\"name\":\"Zalán\",\"kind\":\"preference\",\"fact\":\"Szereti a teát\",\"confidence\":\"high\","
                        + "\"modality\":\"asserted\",\"quote\":\"szereti a teát\",\"replaces\":1}]");

        assertThat(saved).isEqualTo(1);
        assertThat(active(sensitive)).isTrue();
    }

    /** 6: „retract” means the corrected value is not to be stored — even when the model sends a text with it. */
    @Test
    void testExtract_shouldNotSaveTheTextOfARetraction() {
        UUID user = users.populateUser("plc-retract-text@test.local");
        PersonEntity zalan = people.createPerson(user, "Zalán");
        AiConversationEntity conversation = conversations.conversation(user);
        AiMessageEntity previous = say(conversation, "Zalán kedden nálam alszik.");
        PersonFactEntity wrong = seed(user, zalan.getId(), PersonFactEntity.KIND_SHARED_ACTIVITY,
                "Kedden nála alszik", previous.getId().toString());

        int saved = run(user, say(conversation, "Bocs, szerdán alszik itt."),
                "[{\"name\":\"Zalán\",\"kind\":\"shared_activity\",\"fact\":\"Szerdán nála alszik\","
                        + "\"confidence\":\"high\",\"modality\":\"asserted\",\"quote\":\"szerdán alszik itt\",\"replaces\":1,\"retract\":true}]");

        assertThat(saved).isZero();
        assertThat(active(wrong)).isFalse();
        assertThat(all(user, zalan)).extracting(PersonFactEntity::getFactText).containsExactly("Kedden nála alszik");
    }

    /** 7: one malformed optional field does not cost the turn's other person facts. */
    @Test
    void testExtract_shouldKeepTheOtherFacts_whenAnOptionalFieldIsMalformed() {
        UUID user = users.populateUser("plc-lenient@test.local");
        PersonEntity zalan = people.createPerson(user, "Zalán");
        PersonFactEntity old = seed(user, zalan.getId(), PersonFactEntity.KIND_PREFERENCE, "Szereti a tengert", "old");

        int saved = run(user, say(conversations.conversation(user), "Zalán szereti a teát és a kávét."),
                "[{\"name\":\"Zalán\",\"kind\":\"preference\",\"fact\":\"Szereti a teát\",\"confidence\":\"high\","
                        + "\"modality\":\"asserted\",\"replaces\":\"1.\",\"retract\":\"igen\"},"
                        + "{\"name\":\"Zalán\",\"kind\":\"preference\",\"fact\":\"Szereti a kávét\","
                        + "\"confidence\":\"high\",\"modality\":\"asserted\",\"replaces\":[1]}]");

        assertThat(saved).isEqualTo(2);
        assertThat(active(old)).as("an unreadable number names nothing").isTrue();
    }
    // Review 2026-12-27, B1 (mezo-r36n9.485.47): a stored fact is retired only on the user's own words. The model's
    // "replaces" alone is not evidence: it needs an explicit "asserted" and a quote that stands in this very message.

    @Test
    void testExtract_shouldNotRetireTheNamedFact_whenTheQuoteIsNotInTheUsersMessage() {
        UUID user = users.populateUser("plc-b1-quote@test.local");
        PersonEntity zalan = people.createPerson(user, "Zalán");
        PersonFactEntity kept = seed(user, zalan.getId(), PersonFactEntity.KIND_PREFERENCE, "Szereti a tengert", "old");
        AiMessageEntity turn = say(conversations.conversation(user), "Zalán holnap átjön vacsorára.");

        int saved = run(user, turn,
                "[{\"name\":\"Zalán\",\"kind\":\"preference\",\"fact\":\"\",\"confidence\":\"high\","
                        + "\"modality\":\"asserted\",\"quote\":\"már nem szereti a tengert\","
                        + "\"replaces\":1,\"retract\":true}]");

        assertThat(saved).isZero();
        assertThat(active(kept)).as("nothing he said withdraws it").isTrue();
    }

    @Test
    void testExtract_shouldNotRetireTheNamedFact_whenThereIsNoQuoteAtAll() {
        UUID user = users.populateUser("plc-b1-noquote@test.local");
        PersonEntity zalan = people.createPerson(user, "Zalán");
        PersonFactEntity kept = seed(user, zalan.getId(), PersonFactEntity.KIND_PREFERENCE, "Szereti a tengert", "old");
        AiMessageEntity turn = say(conversations.conversation(user), "Zalán holnap átjön vacsorára.");

        run(user, turn, "[{\"name\":\"Zalán\",\"kind\":\"preference\",\"fact\":\"\",\"confidence\":\"high\","
                + "\"modality\":\"asserted\",\"replaces\":1,\"retract\":true}]");

        assertThat(active(kept)).isTrue();
    }

    @Test
    void testExtract_shouldKeepTheOldFactAndStillSaveTheNewOne_whenTheModalityIsMissing() {
        UUID user = users.populateUser("plc-b1-modality@test.local");
        PersonEntity zalan = people.createPerson(user, "Zalán");
        PersonFactEntity kept = seed(user, zalan.getId(), PersonFactEntity.KIND_PREFERENCE, "Szereti a tengert", "old");
        AiMessageEntity turn = say(conversations.conversation(user), "Zalán szereti a hegyet.");

        int saved = run(user, turn,
                "[{\"name\":\"Zalán\",\"kind\":\"preference\",\"fact\":\"Szereti a hegyet\",\"confidence\":\"high\","
                        + "\"quote\":\"szereti a hegyet\",\"replaces\":1}]");

        assertThat(saved).as("the new fact is his own sentence: it is kept").isEqualTo(1);
        assertThat(active(kept)).as("an unlabelled item retires nothing").isTrue();
    }

}
