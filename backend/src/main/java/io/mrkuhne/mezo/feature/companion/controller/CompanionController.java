package io.mrkuhne.mezo.feature.companion.controller;

import io.mrkuhne.mezo.feature.companion.memory.service.RecallWarmUp;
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
import io.mrkuhne.mezo.api.dto.ForgetFactVersionRequest;
import io.mrkuhne.mezo.api.dto.ForgetLearnedRequest;
import io.mrkuhne.mezo.api.dto.ForgetLearnedResponse;
import io.mrkuhne.mezo.api.dto.FactUsageResponse;
import io.mrkuhne.mezo.api.dto.KnowledgeFactResponse;
import io.mrkuhne.mezo.api.dto.KnowledgePortraitResponse;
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
import io.mrkuhne.mezo.feature.companion.service.FactUsageService;
import io.mrkuhne.mezo.feature.companion.service.ForgetService;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.MemoryObservatoryService;
import io.mrkuhne.mezo.feature.companion.service.PatternMonitorService;
import io.mrkuhne.mezo.feature.companion.service.PatternPairDetailService;
import io.mrkuhne.mezo.feature.companion.service.PatternService;
import io.mrkuhne.mezo.feature.companion.service.TurnMemoryService;
import io.mrkuhne.mezo.feature.companion.service.portrait.KnowledgePortraitService;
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
    private final KnowledgePortraitService knowledgePortraitService;
    private final FactUsageService factUsageService;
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
    private final io.mrkuhne.mezo.feature.companion.service.ChatFileService chatFileService;
    private final io.mrkuhne.mezo.feature.companion.service.ChatSearchService chatSearchService;
    private final RecallWarmUp recallWarmUp;

    @Override
    public List<ConversationResponse> listConversations() {
        recallWarmUp.chatOpened(currentUserId.get());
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

    /** mezo-r36n9.314: upload one file for a chat question; Boop's reading mode is decided here. */
    @Override
    @org.springframework.web.bind.annotation.ResponseStatus(org.springframework.http.HttpStatus.CREATED)
    public io.mrkuhne.mezo.api.dto.ChatFileResponse uploadChatFile(UUID conversationId, MultipartFile file) {
        var stored = chatFileService.upload(currentUserId.get(), conversationId, file);
        return io.mrkuhne.mezo.api.dto.ChatFileResponse.builder().fileId(stored.getId()).name(stored.getName())
                .readMode(io.mrkuhne.mezo.api.dto.ChatFileResponse.ReadModeEnum.fromValue(
                        stored.getReadMode().name().toLowerCase(java.util.Locale.ROOT)))
                .pages(stored.getPageCount()).build();
    }

    /** mezo-r36n9.315: words + meaning over the caller's chat. */
    @Override
    public io.mrkuhne.mezo.api.dto.ChatSearchResponse searchConversations(String q) {
        return chatSearchService.search(currentUserId.get(), q);
    }

    /** mezo-r36n9.314: a chat file never changes under its id, so it may be cached for good. */
    @Override
    public Resource getChatFile(UUID fileId) {
        var file = chatFileService.blob(currentUserId.get(), fileId).orElseThrow(() -> new io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException(
                io.mrkuhne.mezo.techcore.exception.SystemMessage.error("RESOURCE_NOT_FOUND").build(), org.springframework.http.HttpStatus.NOT_FOUND));
        if (RequestContextHolder.currentRequestAttributes() instanceof ServletRequestAttributes attrs
            && attrs.getResponse() instanceof HttpServletResponse response) {
            response.setHeader("Cache-Control", "private, max-age=31536000, immutable");
            response.setHeader("X-Content-Type-Options", "nosniff");
            response.setContentType(file.getMimeType());
        }
        return new ByteArrayResource(file.getBytes());
    }

    /** mezo-r36n9.329: an abandoned file upload. */
    @Override
    public void deleteChatFile(UUID fileId) {
        chatFileService.deleteUnsent(currentUserId.get(), fileId);
    }

    /** mezo-r36n9.329: an abandoned photo upload (chat uploads only). */
    @Override
    public void deleteChatPhotoUpload(UUID photoId) {
        chatPhotoService.deleteUnsent(currentUserId.get(), photoId);
    }

    @Override
    public void deleteConversation(UUID conversationId) {
        conversationService.delete(currentUserId.get(), conversationId);
    }

    @Override
    public List<MessageResponse> listMessages(UUID conversationId) {
        recallWarmUp.chatOpened(currentUserId.get());
        return conversationService.listMessages(currentUserId.get(), conversationId);
    }

    @Override
    public MessageResponse sendMessage(UUID conversationId, SendMessageRequest request) {
        UUID owner = currentUserId.get();
        // the day is read before the turn's transaction opens: a source that cannot be read must not lose his question
        return chatService.sendMessage(owner, conversationId, request, chatService.turnDay(owner, conversationId, request));
    }

    @Override
    public MessageResponse deepenMessage(UUID conversationId, UUID messageId) {
        return chatService.deepen(currentUserId.get(), conversationId, messageId);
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
    public KnowledgePortraitResponse getKnowledgePortrait() {
        return knowledgePortraitService.get(currentUserId.get());
    }

    @Override
    public KnowledgeFactResponse confirmFact(UUID factId) {
        return knowledgeFactService.confirm(currentUserId.get(), factId);
    }

    @Override
    public KnowledgeFactResponse reopenFact(UUID factId) {
        return knowledgeFactService.reopen(currentUserId.get(), factId);
    }

    @Override
    public List<FactUsageResponse> getFactUsage(Integer days) {
        return factUsageService.usage(currentUserId.get(), days == null ? 30 : days);
    }

    @Override
    public void forgetFact(UUID factId) {
        forgetService.forgetFact(currentUserId.get(), factId);
    }

    @Override
    public void forgetFactVersion(UUID factId, ForgetFactVersionRequest request) {
        forgetService.forgetEarlierWording(currentUserId.get(), factId, request.getText());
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
    public io.mrkuhne.mezo.api.dto.PeriodSummaryResponse getPeriodSummary(String granularity, LocalDate start) {
        return memoryObservatoryService.periodSummary(currentUserId.get(), granularity, start);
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
                // Atlas 1.3 (F04): the drawer's forget + delete sends no body — no trigger message then
                .forgotten(chatForgetService.forgetAll(currentUserId.get(), conversationId,
                                request == null ? null : request.getTriggerMessageId())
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
