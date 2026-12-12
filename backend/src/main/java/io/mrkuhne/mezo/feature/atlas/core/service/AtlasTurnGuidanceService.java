package io.mrkuhne.mezo.feature.atlas.core.service;

import io.mrkuhne.mezo.feature.atlas.core.turn.AtlasTurnGuidance;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Service;

/**
 * Joins what every capability has to say about the turn. One failing capability never costs the turn its answer: its
 * guidance is skipped and logged without the message text.
 */
@Slf4j
@Service
public class AtlasTurnGuidanceService {

    /** Guidance is context the model reads on every turn, so it stays small. */
    static final int MAX_CHARS = 2400;

    private final ObjectProvider<AtlasTurnGuidance> guidances;

    public AtlasTurnGuidanceService(ObjectProvider<AtlasTurnGuidance> guidances) {
        this.guidances = guidances;
    }

    /** The joined guidance, or an empty string when nobody has anything to say. */
    public String collect(UUID owner, String userMessage) {
        List<AtlasTurnGuidance> ordered = guidances.stream()
            .sorted(Comparator.comparingInt(AtlasTurnGuidance::order))
            .toList();
        StringBuilder joined = new StringBuilder();
        for (AtlasTurnGuidance guidance : ordered) {
            String part;
            try {
                part = guidance.guidance(owner, userMessage == null ? "" : userMessage).orElse("");
            } catch (RuntimeException e) {
                log.warn("Atlas turn guidance skipped: {} failed with {}", guidance.getClass().getSimpleName(),
                    e.getClass().getSimpleName());
                continue;
            }
            if (part == null || part.isBlank()) {
                continue;
            }
            String text = part.strip();
            if (joined.length() + text.length() + 2 > MAX_CHARS) {
                break;
            }
            if (!joined.isEmpty()) {
                joined.append("\n\n");
            }
            joined.append(text);
        }
        return joined.toString();
    }
}
