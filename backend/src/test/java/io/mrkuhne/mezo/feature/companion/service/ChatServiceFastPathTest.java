package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.companion.CharacterPromptSource;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.advisor.CompanionAdvisorChain;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.llm.AnswerMode;
import io.mrkuhne.mezo.feature.companion.mapper.CompanionMapper;
import io.mrkuhne.mezo.feature.companion.memory.service.ChatMemoryContextAdapter;
import io.mrkuhne.mezo.feature.companion.profile.service.ProfilePromptAssembler;
import io.mrkuhne.mezo.feature.companion.reflection.service.ReflectionPromptBlock;
import io.mrkuhne.mezo.feature.companion.reflection.service.ReflectionReplyRecorder;
import io.mrkuhne.mezo.feature.companion.repository.AiConversationRepository;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.tools.CompanionToolRegistry;
import io.mrkuhne.mezo.feature.companion.tools.RecordingToolCallback;
import io.mrkuhne.mezo.feature.companion.tools.ToolCallAudit;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.context.ApplicationEventPublisher;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import tools.jackson.databind.ObjectMapper;

/** mezo-r36n9.453 Task 3: both chat entry points resolve the turn's mode through the fast-path classifier. */
class ChatServiceFastPathTest {

    private final ChatService chatService = new ChatService(
        mock(AiConversationRepository.class),
        mock(AiMessageRepository.class),
        mock(ConversationService.class),
        mock(ContextSnapshotAssembler.class),
        mock(KnowledgeFactService.class),
        mock(ChatMemoryContextAdapter.class),
        mock(ObjectProvider.class),
        mock(WeekContextRenderer.class),
        mock(ObjectProvider.class),
        mock(ObjectProvider.class),
        mock(CompanionLlm.class),
        mock(ObjectProvider.class),
        mock(CompanionToolRegistry.class),
        CompanionPropertiesFixtures.withMaxCallsPerTurn(2),
        mock(CompanionMapper.class),
        mock(ApplicationEventPublisher.class),
        mock(LlmCallContextHolder.class),
        mock(PromptPersona.class),
        mock(io.mrkuhne.mezo.feature.auth.service.LearningPauseService.class),
        mock(TurnGearRouter.class),
        mock(TurnPlanner.class),
        mock(PlanExecutor.class),
        mock(TurnAnswerer.class),
        mock(ConversationTurnService.class),
        mock(io.mrkuhne.mezo.feature.companion.config.ConversationProperties.class),
        new io.mrkuhne.mezo.feature.companion.config.ConversationRecallProperties(true),
        mock(FollowUpSuggester.class),
        mock(FollowUpStore.class),
        mock(CouncilAttribution.class),
        mock(AnswerAttribution.class),
        mock(ChatPhotoService.class),
        mock(ChatFileService.class),
        mock(FileNoteWriter.class),
        mock(PhotoNoteWriter.class),
        mock(ConversationHistory.class),
        mock(PersonalContextAssembler.class),
        mock(ChatForgetService.class),
        mock(ChatMemoryBlocks.class),
        mock(ObjectProvider.class),
        new ObjectMapper(),
        mock(BoopDayContext.class),
        mock(OwnerToday.class),
        mock(ObjectProvider.class),
        new FastPathClassifier((system, user) -> "SIMPLE", new FastPathProperties(true, java.time.Duration.ofSeconds(3)), new LlmCallContextHolder()),
        new io.mrkuhne.mezo.feature.companion.memory.service.MemoryFence(new io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties(false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, 0.88, 0.93, 0.80, 0.65, false, io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties.UserModelBudget.DEFAULTS, io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties.SynthesisBudget.DEFAULTS, io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties.HistoryBudget.DEFAULTS, io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties.ContextLimits.DEFAULTS)),
        mock(ToolEvidenceCutoff.class),
        mock(io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties.class),
        mock(SensitivityGate.class),
        mock(ObjectProvider.class));

    @Test
    void testModeFor_shouldSendASimpleRequestWithNoChosenModeDownTheFastPath() {
        SendMessageRequest request = new SendMessageRequest();
        request.setContent("ettem két tojást pirítóssal");

        assertThat(chatService.modeFor(request)).isEqualTo(AnswerMode.FAST);
    }

    @Test
    void testModeFor_shouldKeepTheModeTheUserChose() {
        SendMessageRequest request = new SendMessageRequest();
        request.setContent("ettem két tojást pirítóssal");
        request.setMode(SendMessageRequest.ModeEnum.THINKING);

        assertThat(chatService.modeFor(request)).isEqualTo(AnswerMode.THINKING);
    }

    @Test
    void testModeFor_shouldKeepAPhotoOrFileQuestionOnTheFullPath() {
        SendMessageRequest photo = new SendMessageRequest();
        photo.setContent("mennyi kalória van ebben az ebédben?");
        photo.setPhotoIds(List.of(java.util.UUID.randomUUID()));
        SendMessageRequest file = new SendMessageRequest();
        file.setContent("mit jelent ez a mai edzéstervben?");
        file.setFileId(java.util.UUID.randomUUID());

        assertThat(chatService.modeFor(photo)).isEqualTo(AnswerMode.ADAPTIVE);
        assertThat(chatService.modeFor(file)).isEqualTo(AnswerMode.ADAPTIVE);
    }
}
