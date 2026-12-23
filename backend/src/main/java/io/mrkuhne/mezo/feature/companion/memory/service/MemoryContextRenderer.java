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
import java.util.Set;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/** Renders selected memories without cutting item content and with explicit provenance indicators. */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class MemoryContextRenderer {

    private static final String HEADER = "[Hosszú távú memória]\n";
    /** Atlas 4.1: directly under the header, so the planner's trimmed copy of the block keeps it too. */
    static final String SELECTION_NOTE = "(Válogatás: a „…” végű sorok rövidítettek, és lehet több emlék is; a "
            + "részlet a search_personal_memory eszközzel kérhető le.)\n";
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

    /**
     * Atlas 4.1 (context-budget): the planned block — every item is in it (the selection already fitted them), those in
     * {@code shortened} cut to {@code shortChars}; {@code note}: the block says that there is more to look up.
     */
    public String renderPlanned(List<MemoryContextItem> items, Set<Integer> shortened, int shortChars, boolean note) {
        if (items.isEmpty()) {
            return "";
        }
        StringBuilder result = new StringBuilder(HEADER).append(note ? SELECTION_NOTE : "");
        for (int i = 0; i < items.size(); i++) {
            MemoryContextItem item = items.get(i);
            String content = content(item.sourceKind(), item.content());
            result.append(line(item.label(), item.occurredOn(), item.indicator(),
                    shortened.contains(i) ? shorten(content, shortChars) : content, item.sourceKind(),
                    item.sourceId(), item.memoryItemId()));
        }
        return result.toString().stripTrailing();
    }

    /** At most {@code maxChars} characters, cut at a word where one ends in the second half; „…” says it was cut. */
    static String shorten(String content, int maxChars) {
        if (content == null || content.length() <= maxChars) {
            return content;
        }
        String cut = content.substring(0, Math.max(1, maxChars - 1));
        if (Character.isHighSurrogate(cut.charAt(cut.length() - 1))) {
            cut = cut.substring(0, cut.length() - 1);
        }
        int space = cut.lastIndexOf(' ');
        return (space > cut.length() / 2 ? cut.substring(0, space) : cut).stripTrailing() + "…";
    }

    /** The length of the candidate's line with its text cut to {@code shortChars}. */
    public int shortLineLength(FusedCandidate candidate, LocalDate asOf, int shortChars) {
        MemoryCandidate item = candidate.candidate();
        return line(item.label(), item.occurredOn(), indicator(item, asOf),
                shorten(content(item.sourceKind(), item.content()), shortChars), item.sourceKind(), item.sourceId(),
                item.memoryItemId()).length();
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

    static int notedHeaderLength() {
        return HEADER.length() + SELECTION_NOTE.length();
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
