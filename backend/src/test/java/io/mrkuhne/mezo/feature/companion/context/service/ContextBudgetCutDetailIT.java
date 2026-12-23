package io.mrkuhne.mezo.feature.companion.context.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.companion.usermodel.service.UserModelService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 4.1 (mezo-r36n9.485.12): an observation the budget cut from the picture's detail is not lost — the recall may
 * bring it back in the same turn, and so may the search tool. Invented examples only.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true",
    "mezo.companion.conversation.enabled=true",
    "mezo.companion.memory-platform.serving-mode=NEW",
    "mezo.companion.memory-platform.execution.retriever-timeout-ms=5000",
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.user-model=true",
    "mezo.companion.atlas.context-budget=true",
    "mezo.companion.atlas.context-limits.personal-chars=1"
})
class ContextBudgetCutDetailIT extends AbstractIntegrationTest {

    private static final String QUESTION = "Milyen edzés legyen, ha guggolás után két nappal fáradtabb vagyok?";
    private static final String CUT = "Guggolás után két nappal fáradtabb.";

    @Autowired private ChatService chat;
    @Autowired private UserModelService userModel;
    @Autowired private KnowledgeFactPopulator facts;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private DatabasePopulator users;

    @Test
    void testTurn_shouldRecallTheObservationTheBudgetCutFromTheDetail() {
        UUID user = users.populateUser("ctx-cut@example.com");
        for (int i = 0; i < 12; i++) {
            observed(user, "Erős megfigyelés a " + i + ". egészségmintáról, jól elkülönülő szöveggel.", "health", 5);
        }
        KnowledgeFactEntity cut = observed(user, CUT, "train", 0);
        UUID conversation = conversations.conversation(user).getId();
        assertThat(userModel.forTurn(user, QUESTION).detailBlock()).contains(CUT);

        ChatService.PreparedTurn turn = chat.prepareTurn(user, conversation,
                SendMessageRequest.builder().content(QUESTION).build());

        assertThat(turn.manifest().blocks()).noneMatch(block -> block.name().equals("detail") && block.chars() > 0);
        assertThat(turn.turnContext()).containsOnlyOnce(CUT);
        assertThat(turn.recalled().items()).extracting(item -> item.refId()).contains(cut.getId());
        assertThat(userModel.recallableFactIds(user, QUESTION)).as("the search tool").contains(cut.getId());
    }

    private KnowledgeFactEntity observed(UUID user, String text, String category, int reinforcement) {
        return facts.fact(user, text, category, reinforcement, true, KnowledgeFactEntity.SOURCE_PATTERN);
    }
}
