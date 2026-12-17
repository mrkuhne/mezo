package io.mrkuhne.mezo.feature.companion.memory.service;

import io.mrkuhne.mezo.feature.companion.memory.config.MemoryPlatformProperties;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryCandidate;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryContextItem;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryCandidateFusion.FusedCandidate;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/** Renders selected memories without cutting item content and with explicit provenance indicators. */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class MemoryContextRenderer {

    private static final String HEADER = "[Hosszú távú memória]\n";
    private static final int CHARS_PER_TOKEN = 3;

    private final MemoryPlatformProperties properties;
    /** Atlas 1.4 (trust-fence): Boop's half of a recalled chat turn carries its provenance label; off = unchanged. */
    private final MemoryFence fence;

    public String render(List<MemoryContextItem> items, int maxTokenBudget) {
        int maxChars = Math.max(0, maxTokenBudget) * CHARS_PER_TOKEN;
        if (items.isEmpty() || HEADER.length() > maxChars) {
            return "";
        }
        StringBuilder result = new StringBuilder(HEADER);
        for (MemoryContextItem item : items) {
            String line = line(item.label(), item.occurredOn(), item.indicator(), content(item.sourceKind(), item.content()), item.sourceKind(), item.sourceId(), item.memoryItemId());
            if (result.length() + line.length() > maxChars) {
                continue;
            }
            result.append(line);
        }
        return result.length() == HEADER.length() ? "" : result.toString().stripTrailing();
    }

    public String indicator(MemoryCandidate candidate, LocalDate asOf) {
        List<String> indicators = new ArrayList<>();
        if (candidate.conflicting()) {
            indicators.add("conflict");
        }
        if (candidate.sourceKind().contains("weekly") || candidate.sourceKind().contains("monthly")) {
            indicators.add("summary");
        }
        if (candidate.occurredOn() != null && asOf != null
                && ChronoUnit.DAYS.between(candidate.occurredOn(), asOf) > properties.indicators().oldAfterDays()) {
            indicators.add("old");
        }
        return String.join("+", indicators);
    }

    public static int headerLength() {
        return HEADER.length();
    }

    public int candidateLineLength(FusedCandidate candidate, LocalDate asOf) {
        MemoryCandidate item = candidate.candidate();
        return line(item.label(), item.occurredOn(), indicator(item, asOf), content(item.sourceKind(), item.content()), item.sourceKind(), item.sourceId(), item.memoryItemId()).length();
    }

    private String content(String kind, String content) {
        return "chat_turn".equals(kind) ? fence.labelBoopSaid(content) : content;
    }

    private static String line(String label, LocalDate occurredOn, String indicator, String content, String kind, java.util.UUID sourceId, java.util.UUID itemId) {
        String safeLabel = label == null || label.isBlank() ? "emlék" : label;
        String date = occurredOn == null ? "n/a" : occurredOn.toString();
        String marker = indicator == null || indicator.isBlank() ? "" : "|" + indicator;
        String source = switch (kind) {
            case "chat_turn" -> "ai_message";
            case "weekly_summary", "monthly_summary" -> "period_summary";
            case "reflection" -> "ritual_day";
            case "decision" -> "decision_entry";
            case "gratitude" -> "gratitude_entry";
            case "activity_note" -> "activity_log";
            case "checkin_note" -> "check_in";
            default -> kind;
        };
        String reference = sourceId == null ? "" : " [source=" + source + ";id=" + sourceId
                + (itemId == null ? "" : ";memory_item=" + itemId) + "]";
        return "- " + safeLabel + "|" + date + marker + "|" + content + reference + "\n";
    }
}
