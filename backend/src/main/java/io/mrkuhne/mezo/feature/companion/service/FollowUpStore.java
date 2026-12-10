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
        messageRepository.findById(messageId).ifPresent(row -> {
            List<RecalledMemoriesEnvelope.Item> items = new java.util.ArrayList<>();
            if (row.getRecalledMemories() != null && row.getRecalledMemories().items() != null) {
                row.getRecalledMemories().items().stream()
                        .filter(i -> !CouncilAttribution.KIND.equals(i.kind())).forEach(items::add);
            }
            items.addAll(council);
            messageRepository.updateRecalledMemories(messageId, new RecalledMemoriesEnvelope(items));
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
