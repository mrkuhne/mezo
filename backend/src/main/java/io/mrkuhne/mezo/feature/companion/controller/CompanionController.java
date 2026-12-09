package io.mrkuhne.mezo.feature.companion.controller;

import io.mrkuhne.mezo.api.dto.ChatPhotoResponse;
import io.mrkuhne.mezo.common.image.StoredImage;
import io.mrkuhne.mezo.feature.companion.service.ChatPhotoService;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.core.io.Resource;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;
import org.springframework.web.multipart.MultipartFile;
import io.mrkuhne.mezo.api.controller.CompanionApi;
import io.mrkuhne.mezo.api.dto.AboutMeResponse;
import io.mrkuhne.mezo.api.dto.ConversationRenameRequest;
import io.mrkuhne.mezo.api.dto.ConversationResponse;
import io.mrkuhne.mezo.api.dto.CreateConversationRequest;
import io.mrkuhne.mezo.api.dto.CreateFactRequest;
import io.mrkuhne.mezo.api.dto.FactCandidateResponse;
import io.mrkuhne.mezo.api.dto.FactDecisionRequest;
import io.mrkuhne.mezo.api.dto.ForgetLearnedRequest;
import io.mrkuhne.mezo.api.dto.ForgetLearnedResponse;
import io.mrkuhne.mezo.api.dto.KnowledgeFactResponse;
import io.mrkuhne.mezo.api.dto.MemoryItemResponse;
import io.mrkuhne.mezo.api.dto.MemoryLlmUsageResponse;
import io.mrkuhne.mezo.api.dto.MemoryOverviewResponse;
import io.mrkuhne.mezo.api.dto.MemorySummaryListResponse;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.PatternDecisionRequest;
import io.mrkuhne.mezo.api.dto.PatternMonitorResponse;
import io.mrkuhne.mezo.api.dto.PatternPairDetailResponse;
import io.mrkuhne.mezo.api.dto.PatternResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.api.dto.SimilarDaysResponse;
import io.mrkuhne.mezo.api.dto.TurnMemoryResponse;
import io.mrkuhne.mezo.api.dto.UpdateFactRequest;
import io.mrkuhne.mezo.feature.companion.mapper.CompanionMapper;
import io.mrkuhne.mezo.feature.companion.service.AboutMeService;
import io.mrkuhne.mezo.feature.companion.service.ChatForgetService;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.companion.service.ConversationService;
import io.mrkuhne.mezo.feature.companion.service.FactCandidateService;
import io.mrkuhne.mezo.feature.companion.service.ForgetService;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.MemoryObservatoryService;
import io.mrkuhne.mezo.feature.companion.service.PatternMonitorService;
import io.mrkuhne.mezo.feature.companion.service.PatternPairDetailService;
import io.mrkuhne.mezo.feature.companion.service.PatternService;
import io.mrkuhne.mezo.feature.companion.service.TurnMemoryService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

@RestController
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class CompanionController implements CompanionApi {

    private final ConversationService conversationService;
    private final ChatService chatService;
    private final KnowledgeFactService knowledgeFactService;
    private final ForgetService forgetService;
    private final FactCandidateService factCandidateService;
    private final PatternService patternService;
    private final PatternMonitorService patternMonitorService;
    private final PatternPairDetailService patternPairDetailService;
    private final MemoryObservatoryService memoryObservatoryService;
    private final TurnMemoryService turnMemoryService;
    private final ChatForgetService chatForgetService;
    private final AboutMeService aboutMeService;
    private final CompanionMapper mapper;
    private final CurrentUserId currentUserId;
    private final ChatPhotoService chatPhotoService;

    @Override
    public List<ConversationResponse> listConversations() {
        return conversationService.list(currentUserId.get());
    }

    @Override
    public ConversationResponse createConversation(CreateConversationRequest request) {
        return conversationService.create(currentUserId.get(), request);
    }

    @Override
    public ConversationResponse renameConversation(UUID conversationId, ConversationRenameRequest request) {
        return conversationService.rename(currentUserId.get(), conversationId, request);
    }

    @Override
    public ChatPhotoResponse uploadChatPhoto(UUID conversationId, MultipartFile photo) {
        return new ChatPhotoResponse().photoId(chatPhotoService.upload(currentUserId.get(), conversationId, photo));
    }

    /** mezo-r36n9.313: a chat photo never changes under its id, so it may be cached for good. */
    @Override
    public Resource getChatPhoto(UUID photoId) {
        StoredImage image = chatPhotoService.get(currentUserId.get(), photoId);
        if (RequestContextHolder.currentRequestAttributes() instanceof ServletRequestAttributes attrs
            && attrs.getResponse() instanceof HttpServletResponse response) {
            response.setHeader("Cache-Control", "private, max-age=31536000, immutable");
            response.setHeader("X-Content-Type-Options", "nosniff");
            response.setContentType(image.contentType());
        }
        return new ByteArrayResource(image.bytes());
    }

    @Override
    public void deleteConversation(UUID conversationId) {
        conversationService.delete(currentUserId.get(), conversationId);
    }

    @Override
    public List<MessageResponse> listMessages(UUID conversationId) {
        return conversationService.listMessages(currentUserId.get(), conversationId);
    }

    @Override
    public MessageResponse sendMessage(UUID conversationId, SendMessageRequest request) {
        return chatService.sendMessage(currentUserId.get(), conversationId, request);
    }

    @Override
    public List<KnowledgeFactResponse> listFacts() {
        return knowledgeFactService.list(currentUserId.get());
    }

    @Override
    public KnowledgeFactResponse createFact(CreateFactRequest request) {
        return knowledgeFactService.create(currentUserId.get(), request);
    }

    @Override
    public KnowledgeFactResponse updateFact(UUID factId, UpdateFactRequest request) {
        return knowledgeFactService.update(currentUserId.get(), factId, request);
    }

    @Override
    public void forgetFact(UUID factId) {
        forgetService.forgetFact(currentUserId.get(), factId);
    }

    @Override
    public List<FactCandidateResponse> listFactCandidates() {
        return factCandidateService.listPending(currentUserId.get());
    }

    @Override
    public List<PatternResponse> listPatterns() {
        return patternService.list(currentUserId.get());
    }

    @Override
    public PatternResponse decidePattern(UUID patternId, PatternDecisionRequest request) {
        return patternService.decide(currentUserId.get(), patternId, request);
    }

    @Override
    public PatternMonitorResponse patternMonitor() {
        return patternMonitorService.monitor(currentUserId.get());
    }

    @Override
    public PatternPairDetailResponse patternPairDetail(String pairKey) {
        return patternPairDetailService.detail(currentUserId.get(), pairKey);
    }

    @Override
    public MemoryOverviewResponse getMemoryOverview() {
        return memoryObservatoryService.overview(currentUserId.get());
    }

    @Override
    public MemorySummaryListResponse listMemorySummaries(LocalDate from, LocalDate to) {
        return memoryObservatoryService.summaries(currentUserId.get(), from, to);
    }

    @Override
    public SimilarDaysResponse searchSimilarDays(String q, Integer k) {
        return memoryObservatoryService.similarDays(currentUserId.get(), q, k);
    }

    @Override
    public MemoryLlmUsageResponse getMemoryLlmUsage(Integer days) {
        return memoryObservatoryService.llmUsage(currentUserId.get(), days);
    }

    @Override
    public FactCandidateResponse decideFactCandidate(UUID candidateId, FactDecisionRequest request) {
        return factCandidateService.decide(currentUserId.get(), candidateId, request);
    }

    @Override
    public TurnMemoryResponse getTurnMemory(UUID conversationId, UUID messageId) {
        return turnMemoryService.turnMemory(currentUserId.get(), conversationId, messageId);
    }

    @Override
    public List<MemoryItemResponse> previewForgetLearned(UUID conversationId) {
        return chatForgetService.preview(currentUserId.get(), conversationId).stream()
                .map(mapper::toMemoryItemResponse).toList();
    }

    @Override
    public ForgetLearnedResponse forgetLearned(UUID conversationId, ForgetLearnedRequest request) {
        return ForgetLearnedResponse.builder()
                .forgotten(chatForgetService.forgetAll(currentUserId.get(), conversationId, request.getTriggerMessageId())
                        .stream().map(mapper::toMemoryItemResponse).toList())
                .build();
    }

    @Override
    public AboutMeResponse addPersonFactAboutMe(UUID personFactId) {
        return AboutMeResponse.builder().personFactId(personFactId)
                .aboutMeFactId(aboutMeService.add(currentUserId.get(), personFactId)).build();
    }

    @Override
    public AboutMeResponse removePersonFactAboutMe(UUID personFactId) {
        aboutMeService.remove(currentUserId.get(), personFactId);
        return AboutMeResponse.builder().personFactId(personFactId).aboutMeFactId(null).build();
    }
}
