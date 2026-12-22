package io.mrkuhne.mezo.feature.companion.service.synthesis;

import io.mrkuhne.mezo.feature.companion.repository.MemorySynthesisStateQuery;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactChangedEvent;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Atlas 3.2 (mezo-r36n9.485.10, {@code background-synthesis}): an ended fact is retired once. Nothing happens by
 * itself on the day a fact's {@code valid_to} passes — the current rule hides it at read time, but the copies derived
 * from it (its graph node, the csapatfal mirror) stay until something re-derives them. Each night this sweep finds the
 * facts whose validity ended since it last ran (ledger step {@code ended_facts}, value = the last swept day) and
 * publishes {@link KnowledgeFactChangedEvent} for each, so the existing listeners re-derive them the same night. No
 * fact row is written. Transactional, because the listeners are after-commit ones.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class EndedFactSweep {

    private static final String SCOPE = "-";
    /** One page of the sweep. */
    private static final int LIMIT = 500;
    /**
     * A first run (or a long outage) walks the pages up to this bound (10 000 facts); the nightly graph reconcile is
     * the backstop for anything beyond it, and for a listener that fails after the ledger committed.
     */
    private static final int MAX_BATCHES = 20;

    private final MemorySynthesisStateQuery ledger;
    private final OwnerToday ownerToday;
    private final ApplicationEventPublisher events;

    /** @return how many ended facts were announced */
    @Transactional
    public int run(UUID userId) {
        LocalDate today = ownerToday.today();
        String last = ledger.lastSeen(userId, MemorySynthesisStateQuery.STEP_ENDED_FACTS, SCOPE).orElse(null);
        if (today.toString().equals(last)) {
            return 0; // already swept today: a rerun changes nothing
        }
        LocalDate since = last == null ? null : LocalDate.parse(last);
        List<UUID> ended = new java.util.ArrayList<>();
        for (int batch = 0; batch < MAX_BATCHES; batch++) {
            List<UUID> page = ledger.factsEndedBetween(userId, since, today, LIMIT, batch * LIMIT);
            ended.addAll(page);
            if (page.size() < LIMIT) {
                break;
            }
        }
        ended.forEach(factId -> events.publishEvent(new KnowledgeFactChangedEvent(userId, factId)));
        ledger.record(userId, MemorySynthesisStateQuery.STEP_ENDED_FACTS, SCOPE, today.toString());
        if (!ended.isEmpty()) {
            log.info("Ended-fact sweep for user {}: {} fact(s) retired from the derived copies", userId, ended.size());
        }
        return ended.size();
    }
}
