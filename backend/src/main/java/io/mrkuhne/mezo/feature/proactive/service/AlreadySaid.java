package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.boop.repository.BoopBriefRepository;
import io.mrkuhne.mezo.feature.companion.repository.DayReviewRepository;
import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEntity;
import io.mrkuhne.mezo.feature.proactive.repository.CompanionMessageRepository;
import io.mrkuhne.mezo.techcore.text.SafeTruncate;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/**
 * What the owner has already read in the app when a daily message is written (mezo-r36n9.574): the day's brief, the
 * reviews of yesterday and today, and today's earlier messages. The model gets it to stay off, so the message card
 * never repeats the page it opens from. Stored rows only; nothing is generated here.
 */
@Slf4j
@Component
@RequiredArgsConstructor
class AlreadySaid {

    static final String HEADER = "MÁR OLVASTA AZ APPBAN";
    private static final int LINE_MAX_CHARS = 600;

    private final BoopBriefRepository briefs;
    private final DayReviewRepository reviews;
    private final CompanionMessageRepository messages;
    private final ObjectMapper mapper;

    /** "" when he has read nothing yet, or for a kind the app does not show. */
    String block(UUID userId, LocalDate date, String kind) {
        if (!CompanionMessageEntity.DAILY_KINDS.contains(kind)) {
            return "";
        }
        var lines = new ArrayList<String>();
        briefs.findByCreatedByAndDate(userId, date).ifPresent(brief -> lines.addAll(brief(brief.getPayload())));
        for (LocalDate day : List.of(date.minusDays(1), date)) {
            reviews.findByCreatedByAndDate(userId, day)
                .filter(review -> review.getEnvelope().narrative() != null)
                .ifPresent(review -> review.getEnvelope().narrative()
                    .forEach(text -> add(lines, "nap értékelése, " + FeedDays.of(day, date), text)));
        }
        messages.findByCreatedByAndMessageDateOrderByGeneratedAtAsc(userId, date).stream()
            .filter(message -> CompanionMessageEntity.DAILY_KINDS.contains(message.getKind()))
            .forEach(message -> add(lines, "mai korábbi üzeneted", String.join(" ", message.getContent().body())));
        return lines.isEmpty() ? "" : "[" + HEADER + " — ezeket ne mondd el újra]\n" + String.join("\n", lines) + "\n";
    }

    private List<String> brief(String payload) {
        var lines = new ArrayList<String>();
        try {
            JsonNode json = mapper.readTree(payload);
            json.path("brief").forEach(line -> add(lines, "mai eligazítás", line.path("text").asText("")));
            add(lines, "tipp ma estére", json.path("tonightTip").asText(""));
            add(lines, "tipp a következő étkezéshez", json.path("nextMealTip").asText(""));
        } catch (RuntimeException e) {
            log.warn("Unreadable day brief — the message is written without it", e);
        }
        return lines;
    }

    private static void add(List<String> lines, String label, String text) {
        if (text != null && !text.isBlank()) {
            lines.add("- " + label + ": " + SafeTruncate.truncate(text.strip().replaceAll("\\s+", " "), LINE_MAX_CHARS));
        }
    }
}
