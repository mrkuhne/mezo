package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.List;
import java.util.UUID;
import io.mrkuhne.mezo.feature.companion.entity.RecalledMemoriesEnvelope;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** Writes the background follow-up suggestions onto their answer row (mezo-r36n9.318), in their own transaction. */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class FollowUpStore {

    private final AiMessageRepository messageRepository;
    private final io.mrkuhne.mezo.feature.companion.repository.ChatFileRepository chatFileRepository;

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void store(UUID messageId, List<String> followUps) {
        // mezo-r36n9.321: narrow — a whole-row save would overwrite the experts' views written beside it
        messageRepository.updateFollowUps(messageId, followUps);
    }

    /**
     * mezo-r36n9.321: the experts' views the answer used, as {@code council_claim} items on the answer row's recall
     * disclosure (any earlier ones replaced). Only the disclosure column is written.
     */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void storeCouncil(UUID messageId, List<RecalledMemoriesEnvelope.Item> council) {
        messageRepository.findForUpdate(messageId).ifPresent(row -> {
            List<RecalledMemoriesEnvelope.Item> items = new java.util.ArrayList<>();
            if (row.getRecalledMemories() != null && row.getRecalledMemories().items() != null) {
                row.getRecalledMemories().items().stream()
                        .filter(i -> !CouncilAttribution.KIND.equals(i.kind())).forEach(items::add);
            }
            items.addAll(council);
            // mezo-r36n9.371: keep the answer attribution's status (its used flags ride on the items above)
            String attribution = row.getRecalledMemories() == null ? null : row.getRecalledMemories().attribution();
            messageRepository.updateRecalledMemories(messageId, new RecalledMemoriesEnvelope(items, attribution));
        });
    }

    /**
     * mezo-r36n9.371: the answer attribution's result, onto the answer row — every offered memory gets its used flag
     * (on {@code done}), the used facts replace any earlier {@code knowledge_fact} items, the status is set; the
     * experts' views and everything else on the row stay as they are.
     */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void storeAttribution(UUID messageId, String status, java.util.Set<String> usedMemoryKeys,
            List<RecalledMemoriesEnvelope.Item> usedFacts) {
        messageRepository.findForUpdate(messageId).ifPresent(row -> {
            boolean done = RecalledMemoriesEnvelope.ATTRIBUTION_DONE.equals(status);
            List<RecalledMemoriesEnvelope.Item> items = new java.util.ArrayList<>();
            List<RecalledMemoriesEnvelope.Item> offered = AnswerAttribution.offeredMemories(row.getRecalledMemories());
            if (row.getRecalledMemories() != null && row.getRecalledMemories().items() != null) {
                for (RecalledMemoriesEnvelope.Item item : row.getRecalledMemories().items()) {
                    if (RecalledMemoriesEnvelope.KIND_KNOWLEDGE_FACT.equals(item.kind())) {
                        continue;
                    }
                    items.add(done && offered.contains(item) ? item.withUsed(usedMemoryKeys.contains(item.usageKey())) : item);
                }
            }
            if (done) {
                items.addAll(usedFacts);
            }
            messageRepository.updateRecalledMemories(messageId, new RecalledMemoriesEnvelope(items, status));
        });
    }

    /** mezo-r36n9.313: the background note about a question's photos, onto the question row. */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void storePhotoNote(UUID messageId, String note) {
        // a narrow update: the turn may still be writing the same row
        messageRepository.updatePhotoNote(messageId, note);
    }

    /** mezo-r36n9.314: the background note about a chat file, onto the file row. */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void storeFileNote(UUID fileId, String note) {
        chatFileRepository.updateFileNote(fileId, note);
    }
}
