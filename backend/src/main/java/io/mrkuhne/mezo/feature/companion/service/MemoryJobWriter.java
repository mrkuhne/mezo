package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity;
import io.mrkuhne.mezo.feature.companion.repository.ForgetPropagationQuery;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;
import tools.jackson.databind.ObjectMapper;

/**
 * Atlas 2.4 (mezo-r36n9.485.8, {@code durable-jobs}): writes a turn's (and a forget's) memory jobs in the SAME
 * transaction, just before it commits — so whatever happens to the after-commit hop (a restart, a crash, a full
 * executor), a committed turn has its jobs and {@link MemoryJobRecovery} finds them. A job is written only for a
 * consumer that exists (its listener bean is present) and never for a turn nothing may learn from (paused, or the
 * forget request itself). Off: nothing.
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class MemoryJobWriter {

    private final MemoryJobs jobs;
    private final ObjectMapper objectMapper;
    private final ObjectProvider<FactExtractionListener> factExtraction;
    private final ObjectProvider<PersonFactExtractionListener> personFactExtraction;
    private final ObjectProvider<ForgetPropagationListener> forgetPropagation;
    private final ForgetPropagationQuery forgetQuery;

    @TransactionalEventListener(phase = TransactionPhase.BEFORE_COMMIT)
    public void onChatTurnCompleted(ChatTurnCompleted event) {
        if (!jobs.active() || event.learningPaused() || event.extractionBlocked()) {
            return;
        }
        if (factExtraction.getIfAvailable() != null) {
            jobs.enqueue(event.userId(), MemoryJobs.FACT_EXTRACTION, event.userMessageId(),
                    event.assistantMessageId(), null);
        }
        if (personFactExtraction.getIfAvailable() != null) {
            jobs.enqueue(event.userId(), MemoryJobs.PERSON_FACT_EXTRACTION, event.userMessageId(),
                    event.assistantMessageId(), null);
        }
    }

    @TransactionalEventListener(phase = TransactionPhase.BEFORE_COMMIT)
    public void onForgotten(MemoryForgottenEvent event) {
        if (!jobs.active() || forgetPropagation.getIfAvailable() == null) {
            return;
        }
        jobs.enqueue(event.userId(), MemoryJobs.FORGET_PROPAGATION, event.forgetId(), null, daysPayload(event));
    }

    /**
     * The forgotten days and the ids of this forget's {@code fact_text} vetoes (written in this same transaction) —
     * never the texts: the replay re-reads the vetoes by id.
     */
    private String daysPayload(MemoryForgottenEvent event) {
        List<String> days = event.days().stream().sorted().map(LocalDate::toString).toList();
        List<String> keys = event.vetoTexts().stream().filter(t -> t != null && !t.isBlank())
                .map(MemoryForgetVetoEntity::factTextVetoKey).distinct().toList();
        List<String> vetoIds = forgetQuery.vetoIds(event.userId(), keys).stream().map(UUID::toString).toList();
        return objectMapper.writeValueAsString(Map.of("days", days, "vetoIds", vetoIds, "at",
                event.at().toString()));
    }
}
