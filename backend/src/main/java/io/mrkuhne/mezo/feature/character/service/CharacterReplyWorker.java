package io.mrkuhne.mezo.feature.character.service;

import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.companion.embedding.MemoryEmbeddingWriter;
import io.mrkuhne.mezo.feature.companion.entity.MemoryEmbeddingEntity;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;

import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.CHARACTER_SWITCH, havingValue = "true")
public class CharacterReplyWorker {
    private final CharacterReplyProcessing processing;
    private final CharacterCouncilBudget budget;
    private final ObjectProvider<CharacterReplyEvaluation> evaluator;
    private final ObjectProvider<MemoryEmbeddingWriter> memory;
    private final LearningPauseService learningPause;

    @Async
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void requested(CharacterReplyService.Requested event) {
        process(event);
    }

    public void process(CharacterReplyService.Requested event) {
        var reply = processing.claim(event.owner(), event.replyId());
        if (reply == null) return;
        LlmActorContext.runAs(
                event.owner(),
                () -> {
                    try {
                        // mezo-rrjxe: the reply itself is the user's explicit act and is evaluated; but
                        // text written while learning is paused is never turned into a memory vector
                        if (!learningPause.isPausedRecord(reply.getCreatedBy(), reply.getCreatedAt())) {
                            memory.getObject()
                                    .syncNote(
                                            MemoryEmbeddingEntity.KIND_CHARACTER_REPLY,
                                            CharacterReplyMemorySource.note(reply));
                        }
                        budget.run(event.owner(), true, () -> {
                            var verdict = evaluator.getObject().evaluate(reply);
                            io.mrkuhne.mezo.feature.llmlog.context.LlmCallQuota.capture().verify();
                            processing.complete(reply, verdict);
                            return null;
                        });
                    } catch (Exception e) {
                        log.warn(
                                "Character reply processing failed for reply {}", reply.getId(), e);
                        processing.failed(event.owner(), reply.getId(), reply.getProcessingToken());
                    }
                });
    }
}
