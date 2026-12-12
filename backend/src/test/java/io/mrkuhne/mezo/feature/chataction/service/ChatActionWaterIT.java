package io.mrkuhne.mezo.feature.chataction.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.ChatAction;
import io.mrkuhne.mezo.feature.chataction.entity.ChatActionEntity;
import io.mrkuhne.mezo.feature.chataction.repository.ChatActionRepository;
import io.mrkuhne.mezo.feature.companion.service.ConversationService;
import io.mrkuhne.mezo.feature.companion.service.TurnPlanner;
import io.mrkuhne.mezo.feature.meal.service.WaterLogService;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.Executors;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

/** The whole life of a card, on the simplest type. */
class ChatActionWaterIT extends AbstractChatActionIT {

    @MockitoSpyBean private TurnPlanner planner;

    @Autowired private WaterLogService water;
    @Autowired private ConversationService conversationService;
    @Autowired private ChatActionRepository repository;

    private static final String HALF_LITRE = "propose_water {\"amountMl\":500}";

    private UUID user() {
        return users.populateUser("card-" + UUID.randomUUID() + "@test.local");
    }

    @Test
    void testTurn_shouldShowCardAndWriteNothing_whenWaterIsProposed() {
        UUID user = user();
        var conversation = conversations.conversation(user);

        var answer = turn(user, conversation, "Ittam fél liter vizet.", HALF_LITRE);

        assertThat(answer.getActions()).singleElement().satisfies(a -> {
            assertThat(a.getType()).isEqualTo("water");
            assertThat(a.getStatus()).isEqualTo("pending");
            assertThat(a.getPayload()).containsEntry("amountMl", 500).containsEntry("dayTotalMl", 0);
            assertThat(a.getUndoUntil()).isNull();
        });
        assertThat(water.sumForDay(user, today.today())).isZero();
        assertThat(conversationService.listMessages(user, conversation.getId()).getLast().getActions())
            .extracting(ChatAction::getId).containsExactly(answer.getActions().getFirst().getId());
    }

    @Test
    void testTurn_shouldShowNoCard_whenAmountIsInvalid() {
        UUID user = user();
        var answer = turn(user, conversations.conversation(user), "Ittam.", "propose_water {\"amountMl\":0}");
        assertThat(answer.getActions()).isEmpty();
    }

    @Test
    void testConfirm_shouldWriteOnceAndUndoShouldTakeItBack_whenTappedTwice() {
        UUID user = user();
        ChatAction card = propose(user, "propose_water", "{\"amountMl\":500}");

        ChatAction done = actions.confirm(user, card.getId(), null);
        ChatAction again = actions.confirm(user, card.getId(), null);

        assertThat(done.getStatus()).isEqualTo("done");
        assertThat(done.getUndoUntil()).isNotNull();
        assertThat(again.getExecutedAt()).isEqualTo(done.getExecutedAt());
        assertThat(water.sumForDay(user, today.today())).isEqualTo(500);

        assertThat(actions.undo(user, card.getId()).getStatus()).isEqualTo("undone");
        assertThat(actions.undo(user, card.getId()).getStatus()).isEqualTo("undone");
        assertThat(actions.confirm(user, card.getId(), null).getStatus()).isEqualTo("undone");
        assertThat(water.sumForDay(user, today.today())).isZero();
    }

    @Test
    void testConfirm_shouldWriteOnce_whenTappedAtTheSameMoment() throws Exception {
        UUID user = user();
        ChatAction card = propose(user, "propose_water", "{\"amountMl\":500}");
        Callable<ChatAction> tap = () -> actions.confirm(user, card.getId(), null);
        try (var pool = Executors.newFixedThreadPool(4)) {
            for (var f : pool.invokeAll(List.of(tap, tap, tap, tap))) {
                assertThat(f.get().getStatus()).isEqualTo("done");
            }
        }
        assertThat(water.sumForDay(user, today.today())).isEqualTo(500);
    }

    @Test
    void testConfirm_shouldWriteTheEditedAmount_whenTheCardWasEdited() {
        UUID user = user();
        ChatAction card = propose(user, "propose_water", "{\"amountMl\":500}");

        assertThatThrownBy(() -> actions.confirm(user, card.getId(), Map.of("amountMl", -3)))
            .isInstanceOf(SystemRuntimeErrorException.class);
        ChatAction done = actions.confirm(user, card.getId(), Map.of("amountMl", 300));

        assertThat(done.getPayload()).containsEntry("amountMl", 300);
        assertThat(water.sumForDay(user, today.today())).isEqualTo(300);
    }

    @Test
    void testConfirm_shouldNotWrite_whenTheCardExpired() {
        UUID user = user();
        ChatAction card = propose(user, "propose_water", "{\"amountMl\":500}");
        ChatActionEntity row = repository.findById(card.getId()).orElseThrow();
        row.setExpiresAt(today.now().minusSeconds(1));
        repository.saveAndFlush(row);

        assertThat(actions.confirm(user, card.getId(), null).getStatus()).isEqualTo("expired");
        assertThat(water.sumForDay(user, today.today())).isZero();
    }

    @Test
    void testUndo_shouldRefuse_whenTheWindowPassed() {
        UUID user = user();
        ChatAction card = propose(user, "propose_water", "{\"amountMl\":500}");
        actions.confirm(user, card.getId(), null);
        ChatActionEntity row = repository.findById(card.getId()).orElseThrow();
        row.setExecutedAt(today.now().minus(Duration.ofHours(25)));
        repository.saveAndFlush(row);

        assertThatThrownBy(() -> actions.undo(user, card.getId())).hasMessage(ChatActionErrors.UNDO_EXPIRED);
        assertThat(water.sumForDay(user, today.today())).isEqualTo(500);
    }

    @Test
    void testConfirm_shouldBeNotFound_whenTheCardIsSomeoneElses() {
        UUID owner = user();
        UUID other = user();
        ChatAction card = propose(owner, "propose_water", "{\"amountMl\":500}");
        assertThatThrownBy(() -> actions.confirm(other, card.getId(), null)).hasMessage("RESOURCE_NOT_FOUND");
        assertThatThrownBy(() -> actions.undo(other, card.getId())).hasMessage("RESOURCE_NOT_FOUND");
        assertThatThrownBy(() -> actions.dismiss(other, card.getId())).hasMessage("RESOURCE_NOT_FOUND");
        assertThat(water.sumForDay(owner, today.today())).isZero();
    }

    @Test
    void testDismiss_shouldKeepTheCardTappable_whenTheOwnerChangesTheirMind() {
        UUID user = user();
        ChatAction card = propose(user, "propose_water", "{\"amountMl\":500}");
        assertThat(actions.dismiss(user, card.getId()).getStatus()).isEqualTo("dismissed");
        assertThat(actions.confirm(user, card.getId(), null).getStatus()).isEqualTo("done");
        assertThat(actions.dismiss(user, card.getId()).getStatus()).isEqualTo("done");
    }

    @Test
    void testTurn_shouldReplaceOnlyTheCorrectedCard_whenBoopIsCorrected() {
        UUID user = user();
        var conversation = conversations.conversation(user);
        var first = turn(user, conversation, "Fél liter.", HALF_LITRE).getActions().getFirst();
        var second = turn(user, conversation, "És még egy pohár.", "propose_water {\"amountMl\":250}")
            .getActions().getFirst();
        turn(user, conversation, "Az két deci volt.", "propose_water {\"amountMl\":200,\"correction\":true}");

        assertThat(repository.findById(first.getId()).orElseThrow().getStatus()).isEqualTo("pending");
        assertThat(repository.findById(second.getId()).orElseThrow().getStatus()).isEqualTo("superseded");
        assertThat(actions.confirm(user, second.getId(), null).getStatus()).isEqualTo("superseded");
    }

    @Test
    void testContext_shouldTellTheNextTurnWhatWasTapped_whenACardIsDone() {
        UUID user = user();
        var conversation = conversations.conversation(user);
        var card = turn(user, conversation, "Fél liter.", HALF_LITRE).getActions().getFirst();
        var request = io.mrkuhne.mezo.api.dto.SendMessageRequest.builder().content("Igen").build();

        assertThat(chat.prepareTurn(user, conversation.getId(), request).turnContext())
            .contains("koppintásra vár").doesNotContain("[ELVÉGEZVE A KÁRTYÁN]");
        actions.confirm(user, card.getId(), null);
        var turn = chat.prepareTurn(user, conversation.getId(), request);
        assertThat(turn.turnContext()).contains("[ELVÉGEZVE A KÁRTYÁN]", "500 ml");
        assertThat(turn.systemPrompt()).contains("a felhasználó egy koppintása végzi el")
            .doesNotContain("Nem tudsz naplózni, módosítani");
    }

    /** A second planning call after a finished card would only cost money and time (measured 2026-12-12). */
    @Test
    void testTurn_shouldPlanOnce_whenTheCardIsReady() {
        propose(users.populateUser("card-once@test.local"), "propose_water", "{\"amountMl\":300}");
        Mockito.verify(planner, Mockito.times(1)).planConversation(any(), any(), any(), any(), any());
    }
}
