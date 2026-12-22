package io.mrkuhne.mezo.feature.companion.usermodel.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.clearInvocations;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;

import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.memory.dto.ConsumerPolicy;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryContextItem;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryRequest;
import io.mrkuhne.mezo.feature.companion.memory.repository.KnowledgeFactRetrievalQuery;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryContextService;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.companion.service.ForgetService;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.companion.service.history.FactHistoryService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * mezo-r36n9.485.27: with {@code user-model} on a chat turn composes the picture ONCE, on its own thread — the stable
 * block, the question's detail and the recall's allowed facts come from that one composition — and the fact recall is
 * restricted inside its query. Invented examples only.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true",
    "mezo.companion.conversation.enabled=true",
    "mezo.companion.memory-platform.serving-mode=NEW",
    "mezo.companion.memory-platform.execution.retriever-timeout-ms=5000",
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.user-model=true",
    "mezo.companion.atlas.change-history=true"
})
class UserModelTurnIT extends AbstractIntegrationTest {

    /** About food, so the training observation is outside the question's detail; it names the observation's words. */
    private static final String QUESTION = "Mit egyek ebédre két nappal a verseny után?";
    private static final String WEAK = "Guggolás után két nappal fáradtabb.";

    @MockitoSpyBean private KnowledgeFactService facts;
    @MockitoSpyBean private FactHistoryService history;
    @Autowired private ChatService chat;
    @Autowired private MemoryContextService memory;
    @Autowired private UserModelService userModel;
    @Autowired private KnowledgeFactRetrievalQuery query;
    @Autowired private KnowledgeFactRepository factRepository;
    @Autowired private ForgetService forget;
    @Autowired private KnowledgeFactPopulator factPopulator;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private DatabasePopulator users;
    @Autowired private OwnerToday ownerToday;
    @Autowired private TransactionTemplate tx;

    @Test
    void testChatTurn_shouldComposeThePictureOnce() {
        UUID user = users.populateUser("um-turn-once@example.com");
        KnowledgeFactEntity weak = reserveFact(user);
        UUID conversation = conversations.conversation(user).getId();
        String compact = userModel.compactBlock(user, true);
        clearInvocations(facts, history);

        ChatService.PreparedTurn turn = turn(user, conversation);

        verify(facts, times(1)).rankedPromptFacts(user);
        verify(history, times(1)).historiesOf(eq(user), any());
        assertThat(turn.systemPrompt()).contains(compact);
        assertThat(recalledIds(turn)).contains(weak.getId());
    }

    @Test
    void testTurnPicture_shouldEqualTheSeparateProjections() {
        UUID user = users.populateUser("um-turn-same@example.com");
        reserveFact(user);
        String training = "Milyen edzés legyen holnap?";

        for (String question : List.of(QUESTION, training, "Szia, mi újság?")) {
            UserModelService.TurnPicture picture = userModel.forTurn(user, question);
            assertThat(picture.compactBlock()).isEqualTo(userModel.compactBlock(user, true));
            assertThat(picture.detailBlock()).isEqualTo(userModel.detailBlock(user, question));
            assertThat(picture.promptFactIds()).isEqualTo(userModel.promptFactIds(user, question));
            assertThat(picture.recallableFactIds()).isEqualTo(userModel.recallableFactIds(user, question));
        }
        assertThat(userModel.forTurn(user, training).detailBlock()).contains(WEAK);
    }

    @Test
    void testChatTurn_shouldNotRecallAFactForgottenInTheSameTransaction() {
        UUID user = users.populateUser("um-turn-forget@example.com");
        KnowledgeFactEntity weak = reserveFact(user);
        UUID conversation = conversations.conversation(user).getId();

        // the recall runs on a pool thread and still sees the committed (not yet forgotten) row
        ChatService.PreparedTurn turn = tx.execute(status -> {
            forget.forgetFact(user, weak.getId());
            factRepository.flush();
            return turn(user, conversation);
        });

        assertThat(recalledIds(turn)).doesNotContain(weak.getId());
        assertThat(turn.turnContext()).doesNotContain(WEAK);
    }

    @Test
    void testRecallWithoutAComposedPicture_shouldComposeItOnceBeforeTheFanOut() {
        UUID user = users.populateUser("um-turn-bare@example.com");
        KnowledgeFactEntity weak = reserveFact(user);
        UUID conversation = conversations.conversation(user).getId();
        clearInvocations(facts);

        var context = memory.retrieve(new MemoryRequest(user, ConsumerPolicy.CHAT_AMBIENT, QUESTION, List.of(),
                ownerToday.today(), 12000, conversation, false));

        verify(facts, times(1)).rankedPromptFacts(user);
        assertThat(context.items()).extracting(MemoryContextItem::sourceId).contains(weak.getId());
    }

    @Test
    void testFactSearch_shouldCountOnlyTheAllowedFactsAgainstItsLimit() {
        UUID user = users.populateUser("um-turn-query@example.com");
        for (int i = 0; i < 5; i++) {
            observed(user, "Verseny után két nappal ebédre levest eszik, " + i + ". alkalom.", "fuel", 5);
        }
        KnowledgeFactEntity weak = observed(user, WEAK, "train", 0);

        assertThat(query.search(user, QUESTION, ownerToday.today(), 1, Set.of(weak.getId())))
                .extracting(KnowledgeFactRetrievalQuery.Hit::id).containsExactly(weak.getId());
        assertThat(query.search(user, QUESTION, ownerToday.today(), 50, Set.of())).isEmpty();
        assertThat(query.search(user, QUESTION, ownerToday.today(), 50)).hasSize(6);
    }

    @Test
    void testFactSearch_shouldReturnAnAllowedFactAsTheConflictPeerOfAFactOutsideTheAllowedSet() {
        UUID user = users.populateUser("um-turn-peer@example.com");
        KnowledgeFactEntity inPrompt = observed(user, WEAK, "train", 5);
        KnowledgeFactEntity peer = observed(user, "Zzz.", "train", 0);
        peer.setConflictsWith(inPrompt.getId());
        factRepository.saveAndFlush(peer);

        assertThat(query.search(user, QUESTION, ownerToday.today(), 10, Set.of(peer.getId())))
                .singleElement().satisfies(hit -> {
                    assertThat(hit.id()).isEqualTo(peer.getId());
                    assertThat(hit.conflicting()).isTrue();
                });
    }

    private ChatService.PreparedTurn turn(UUID user, UUID conversation) {
        return chat.prepareTurn(user, conversation, SendMessageRequest.builder().content(QUESTION).build());
    }

    private static List<UUID> recalledIds(ChatService.PreparedTurn turn) {
        return turn.recalled() == null ? List.of()
                : turn.recalled().items().stream().map(item -> item.refId()).toList();
    }

    /** Twelve strong observations fill the compact picture; the returned weak one stays in the reserve. */
    private KnowledgeFactEntity reserveFact(UUID user) {
        for (int i = 0; i < 12; i++) {
            observed(user, "Erős megfigyelés a " + i + ". egészségmintáról, jól elkülönülő szöveggel.", "health", 5);
        }
        return observed(user, WEAK, "train", 0);
    }

    private KnowledgeFactEntity observed(UUID user, String text, String category, int reinforcement) {
        return factPopulator.fact(user, text, category, reinforcement, true, KnowledgeFactEntity.SOURCE_PATTERN);
    }
}
