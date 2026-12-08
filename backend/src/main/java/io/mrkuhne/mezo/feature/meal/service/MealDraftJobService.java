package io.mrkuhne.mezo.feature.meal.service;

import io.mrkuhne.mezo.api.dto.MealAiDraftItem;
import io.mrkuhne.mezo.api.dto.MealAiDraftResponse;
import io.mrkuhne.mezo.feature.meal.entity.MealDraftJobEntity;
import io.mrkuhne.mezo.feature.meal.repository.MealDraftJobRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Executor;
import java.util.concurrent.RejectedExecutionException;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.event.EventListener;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.ObjectMapper;

/**
 * Background AI meal drafts (mezo-r36n9.303 Task 7). The phone submits a capture and gets a job id at once; the
 * worker on {@code applicationTaskExecutor} runs {@link MealAiDraftService#draft} as the owner and stores the answer,
 * so a slow model never looks like a dead network. Idempotent on {@code clientRef}: a retried submit after a lost
 * 202 lands on the same job.
 */
@Slf4j
@Service
@ConditionalOnProperty(name = FeaturesConfiguration.MEAL_AI_LOG_SWITCH, havingValue = "true")
public class MealDraftJobService {

    static final String FAILED_CODE = "MEAL_AI_DRAFT_FAILED";
    /** A job pending or running longer than this lost its worker (a redeploy cut it off): it may be started again. */
    static final java.time.Duration STALE_AFTER = java.time.Duration.ofMinutes(2);

    private final MealDraftJobRepository repository;
    private final MealAiDraftService draftService;
    private final ObjectMapper objectMapper;
    private final ApplicationEventPublisher events;
    private final Executor executor;
    private final TransactionTemplate writeTx;

    public MealDraftJobService(MealDraftJobRepository repository, MealAiDraftService draftService,
            ObjectMapper objectMapper, ApplicationEventPublisher events,
            PlatformTransactionManager transactionManager,
            @Qualifier("applicationTaskExecutor") Executor executor) {
        this.repository = repository;
        this.draftService = draftService;
        this.objectMapper = objectMapper;
        this.events = events;
        this.executor = executor;
        this.writeTx = new TransactionTemplate(transactionManager);
        this.writeTx.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
    }

    /** Creates the job (or returns the one this {@code clientRef} already made) and starts the worker after commit. */
    @Transactional
    public MealDraftJobEntity submit(UUID owner, UUID clientRef, LocalDate date, String text, byte[] photo,
            String mime) {
        var existing = repository.findByCreatedByAndClientRef(owner, clientRef);
        if (existing.isPresent() && !restartable(existing.get(), Instant.now())) {
            return existing.get();
        }
        draftService.requireAvailable();
        boolean hasPhoto = photo != null && photo.length > 0;
        draftService.validate(text, hasPhoto ? photo.length : 0, hasPhoto ? mime : null);

        // „Újra" on a failed capture, or a retry of one whose worker died, runs the same job again with what the
        // phone sent now — never a dead end, never a second job for one capture.
        MealDraftJobEntity job = existing.orElseGet(MealDraftJobEntity::new);
        job.setCreatedBy(owner);
        job.setClientRef(clientRef);
        job.setStatus(MealDraftJobEntity.PENDING);
        job.setDraft(null);
        job.setErrorCode(null);
        job.setStartedAt(null);
        job.setFinishedAt(null);
        job.setMealDate(date);
        job.setInputText(text == null || text.isBlank() ? null : text);
        job.setPhotoBytes(hasPhoto ? photo : null);
        job.setPhotoMime(hasPhoto ? mime : null);
        MealDraftJobEntity saved = repository.saveAndFlush(job);
        startAfterCommit(owner, saved.getId());
        return saved;
    }

    @Transactional(readOnly = true)
    public MealDraftJobEntity get(UUID owner, UUID id) {
        return repository.findByIdAndCreatedByAndDeletedFalse(id, owner).orElseThrow(MealDraftJobService::notFound);
    }

    /** Finished drafts he has not opened or dropped yet — offered again when the app comes back. */
    @Transactional(readOnly = true)
    public List<MealDraftJobEntity> listReady(UUID owner) {
        return repository.findByCreatedByAndStatusAndDeletedFalseOrderByCreatedAtAsc(owner, MealDraftJobEntity.READY);
    }

    /** He saved or dropped the draft: it never comes back. Idempotent. */
    @Transactional
    public void consume(UUID owner, UUID id) {
        MealDraftJobEntity job = repository.findByIdAndCreatedByAndDeletedFalse(id, owner)
                .orElseThrow(MealDraftJobService::notFound);
        job.setStatus(MealDraftJobEntity.CONSUMED);
        job.setPhotoBytes(null);
    }

    /** The stored draft, or null while pending / after a failure. */
    public MealAiDraftResponse draftOf(MealDraftJobEntity job) {
        return job.getDraft() == null ? null : objectMapper.readValue(job.getDraft(), MealAiDraftResponse.class);
    }

    /** The job for this capture id, if any — the answer to a submit that lost a unique-key race. */
    @Transactional(readOnly = true)
    public java.util.Optional<MealDraftJobEntity> byClientRef(UUID owner, UUID clientRef) {
        return repository.findByCreatedByAndClientRef(owner, clientRef);
    }

    /** Failed, or pending / running so long that its worker is gone. */
    static boolean restartable(MealDraftJobEntity job, Instant now) {
        return switch (job.getStatus()) {
            case MealDraftJobEntity.FAILED -> true;
            case MealDraftJobEntity.PENDING -> job.getCreatedAt() != null
                    && job.getCreatedAt().isBefore(now.minus(STALE_AFTER));
            case MealDraftJobEntity.RUNNING -> job.getStartedAt() == null
                    || job.getStartedAt().isBefore(now.minus(STALE_AFTER));
            default -> false;
        };
    }

    /**
     * Jobs a redeploy cut off are started again, so a capture is never silently lost. Fresh pending jobs are left to
     * the pod that took them (old and new pods overlap during a rollout); the atomic claim keeps any overlap single.
     */
    @EventListener(ApplicationReadyEvent.class)
    public void resumePending() {
        Instant now = Instant.now();
        for (MealDraftJobEntity job : repository.findByStatusInAndDeletedFalse(
                List.of(MealDraftJobEntity.PENDING, MealDraftJobEntity.RUNNING))) {
            boolean freshPending = MealDraftJobEntity.PENDING.equals(job.getStatus()) && !restartable(job, now);
            if (MealDraftJobEntity.RUNNING.equals(job.getStatus()) && !restartable(job, now)) {
                continue; // another pod is on it
            }
            if (MealDraftJobEntity.RUNNING.equals(job.getStatus())) {
                writeTx.executeWithoutResult(status -> repository.findById(job.getId()).ifPresent(j -> {
                    j.setStatus(MealDraftJobEntity.PENDING);
                    j.setStartedAt(null);
                }));
            }
            start(job.getCreatedBy(), job.getId());
            if (freshPending) {
                log.info("Meal draft job {}: resumed at startup", job.getId());
            }
        }
    }

    private void startAfterCommit(UUID owner, UUID id) {
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    start(owner, id);
                }
            });
        } else {
            start(owner, id);
        }
    }

    private void start(UUID owner, UUID id) {
        try {
            executor.execute(() -> run(owner, id));
        } catch (RejectedExecutionException e) {
            log.warn("Meal draft job {}: executor rejected it — it stays pending until the next start", id, e);
        }
    }

    /** The worker: read inputs → model + matching (its own tx) → store ready / failed → announce. */
    void run(UUID owner, UUID id) {
        LlmActorContext.runAsCaptured(owner, () -> {
            Integer claimed = writeTx.execute(status -> repository.claim(id, Instant.now()));
            if (claimed == null || claimed == 0) {
                return; // another worker has it, or it is no longer pending
            }
            MealDraftJobEntity job = repository.findByIdAndCreatedByAndDeletedFalse(id, owner).orElse(null);
            if (job == null) {
                return;
            }
            MealAiDraftResponse response;
            try {
                response = draftService.draft(owner, job.getMealDate(), job.getInputText(), job.getPhotoBytes(),
                        job.getPhotoMime());
            } catch (RuntimeException e) {
                log.warn("Meal draft job {} failed", id, e);
                finish(id, null, errorCode(e));
                return;
            }
            if (!finish(id, objectMapper.writeValueAsString(response), null)) {
                return; // a restart superseded this run: its answer is not the one he waits for
            }
            events.publishEvent(new MealDraftReady(owner, id, response.getSlot(), response.getItems().size(),
                    totalKcal(response)));
        });
    }

    /** Stores the answer only while this run still owns the job (status running); true when it did. */
    private boolean finish(UUID id, String draftJson, String errorCode) {
        Boolean done = writeTx.execute(status -> repository.findById(id)
                .filter(job -> MealDraftJobEntity.RUNNING.equals(job.getStatus()))
                .map(job -> {
                    job.setStatus(draftJson != null ? MealDraftJobEntity.READY : MealDraftJobEntity.FAILED);
                    job.setDraft(draftJson);
                    job.setErrorCode(errorCode);
                    job.setFinishedAt(Instant.now());
                    job.setPhotoBytes(null);
                    return true;
                }).orElse(false));
        return Boolean.TRUE.equals(done);
    }

    private static String errorCode(RuntimeException e) {
        if (e instanceof SystemRuntimeErrorException sre && !sre.getMessages().isEmpty()) {
            return sre.getMessages().getFirst().getCode();
        }
        return FAILED_CODE;
    }

    private static int totalKcal(MealAiDraftResponse response) {
        BigDecimal sum = BigDecimal.ZERO;
        for (MealAiDraftItem item : response.getItems()) {
            if (item.getKcal() != null && item.getAmount() != null && item.getPer() != null
                    && item.getPer().signum() > 0) {
                sum = sum.add(item.getKcal().multiply(item.getAmount()).divide(item.getPer(), 6,
                        java.math.RoundingMode.HALF_UP));
            }
        }
        return sum.setScale(0, java.math.RoundingMode.HALF_UP).intValue();
    }

    private static SystemRuntimeErrorException notFound() {
        return new SystemRuntimeErrorException(SystemMessage.error("MEAL_DRAFT_JOB_NOT_FOUND").build(),
                HttpStatus.NOT_FOUND);
    }
}
