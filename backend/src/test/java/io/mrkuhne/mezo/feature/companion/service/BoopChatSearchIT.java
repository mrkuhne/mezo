package io.mrkuhne.mezo.feature.companion.service;

import static io.mrkuhne.mezo.support.populator.MemoryEmbeddingPopulator.axisVector;
import static io.mrkuhne.mezo.support.populator.MemoryEmbeddingPopulator.blendVector;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.ChatSearchHit;
import io.mrkuhne.mezo.api.dto.ChatSearchResponse;
import io.mrkuhne.mezo.api.dto.CreateConversationRequest;
import io.mrkuhne.mezo.feature.companion.memory.config.MemoryPlatformProperties;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryProvenanceEnvelope;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/** mezo-r36n9.315: Boop chat search — words and meaning. Fixtures are invented (built in-test). */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.companion.conversation.enabled=true")
class BoopChatSearchIT extends AbstractIntegrationTest {

    @Autowired ChatSearchService search;
    @Autowired ConversationService conversationService;
    @Autowired DatabasePopulator databasePopulator;
    @Autowired MemoryItemPopulator memoryItemPopulator;
    @Autowired MemoryPlatformProperties memoryProperties;
    @Autowired JdbcTemplate jdbc;

    private final OffsetDateTime base = OffsetDateTime.now().minusDays(3);
    private int clock;

    UUID user() {
        return databasePopulator.populateUser("search-" + UUID.randomUUID() + "@test.local");
    }

    UUID conversation(UUID user, String title) {
        return conversationService.create(user, CreateConversationRequest.builder()
                .channel(CreateConversationRequest.ChannelEnum.BOOP).title(title).build()).getId();
    }

    UUID message(UUID user, UUID conversation, String role, String content) {
        UUID id = UUID.randomUUID();
        jdbc.update("insert into ai_message (id, created_by, conversation_id, role, content, created_at) values (?,?,?,?,?,?)",
                id, user, conversation, role, content, base.plusMinutes(++clock));
        return id;
    }

    void turnMemory(UUID user, UUID assistantMessage, float[] vector) {
        var item = memoryItemPopulator.item(user, "chat_turn", assistantMessage, null, "turn", LocalDate.now(),
                new String[0], new String[0], MemoryProvenanceEnvelope.empty());
        memoryItemPopulator.vector(item, memoryProperties.servingEmbeddingVersion(), vector);
    }

    static List<ChatSearchHit> of(ChatSearchResponse r, ChatSearchHit.KindEnum kind) {
        return r.getHits().stream().filter(h -> h.getKind() == kind).toList();
    }

    @Test
    void testSearch_shouldFindWordIgnoringAccentsAndCase() {
        UUID user = user();
        UUID c = conversation(user, "Lábnap előtt");
        UUID knee = message(user, c, "user", "Guggolásnál a jobb térdem belső oldala fáj, főleg a mély pontban.");
        UUID sugar = message(user, c, "assistant", "A vércukor reggel 5,4 volt, ez rendben van.");

        var words = of(search.search(user, "TERDEM"), ChatSearchHit.KindEnum.WORD);
        assertThat(words).extracting(ChatSearchHit::getMessageId).containsExactly(knee);
        ChatSearchHit hit = words.getFirst();
        assertThat(hit.getConversationId()).isEqualTo(c);
        assertThat(hit.getRole()).isEqualTo(ChatSearchHit.RoleEnum.USER);
        var range = hit.getHighlights().getFirst();
        assertThat(hit.getSnippet().substring(range.get(0), range.get(1))).isEqualTo("térdem");

        assertThat(of(search.search(user, "vercukor"), ChatSearchHit.KindEnum.WORD))
                .extracting(ChatSearchHit::getMessageId).containsExactly(sugar);
    }

    /** mezo-r36n9.361: the SQL matches the Markdown-cleaned text the snippet shows, not the raw marks. */
    @Test
    void testSearch_shouldFindWordInsideMarkdownEmphasis() {
        UUID user = user();
        UUID c = conversation(user, "Jelölések");
        UUID bold = message(user, c, "assistant", "A **térd**em terhelése `ma` legyen kisebb.");

        var words = of(search.search(user, "térdem"), ChatSearchHit.KindEnum.WORD);
        assertThat(words).extracting(ChatSearchHit::getMessageId).containsExactly(bold);
        var range = words.getFirst().getHighlights().getFirst();
        assertThat(words.getFirst().getSnippet().substring(range.get(0), range.get(1))).isEqualTo("térdem");
    }

    @Test
    void testSearch_shouldReturnConversationHit_whenOnlyTitleMatches() {
        UUID user = user();
        UUID c = conversation(user, "Futócipő választás");
        message(user, c, "user", "Melyiket vegyem?");

        var words = of(search.search(user, "futocipo"), ChatSearchHit.KindEnum.WORD);
        assertThat(words).singleElement().satisfies(h -> {
            assertThat(h.getConversationId()).isEqualTo(c);
            assertThat(h.getMessageId()).isNull();
        });
    }

    @Test
    void testSearch_shouldNeverFindDeletedOrOtherUsersMessages() {
        UUID user = user();
        UUID other = user();
        UUID c = conversation(user, "Szál");
        UUID gone = message(user, c, "user", "zabkása reggelire");
        jdbc.update("update ai_message set is_deleted = true where id = ?", gone);
        UUID deletedConversation = conversation(user, "Törölt");
        message(user, deletedConversation, "user", "zabkása ebédre");
        jdbc.update("update ai_conversation set is_deleted = true where id = ?", deletedConversation);
        message(other, conversation(other, "Másé"), "user", "zabkása vacsorára");

        assertThat(search.search(user, "zabkása").getHits()).isEmpty();
    }

    @Test
    void testSearch_shouldMatchLikeWildcardsLiterally() {
        UUID user = user();
        UUID c = conversation(user, "Szál");
        UUID percent = message(user, c, "user", "Elértem a 100% teljesítést");
        message(user, c, "user", "100 gramm rizs");

        assertThat(of(search.search(user, "100%"), ChatSearchHit.KindEnum.WORD))
                .extracting(ChatSearchHit::getMessageId).containsExactly(percent);
        assertThat(search.search(user, "a_b").getHits()).isEmpty();
    }

    @Test
    void testSearch_shouldRejectTooShortOrTooLongQuery() {
        UUID user = user();
        assertThatThrownBy(() -> search.search(user, " a "))
                .isInstanceOfSatisfying(SystemRuntimeErrorException.class, e -> assertThat(e.getStatus()).isEqualTo(HttpStatus.BAD_REQUEST));
        assertThatThrownBy(() -> search.search(user, "x".repeat(201)))
                .isInstanceOfSatisfying(SystemRuntimeErrorException.class, e -> assertThat(e.getStatus()).isEqualTo(HttpStatus.BAD_REQUEST));
    }

    @Test
    void testSearch_shouldFindByMeaning_andLandOnTheQuestion() {
        UUID user = user();
        UUID c = conversation(user, "Futás után");
        UUID question = message(user, c, "user", "Mit csináljak, ha a lépcsőn lefelé szúr a lábam?");
        UUID answer = message(user, c, "assistant", "Pihentesd pár napig, és figyeld, változik-e.");
        turnMemory(user, answer, axisVector(0));
        UUID far = message(user, c, "assistant", "Holnap esőt mondanak.");
        turnMemory(user, far, axisVector(5));

        var response = search.search(user, "[fake-embed:1] ízületi fájdalom");
        assertThat(response.getMeaningSkipped()).isFalse();
        var meaning = of(response, ChatSearchHit.KindEnum.MEANING);
        assertThat(meaning).extracting(ChatSearchHit::getMessageId).containsExactly(question);
        assertThat(meaning.getFirst().getHighlights()).isEmpty();
    }

    @Test
    void testSearch_shouldPointAtAnswer_whenTurnHasNoQuestion() {
        UUID user = user();
        UUID c = conversation(user, "Reggel");
        UUID opener = message(user, c, "assistant", "Jó reggelt! Hogy aludtál?");
        turnMemory(user, opener, blendVector(0, 1));

        assertThat(of(search.search(user, "[fake-embed:1] alvás"), ChatSearchHit.KindEnum.MEANING))
                .extracting(ChatSearchHit::getMessageId).containsExactly(opener);
    }

    @Test
    void testSearch_shouldNotRepeatWordHitAsMeaningHit() {
        UUID user = user();
        UUID c = conversation(user, "Szál");
        // the fake embedder reads its vector from the query text, so the word part must match that text too
        UUID question = message(user, c, "user", "Fáj a [fake-embed:1] térdem guggolásnál");
        UUID answer = message(user, c, "assistant", "Csökkentsd a mélységet.");
        turnMemory(user, answer, axisVector(0));

        var response = search.search(user, "[fake-embed:1] térdem");
        assertThat(of(response, ChatSearchHit.KindEnum.WORD)).extracting(ChatSearchHit::getMessageId).containsExactly(question);
        assertThat(of(response, ChatSearchHit.KindEnum.MEANING)).isEmpty();
    }

    @Test
    void testSearch_shouldReturnWordHitsOnly_whenEmbeddingFails() {
        UUID user = user();
        UUID c = conversation(user, "Szál");
        UUID hit = message(user, c, "user", "fake-embed-fail teszt szöveg");

        var response = search.search(user, "[fake-embed-fail]");
        assertThat(response.getMeaningSkipped()).isTrue();
        var plain = search.search(user, "teszt szöveg");
        assertThat(of(plain, ChatSearchHit.KindEnum.WORD)).extracting(ChatSearchHit::getMessageId).containsExactly(hit);
    }

    @Test
    void testSearch_shouldCutFarAndDeletedMeaningHits() {
        UUID user = user();
        UUID c = conversation(user, "Szál");
        UUID far = message(user, c, "assistant", "Holnap esőt mondanak.");
        turnMemory(user, far, axisVector(3));
        UUID deletedAnswer = message(user, c, "assistant", "Ez a válasz törölve lett.");
        turnMemory(user, deletedAnswer, axisVector(0));
        jdbc.update("update ai_message set is_deleted = true where id = ?", deletedAnswer);
        UUID gone = conversation(user, "Törölt");
        UUID inGone = message(user, gone, "assistant", "Törölt beszélgetés válasza.");
        turnMemory(user, inGone, axisVector(0));
        jdbc.update("update ai_conversation set is_deleted = true where id = ?", gone);

        var response = search.search(user, "[fake-embed:1] bármi");
        assertThat(response.getMeaningSkipped()).isFalse();
        assertThat(of(response, ChatSearchHit.KindEnum.MEANING)).isEmpty();
    }
}
