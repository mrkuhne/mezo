package io.mrkuhne.mezo.feature.lifelog.service;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.repository.AiOutputStateRepository;
import java.time.LocalDate;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

/** Where a feature notes the facts it has just written a stored text from (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class AiOutputStates {

    /** Raise it when what {@link FactFingerprint} signs changes: the texts are signed again instead of written again. */
    static final String FORM = "1";

    private final AiOutputStateRepository states;

    /**
     * @param fingerprint of the facts the text was given, not read again after the model answered; null when a source
     *                    could not be read: then the text is written again as soon as everything can be
     */
    public void written(UUID user, AiFeature feature, LocalDate periodStart, String fingerprint) {
        states.written(user, feature.name(), periodStart, fingerprint, FORM);
    }
}
