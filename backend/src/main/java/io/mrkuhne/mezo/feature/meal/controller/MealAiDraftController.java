package io.mrkuhne.mezo.feature.meal.controller;

import io.mrkuhne.mezo.api.controller.MealAiLogApi;
import io.mrkuhne.mezo.api.dto.MealAiDraftResponse;
import io.mrkuhne.mezo.api.dto.MealDraftJob;
import io.mrkuhne.mezo.feature.meal.entity.MealDraftJobEntity;
import io.mrkuhne.mezo.feature.meal.service.MealAiDraftService;
import io.mrkuhne.mezo.feature.meal.service.MealDraftJobService;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.io.IOException;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.time.LocalDate;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

/**
 * AI meal-draft endpoint (mezo-78rn) — implements the generated {@link MealAiLogApi}; HTTP mapping,
 * {@code multipart/form-data} binding, {@code @Valid}/{@code @Size} constraints and status codes all
 * come from the interface. A thin delegate: it only resolves the owner from the security principal
 * and hands the parsed multipart parts to {@link MealAiDraftService}.
 *
 * <p>Switch off -> {@code @ConditionalOnProperty} drops the bean -> the whole {@code /api/meal/ai-draft}
 * path 404s (same gating story as {@code PantryScrapeController}). Companion off is a different axis:
 * the bean still exists, but the service degrades to a 503 via its {@code ObjectProvider} port.
 */
@RestController
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.MEAL_AI_LOG_SWITCH, havingValue = "true")
public class MealAiDraftController implements MealAiLogApi {

    private final MealAiDraftService service;
    private final MealDraftJobService jobs;
    private final CurrentUserId currentUserId;
    private final io.mrkuhne.mezo.techcore.credit.AiCreditGate creditGate;

    @Override
    public MealAiDraftResponse draftMealFromAi(LocalDate date, Boolean pay, String text, MultipartFile photo) {
        UUID owner = currentUserId.get();
        // mezo-r36n9.458: base AI — unlimited on Plus/Pro, a priced tap on Free
        creditGate.use(owner, io.mrkuhne.mezo.techcore.credit.CreditFeature.BASE_AI, Boolean.TRUE.equals(pay),
                "meal-draft:" + UUID.randomUUID(), io.mrkuhne.mezo.techcore.credit.CreditDays.today());
        return service.draft(owner, date, text, photo);
    }

    // Background drafts (mezo-r36n9.303 Task 8) — submit returns at once, the phone polls or is told by push.

    @Override
    public MealDraftJob submitMealDraftJob(LocalDate date, UUID clientRef, Boolean pay, String text,
            MultipartFile photo) {
        boolean hasPhoto = photo != null && !photo.isEmpty();
        UUID owner = currentUserId.get();
        // mezo-r36n9.458: base AI; keyed by clientRef so a re-sent capture is never charged twice
        creditGate.use(owner, io.mrkuhne.mezo.techcore.credit.CreditFeature.BASE_AI, Boolean.TRUE.equals(pay),
                "meal-draft:" + clientRef, io.mrkuhne.mezo.techcore.credit.CreditDays.today());
        try {
            return toDto(jobs.submit(owner, clientRef, date, text, hasPhoto ? bytes(photo) : null,
                    hasPhoto ? photo.getContentType() : null));
        } catch (org.springframework.dao.DataIntegrityViolationException raced) {
            // Two submits of one capture at once: the other one created the job — answer with it.
            return toDto(jobs.byClientRef(owner, clientRef).orElseThrow(() -> raced));
        }
    }

    @Override
    public List<MealDraftJob> listMealDraftJobs(String status) {
        return jobs.listReady(currentUserId.get()).stream().map(this::toDto).toList();
    }

    @Override
    public MealDraftJob getMealDraftJob(UUID id) {
        return toDto(jobs.get(currentUserId.get(), id));
    }

    @Override
    public void consumeMealDraftJob(UUID id) {
        jobs.consume(currentUserId.get(), id);
    }

    private MealDraftJob toDto(MealDraftJobEntity job) {
        return new MealDraftJob()
                .id(job.getId())
                .clientRef(job.getClientRef())
                .date(job.getMealDate())
                .status(MealDraftJob.StatusEnum.fromValue(
                        MealDraftJobEntity.RUNNING.equals(job.getStatus()) ? MealDraftJobEntity.PENDING : job.getStatus()))
                .createdAt(job.getCreatedAt().atOffset(ZoneOffset.UTC))
                .draft(MealDraftJobEntity.READY.equals(job.getStatus()) ? jobs.draftOf(job) : null)
                .errorCode(job.getErrorCode());
    }

    private static byte[] bytes(MultipartFile photo) {
        try {
            return photo.getBytes();
        } catch (IOException e) {
            throw new SystemRuntimeErrorException(
                    SystemMessage.field("VALIDATION_INVALID_VALUE", "photo").build(), HttpStatus.BAD_REQUEST);
        }
    }
}
