package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AboutMeResponse;
import io.mrkuhne.mezo.api.dto.PeopleResponse;
import io.mrkuhne.mezo.api.dto.PersonFactResponse;
import io.mrkuhne.mezo.api.dto.PersonResponse;
import io.mrkuhne.mezo.api.dto.TurnMemoryResponse;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.service.ChatForgetService;
import io.mrkuhne.mezo.feature.people.entity.PersonEntity;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import io.mrkuhne.mezo.feature.people.repository.PersonFactRepository;
import io.mrkuhne.mezo.feature.people.service.PersonFactService;
import io.mrkuhne.mezo.feature.people.service.PersonFactService.PersonFactCapture;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/** mezo-r36n9.485.52: what Atlas let go about a person is said, and can be brought back. Invented people only. */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {"mezo.people.way-back=true", "mezo.companion.atlas.forget-v2=true"})
class PersonFactWayBackIT extends ApiIntegrationTest {

    private static final String OLD = "Szereti a tengert";
    private static final String NEW = "Már nem szereti a tengert";

    @Autowired private PersonFactService facts;
    @Autowired private PersonFactRepository repository;
    @Autowired private PersonPopulator people;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private ChatForgetService chatForget;
    @Autowired private AppUserRepository users;
    @Autowired private OwnerProperties ownerProperties;

    private UUID owner;
    private PersonEntity anna;
    private AiConversationEntity chat;

    @BeforeEach
    void setUp() {
        owner = users.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
        anna = people.createPerson(owner, "Anna");
        chat = conversations.conversation(owner);
    }

    private AiMessageEntity say(String text) {
        return messages.message(chat, AiMessageEntity.ROLE_USER, text);
    }

    private PersonFactEntity learn(String ref, String kind, String text) {
        return facts.capture(owner, PersonFactEntity.SOURCE_CHAT_TURN, ref,
            List.of(new PersonFactCapture(anna.getId(), kind, text, "high")), true).getFirst();
    }

    private PersonFactEntity preference(String ref, String text) {
        return learn(ref, PersonFactEntity.KIND_PREFERENCE, text);
    }

    /** The chat names {@code old} as replaced by {@code text}, or as withdrawn when {@code text} is null. */
    private void correct(String ref, PersonFactEntity old, String text) {
        facts.capture(owner, PersonFactEntity.SOURCE_CHAT_TURN, ref,
            List.of(new PersonFactCapture(anna.getId(), old.getKind(), text, "high", old.getId())), true);
    }

    private void night(String day, String text) {
        facts.capture(owner, PersonFactEntity.SOURCE_NIGHTLY_DAY, day, List.of(
            new PersonFactCapture(anna.getId(), PersonFactEntity.KIND_RELATIONSHIP_STATE, text, "medium")));
    }

    private PersonFactEntity row(PersonFactEntity f) {
        return repository.findById(f.getId()).orElseThrow();
    }

    private PersonResponse annaOnThePage() {
        return getForBody("/api/people", ownerAuthHeaders(), HttpStatus.OK, PeopleResponse.class).getPersons().stream()
            .filter(p -> p.getId().equals(anna.getId())).findFirst().orElseThrow();
    }

    private TurnMemoryResponse noteUnder(AiMessageEntity message) {
        return getForBody("/api/companion/conversation/" + chat.getId() + "/turn-memory?messageId=" + message.getId(),
            ownerAuthHeaders(), HttpStatus.OK, TurnMemoryResponse.class);
    }

    private String restorePath(PersonFactEntity f) {
        return "/api/people/" + anna.getId() + "/facts/" + f.getId() + "/restore";
    }

    private PersonFactResponse restore(PersonFactEntity f) {
        return postForBody(restorePath(f), null, ownerAuthHeaders(), HttpStatus.OK, PersonFactResponse.class);
    }

    private void restoreRefused(PersonFactEntity f) {
        postForBody(restorePath(f), null, ownerAuthHeaders(), HttpStatus.CONFLICT, String.class);
    }

    @Test
    void testReplaced_shouldBeSaidInTheChatAndOnThePage_withWhatStandsInItsPlace() {
        PersonFactEntity old = preference("earlier", OLD);
        AiMessageEntity message = say("Anna már nem szereti a tengert");
        correct(message.getId().toString(), old, NEW);

        assertThat(noteUnder(message).getLetGo()).singleElement().satisfies(f -> {
            assertThat(f.getText()).isEqualTo(OLD);
            assertThat(f.getPersonName()).isEqualTo("Anna");
        });
        PersonResponse page = annaOnThePage();
        assertThat(page.getFacts()).extracting(PersonFactResponse::getFactText).containsExactly(NEW);
        assertThat(page.getLetGoFacts()).singleElement().satisfies(f -> {
            assertThat(f.getFactText()).isEqualTo(OLD);
            assertThat(f.getRetiredHow()).isEqualTo("replaced");
            assertThat(f.getRetiredAt()).isNotNull();
            assertThat(f.getReplacedByText()).isEqualTo(NEW);
        });
        assertThat(facts.promptFacts(owner, List.of(anna.getId()))).extracting(PersonFactEntity::getFactText)
            .containsExactly(NEW); // it is shown to him, never to the model
    }

    @Test
    void testRetracted_shouldBeSaid_evenWhenNothingNewWasLearned() {
        PersonFactEntity old = preference("earlier", OLD);
        AiMessageEntity message = say("Ez Annáról nem igaz");
        correct(message.getId().toString(), old, null);

        TurnMemoryResponse note = noteUnder(message);
        assertThat(note.getLearned()).isEmpty();
        assertThat(note.getLetGo()).hasSize(1);
        assertThat(row(old).getRetiredHow()).isEqualTo(PersonFactEntity.RETIRED_RETRACTED);
    }

    @Test
    void testRestore_shouldCountAgain_keepTheNewOne_andLeaveBothLists() {
        PersonFactEntity old = preference("earlier", OLD);
        AiMessageEntity message = say("Anna már nem szereti a tengert");
        correct(message.getId().toString(), old, NEW);

        assertThat(restore(old).getActive()).isTrue();
        assertThat(restore(old).getActive()).isTrue(); // a second tap

        assertThat(facts.promptFacts(owner, List.of(anna.getId()))).extracting(PersonFactEntity::getFactText)
            .containsExactlyInAnyOrder(OLD, NEW);
        assertThat(annaOnThePage().getLetGoFacts()).isNullOrEmpty();
        assertThat(noteUnder(message).getLetGo()).isNullOrEmpty();
    }

    @Test
    void testRestore_shouldBeRefused_whenHeTookItBack_orNobodyKnowsWhyItIsOff_orATwinIsActive() {
        PersonFactEntity his = preference("a", "Gitározik");
        facts.undo(owner, anna.getId(), his.getId());
        PersonFactEntity unknown = preference("b", "Biciklizik");
        unknown.setActive(false);
        repository.saveAndFlush(unknown);
        PersonFactEntity twin = preference("c", "Teát iszik");
        correct("d", twin, "Kávét iszik");
        PersonFactEntity newer = repository.findById(row(twin).getReplacedById()).orElseThrow();
        facts.update(owner, anna.getId(), newer.getId(), null, "teát  iszik");

        restoreRefused(his);
        restoreRefused(unknown);
        restoreRefused(twin);
        assertThat(annaOnThePage().getLetGoFacts()).extracting(PersonFactResponse::getFactText)
            .containsExactly("Teát iszik");
    }

    @Test
    void testRestore_shouldBe404_forAnotherPersonsFact() {
        PersonFactEntity old = preference("earlier", OLD);
        correct("x", old, NEW);
        PersonEntity other = people.createPerson(owner, "Bori");
        postForBody("/api/people/" + other.getId() + "/facts/" + old.getId() + "/restore", null, ownerAuthHeaders(),
            HttpStatus.NOT_FOUND, String.class);
    }

    @Test
    void testNightlyRenewal_shouldBeListed_andLeaveAloneWhatHeBroughtBack() {
        night("2026-11-01", "Összevesztek");
        night("2026-11-02", "Kibékültek");
        PersonFactEntity first = repository.findByCreatedByAndDeletedFalse(owner).stream()
            .filter(f -> f.getFactText().equals("Összevesztek")).findFirst().orElseThrow();
        assertThat(annaOnThePage().getLetGoFacts()).singleElement()
            .satisfies(f -> assertThat(f.getReplacedByText()).isEqualTo("Kibékültek"));

        restore(first);
        night("2026-11-03", "Együtt nyaralnak");

        assertThat(facts.byPerson(owner, anna.getId())).extracting(PersonFactEntity::getFactText)
            .containsExactlyInAnyOrder("Összevesztek", "Együtt nyaralnak");
        correct("later", row(first), "Jóban vannak"); // what he says himself still replaces it
        assertThat(row(first).isActive()).isFalse();
    }

    @Test
    void testForget_shouldTakeTheWayBackAway_whenItsOwnMessageIsForgotten() {
        AiMessageEntity source = say("Anna szereti a tengert");
        PersonFactEntity old = preference(source.getId().toString(), OLD);
        correct("another", old, NEW);

        chatForget.forgetAll(owner, chat.getId(), null);

        assertThat(annaOnThePage().getLetGoFacts()).isNullOrEmpty();
        restoreRefused(old);
    }

    @Test
    void testForgetALetGoFact_shouldBeForGood() {
        PersonFactEntity old = preference("earlier", OLD);
        correct("x", old, NEW);

        deleteAndExpect("/api/people/" + anna.getId() + "/facts/" + old.getId(), ownerAuthHeaders(), HttpStatus.NO_CONTENT);

        assertThat(annaOnThePage().getLetGoFacts()).isNullOrEmpty();
        restoreRefused(old);
    }

    private UUID copyAboutMe(PersonFactEntity f) {
        return postForBody("/api/companion/turn-memory/person-fact/" + f.getId() + "/about-me", null, ownerAuthHeaders(),
            HttpStatus.OK, AboutMeResponse.class).getAboutMeFactId();
    }

    private PersonFactEntity byText(String text) {
        return repository.findByCreatedByAndDeletedFalse(owner).stream()
            .filter(f -> f.getFactText().equals(text)).findFirst().orElseThrow();
    }

    @Test
    void testForgettingTheAboutMeCopy_shouldCloseItsOrigin_evenWhenTheNightLetItGo() {
        night("2026-11-01", "Összevesztek");
        PersonFactEntity first = byText("Összevesztek");
        UUID copy = copyAboutMe(first);
        night("2026-11-02", "Kibékültek");
        assertThat(annaOnThePage().getLetGoFacts()).hasSize(1);

        deleteAndExpect("/api/companion/fact/" + copy, ownerAuthHeaders(), HttpStatus.NO_CONTENT);

        assertThat(annaOnThePage().getLetGoFacts()).isNullOrEmpty();
        restoreRefused(first);
    }

    @Test
    void testForgettingOneFact_shouldKeepTheWayBackOfAnotherFromTheSameMessage() {
        String source = say("Anna szereti a tengert és gitározik").getId().toString();
        PersonFactEntity sea = preference(source, OLD);
        PersonFactEntity guitar = preference(source, "Gitározik");
        correct("x", sea, NEW);
        correct("y", guitar, null);

        deleteAndExpect("/api/people/" + anna.getId() + "/facts/" + sea.getId(), ownerAuthHeaders(), HttpStatus.NO_CONTENT);

        assertThat(annaOnThePage().getLetGoFacts()).extracting(PersonFactResponse::getFactText).containsExactly("Gitározik");
        assertThat(restore(guitar).getActive()).isTrue();
    }

    @Test
    void testForgettingTheNewerFact_shouldTakeItsWordsOffTheOldOne() {
        PersonFactEntity old = preference("earlier", OLD);
        correct("x", old, NEW);

        deleteAndExpect("/api/people/" + anna.getId() + "/facts/" + byText(NEW).getId(), ownerAuthHeaders(), HttpStatus.NO_CONTENT);

        assertThat(annaOnThePage().getLetGoFacts()).singleElement()
            .satisfies(f -> assertThat(f.getReplacedByText()).isNull());
    }

    @Test
    void testReplacedBySomethingKnownAlready_shouldNameIt_andByATakenBackOne_shouldCountAsWithdrawn() {
        PersonFactEntity known = preference("a", "Kávét iszik");
        PersonFactEntity tea = preference("b", "Teát iszik");
        correct("c", tea, "Kávét iszik");
        PersonFactEntity his = preference("d", "Gitározik");
        facts.undo(owner, anna.getId(), his.getId());
        PersonFactEntity piano = preference("e", "Zongorázik");
        correct("f", piano, "Gitározik");

        assertThat(row(tea).getReplacedById()).isEqualTo(known.getId());
        assertThat(row(piano).getRetiredHow()).isEqualTo(PersonFactEntity.RETIRED_RETRACTED);
    }

    @Test
    void testNightlyRenewals_shouldNotPushOutWhatAMessageLetGo() {
        PersonFactEntity guitar = preference("a", "Gitározik");
        correct("b", guitar, null);
        for (int day = 10; day < 22; day++) {
            night("2026-11-" + day, "Állapot " + day);
        }

        assertThat(annaOnThePage().getLetGoFacts()).hasSize(6).extracting(PersonFactResponse::getFactText)
            .contains("Gitározik", "Állapot 20").doesNotContain("Állapot 10");
    }

    @Test
    void testRemember_shouldClearTheReason() {
        PersonFactEntity old = preference("a", OLD);
        correct("b", old, null);
        facts.capture(owner, PersonFactEntity.SOURCE_CHAT_TURN, "c", List.of(new PersonFactCapture(
            anna.getId(), old.getKind(), OLD, "high", null, true)), true);

        assertThat(row(old).isActive()).isTrue();
        assertThat(row(old).getRetiredHow()).isNull();
        assertThat(annaOnThePage().getLetGoFacts()).isNullOrEmpty();
    }
}
