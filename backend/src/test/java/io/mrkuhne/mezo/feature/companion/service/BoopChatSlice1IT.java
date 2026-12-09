package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.CompanionPreferencesRequest;
import io.mrkuhne.mezo.api.dto.CompanionPreferencesResponse;
import io.mrkuhne.mezo.api.dto.ConversationResponse;
import io.mrkuhne.mezo.api.dto.CreateConversationRequest;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.PutFeedbackRequest;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.feedback.service.MessageFeedbackService;
import io.mrkuhne.mezo.feature.companion.repository.AiConversationRepository;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.CreatedAtBackdater;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import io.mrkuhne.mezo.feature.companion.llm.AnswerMode;
import org.springframework.transaction.annotation.Transactional;

/**
 * mezo-r36n9.18 (Boop "Az egy AI" slice 1): answer mode, suggested follow-ups, personality, threads vs the daily
 * conversation, and the neutral reaction — on the shipped conversation-first path.
 */
@Transactional
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.companion.conversation.enabled=true")
class BoopChatSlice1IT extends AbstractIntegrationTest {

    @Autowired private ChatService chatService;
    @Autowired private FollowUpSuggester followUpSuggester;
    @Autowired private ConversationService conversationService;
    @Autowired private CompanionPreferencesService preferencesService;
    @Autowired private PersonalContextAssembler personalContext;
    @Autowired private MessageFeedbackService feedbackService;
    @Autowired private AiConversationRepository conversationRepository;
    @Autowired private AiMessageRepository messageRepository;
    @Autowired private AiMessagePopulator messagePopulator;
    @Autowired private CreatedAtBackdater backdater;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private io.mrkuhne.mezo.feature.companion.service.OwnerToday ownerToday;

    // gear-audited: conversation-first does not classify messages.
    private static SendMessageRequest ask(String text, SendMessageRequest.ModeEnum mode) {
        return SendMessageRequest.builder().content(text).mode(mode).build();
    }

    private UUID boop(UUID user, String title) {
        return conversationService.create(user, CreateConversationRequest.builder()
                .channel(CreateConversationRequest.ChannelEnum.BOOP).title(title).build()).getId();
    }

    private AiMessageEntity lastRow(UUID conversation, UUID user) {
        return messageRepository.findByConversationIdAndCreatedByAndDeletedFalseOrderByCreatedAtAsc(conversation, user)
                .getLast();
    }

    @Test
    void testSendMessage_shouldPersistModeAndFollowUps_whenModeThinking() {
        UUID user = databasePopulator.populateUser("slice1-thinking@test.local");
        UUID conversation = boop(user, null);

        MessageResponse answer = chatService.sendMessage(user, conversation, ask("Hogy aludtam?", SendMessageRequest.ModeEnum.THINKING));

        assertThat(answer.getMode()).isEqualTo(MessageResponse.ModeEnum.THINKING);
        // the answer never waits for them: they land on the row in the background after the commit
        assertThat(answer.getFollowUps()).isEmpty();
        assertThat(lastRow(conversation, user).getAnswerMode()).isEqualTo("thinking");
        // the after-commit write is covered by BoopFollowUpsAfterCommitIT (this class rolls back, nothing commits)
        assertThat(followUpSuggester.suggest(user, conversation, AnswerMode.THINKING, "Hogy aludtam?", answer.getContent()))
                .containsExactly("Mit egyek ma edzés előtt?", "Hogyan néz ki a holnapi napom?", "Mutasd a múlt keddet");
        // the stored answer reads back with its mode (history / offline delivery)
        assertThat(conversationService.listMessages(user, conversation).getLast().getMode())
                .isEqualTo(MessageResponse.ModeEnum.THINKING);
    }

    @Test
    void testSendMessage_shouldSkipFollowUps_whenModeFastOrPreferenceOffOrLlmFails() {
        UUID user = databasePopulator.populateUser("slice1-fast@test.local");
        UUID conversation = boop(user, null);

        MessageResponse fast = chatService.sendMessage(user, conversation, ask("Gyorsan: mennyit aludtam?", SendMessageRequest.ModeEnum.FAST));
        assertThat(fast.getMode()).isEqualTo(MessageResponse.ModeEnum.FAST);
        assertThat(fast.getFollowUps()).isEmpty();
        assertThat(followUpSuggester.suggest(user, conversation, AnswerMode.FAST, "Gyorsan?", fast.getContent())).isEmpty();

        MessageResponse failing = chatService.sendMessage(user, conversation, ask("[fake-followups-fail] és ma?", null));
        assertThat(failing.getContent()).isNotBlank();
        assertThat(failing.getMode()).isEqualTo(MessageResponse.ModeEnum.ADAPTIVE);
        assertThat(failing.getFollowUps()).isEmpty();

        preferencesService.update(user, CompanionPreferencesRequest.builder().aboutMe("").customInstructions("")
                .useLearnedProfile(true).followUps(false).build());
        assertThat(chatService.sendMessage(user, conversation, ask("És holnap?", null)).getFollowUps()).isEmpty();
    }

    @Test
    void testUpdatePreferences_shouldRoundTripAndKeepAbsentFields_andRenderTone() {
        UUID user = databasePopulator.populateUser("slice1-prefs@test.local");
        assertThat(preferencesService.get(user).getPersonality()).isEqualTo(CompanionPreferencesResponse.PersonalityEnum.DEFAULT);
        assertThat(personalContext.render(user, LocalDate.now())).doesNotContain("[Hangnem");

        preferencesService.update(user, CompanionPreferencesRequest.builder().aboutMe("Futó vagyok").customInstructions("")
                .useLearnedProfile(true).personality(CompanionPreferencesRequest.PersonalityEnum.STRICT)
                .stepsOpen(true).followUps(false).build());
        // an older client sends only the first three fields: the chat fields stay
        CompanionPreferencesResponse after = preferencesService.update(user, CompanionPreferencesRequest.builder()
                .aboutMe("Futó vagyok").customInstructions("").useLearnedProfile(true).build());

        assertThat(after.getPersonality()).isEqualTo(CompanionPreferencesResponse.PersonalityEnum.STRICT);
        assertThat(after.getStepsOpen()).isTrue();
        assertThat(after.getFollowUps()).isFalse();
        assertThat(preferencesService.get(user).getStepsOpen()).isTrue();
        assertThat(personalContext.render(user, LocalDate.now()))
                .contains("Kérd számon, amit vállalt")
                .contains("A tények, az óvatossági és őszinteségi szabályok nem változnak.");
    }

    @Test
    void testThreads_shouldMarkDaily_createThreads_guardDelete_andExposeChannel() {
        UUID user = databasePopulator.populateUser("slice1-threads@test.local");
        UUID daily = boop(user, null);
        UUID thread = boop(user, "Edzésterv a nyárra");
        // find-or-create: a second untitled Boop conversation the same day is the same daily one
        assertThat(boop(user, null)).isEqualTo(daily);

        AiConversationEntity dailyRow = conversationRepository.findById(daily).orElseThrow();
        AiConversationEntity threadRow = conversationRepository.findById(thread).orElseThrow();
        assertThat(dailyRow.isDaily()).isTrue();
        assertThat(threadRow.isDaily()).isFalse();
        assertThat(threadRow.getTitle()).isEqualTo("Edzésterv a nyárra");

        assertThat(conversationService.list(user)).extracting(ConversationResponse::getId, ConversationResponse::getDaily,
                        ConversationResponse::getChannel)
                .contains(org.assertj.core.groups.Tuple.tuple(daily, true, ConversationResponse.ChannelEnum.BOOP),
                        org.assertj.core.groups.Tuple.tuple(thread, false, ConversationResponse.ChannelEnum.BOOP));

        assertThatThrownBy(() -> conversationService.delete(user, daily))
                .isInstanceOf(SystemRuntimeErrorException.class);
        conversationService.delete(user, thread);
        assertThat(conversationService.list(user)).extracting(ConversationResponse::getId).doesNotContain(thread);
    }

    @Test
    void testSendMessage_shouldKeepFullHistory_whenThread() {
        UUID user = databasePopulator.populateUser("slice1-history@test.local");
        UUID thread = boop(user, "Hosszú szál");
        AiConversationEntity row = conversationRepository.findById(thread).orElseThrow();
        Instant yesterday = ownerToday.today().atStartOfDay(ownerToday.zone()).toInstant().minusSeconds(3600);
        AiMessageEntity old = messagePopulator.message(row, "user", "TEGNAPI-SZAL-KERDES");
        backdater.backdate("ai_message", old.getId(), yesterday);

        var turn = chatService.prepareTurn(user, thread, ask("És most?", null));

        assertThat(turn.history()).anySatisfy(t -> assertThat(t.content()).contains("TEGNAPI-SZAL-KERDES"));
    }

    @Test
    void testPutFeedback_shouldStoreNeutral_whenChatMessage() {
        UUID user = databasePopulator.populateUser("slice1-neutral@test.local");
        UUID conversation = boop(user, null);
        MessageResponse answer = chatService.sendMessage(user, conversation, ask("Szia", null));

        var stored = feedbackService.put(user, PutFeedbackRequest.builder().artifactKind("chat_message")
                .artifactId(answer.getId()).verdict("neutral").build());

        assertThat(stored.getVerdict()).isEqualTo("neutral");
    }
}
