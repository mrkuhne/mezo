package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import lombok.RequiredArgsConstructor;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

/**
 * The V1.2 post-turn trigger: after a chat turn commits, extract fact candidates asynchronously.
 * Gated on BOTH the companion switch and {@code mezo.companion.extraction.enabled} — flipping
 * extraction off removes this bean, so no post-turn LLM call can ever happen. Failures are
 * logged and swallowed: extraction must never affect a chat turn.
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.COMPANION_EXTRACTION_SWITCH},
        havingValue = "true")
public class FactExtractionListener {

    private final FactExtractionService factExtractionService;
    /** Atlas 2.4 (durable-jobs): with jobs on, the turn's job is claimed and run here; a failure waits for a retry. */
    private final MemoryJobs memoryJobs;

    @Async
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void onChatTurnCompleted(ChatTurnCompleted event) {
        if (event.learningPaused()) {
            return; // mezo-rrjxe: "Most ne tanulj" — nothing from a paused turn is learned, now or later
        }
        if (event.extractionBlocked()) {
            return; // S8: "ezt ne jegyezd meg" — never learn from the forget request itself
        }
        try {
            if (memoryJobs.runFresh(MemoryJobs.FACT_EXTRACTION, event.userMessageId(),
                    () -> LlmActorContext.runAsCaptured(event.userId(), () -> factExtractionService.extractFromTurn(
                            event.userId(), event.userMessageId(), event.userContent(), event.assistantContent(),
                            true)))) {
                return;
            }
        } catch (RuntimeException e) {
            // the job row could not be claimed: it stays pending and the recovery sweep runs it
            log.warn("Post-turn fact job could not start for user {} — the recovery sweep retries it",
                    event.userId(), e);
            return;
        }
        try {
            LlmActorContext.runAsCaptured(event.userId(), () -> factExtractionService.extractFromTurn(
                    event.userId(), event.userMessageId(), event.userContent(), event.assistantContent()));
        } catch (Exception e) {
            log.warn("Post-turn fact extraction failed for user {}", event.userId(), e);
        }
    }
}
