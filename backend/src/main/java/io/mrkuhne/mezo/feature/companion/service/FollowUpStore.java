package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.List;
import java.util.UUID;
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

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void store(UUID messageId, List<String> followUps) {
        messageRepository.findById(messageId).ifPresent(row -> {
            row.setFollowUps(followUps);
            messageRepository.save(row);
        });
    }

    /** mezo-r36n9.313: the background note about a question's photos, onto the question row. */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void storePhotoNote(UUID messageId, String note) {
        messageRepository.findById(messageId).ifPresent(row -> {
            row.setPhotoNote(note);
            messageRepository.save(row);
        });
    }
}
