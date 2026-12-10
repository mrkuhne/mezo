package io.mrkuhne.mezo.feature.companion.memory.service;

import io.mrkuhne.mezo.feature.companion.memory.service.MemoryCandidateFusion.FusedCandidate;
import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/** Greedy stable selection with duplicate, source-conversation and exact token-budget bounds. */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class MemoryContextSelector {

    private static final int CHARS_PER_TOKEN = 3;
    private static final int MAX_ITEMS_PER_CHAT_SOURCE = 2;

    private final MemoryContextRenderer renderer;

    public List<FusedCandidate> select(List<FusedCandidate> ranked, int maxTokenBudget) {
        return select(ranked, maxTokenBudget, null);
    }

    public List<FusedCandidate> select(
            List<FusedCandidate> ranked, int maxTokenBudget, LocalDate asOf) {
        return select(ranked, maxTokenBudget, asOf, Map.of(), MAX_ITEMS_PER_CHAT_SOURCE);
    }

    /**
     * mezo-r36n9.371: the quota-shaped selection of the chat recall. With quotas, a first pass gives every group
     * ({@link #quotaGroup}) at most its share of the character budget, in rank order; a second pass spills whatever
     * budget is left to the remaining candidates, again in rank order. The result keeps the ranked order. Empty
     * quotas = the single greedy pass every other policy has always had.
     */
    public List<FusedCandidate> select(List<FusedCandidate> ranked, int maxTokenBudget, LocalDate asOf,
            Map<String, Double> kindQuotas, int maxItemsPerChatSource) {
        int maxChars = Math.max(0, maxTokenBudget) * CHARS_PER_TOKEN;
        Selection selection = new Selection(maxChars, maxItemsPerChatSource, asOf);
        if (!kindQuotas.isEmpty()) {
            Map<String, Integer> groupBudget = new HashMap<>();
            kindQuotas.forEach((group, share) -> groupBudget.put(group, (int) Math.floor(maxChars * share)));
            selection.pass(ranked, groupBudget);
        }
        selection.pass(ranked, null);
        if (kindQuotas.isEmpty()) {
            return List.copyOf(selection.selected);
        }
        return selection.selected.stream()
                .sorted(java.util.Comparator.comparingInt(ranked::indexOf))
                .toList();
    }

    /** The quota group of a memory kind; unknown future kinds count as the user's own writing. */
    public static String quotaGroup(String sourceKind) {
        if (sourceKind == null) {
            return "own";
        }
        return switch (sourceKind) {
            case "chat_turn" -> "chat";
            case "daily_summary" -> "days";
            case "weekly_summary", "monthly_summary" -> "periods";
            default -> "own";
        };
    }

    /** One selection's running state, shared by the quota pass and the spill-over pass. */
    private final class Selection {
        private final int maxChars;
        private final int maxItemsPerChatSource;
        private final LocalDate asOf;
        private final List<FusedCandidate> selected = new ArrayList<>();
        private final Map<Object, Integer> chatSourceCounts = new HashMap<>();
        private final Map<String, Integer> groupUsed = new HashMap<>();
        private int usedChars = MemoryContextRenderer.headerLength();

        private Selection(int maxChars, int maxItemsPerChatSource, LocalDate asOf) {
            this.maxChars = maxChars;
            this.maxItemsPerChatSource = maxItemsPerChatSource;
            this.asOf = asOf;
        }

        /** @param groupBudget null = no per-group cap (the spill-over / plain pass) */
        private void pass(List<FusedCandidate> ranked, Map<String, Integer> groupBudget) {
            for (int index = 0; index < ranked.size(); index++) {
                FusedCandidate candidate = ranked.get(index);
                if (selected.contains(candidate)) {
                    continue;
                }
                if (candidate.candidate().conflictingWithId() != null) {
                    List<FusedCandidate> pair = conflictPair(ranked, index, selected);
                    int pairChars = pair.stream().mapToInt(item -> renderer.candidateLineLength(item, asOf)).sum();
                    if (!pair.isEmpty() && usedChars + pairChars <= maxChars && fitsGroup(pair, pairChars, groupBudget)) {
                        for (FusedCandidate member : pair) {
                            if (!selected.contains(member)) {
                                take(member, renderer.candidateLineLength(member, asOf));
                            }
                        }
                    }
                    continue;
                }
                if ((!candidate.candidate().conflicting() && isNearDuplicate(candidate, selected))
                        || exceedsChatSourceCap(candidate, chatSourceCounts, maxItemsPerChatSource)) {
                    continue;
                }
                int lineChars = renderer.candidateLineLength(candidate, asOf);
                if (usedChars + lineChars > maxChars || !fitsGroup(List.of(candidate), lineChars, groupBudget)) {
                    continue;
                }
                take(candidate, lineChars);
            }
        }

        private boolean fitsGroup(List<FusedCandidate> items, int chars, Map<String, Integer> groupBudget) {
            if (groupBudget == null) {
                return true;
            }
            String group = quotaGroup(items.getFirst().candidate().sourceKind());
            return groupUsed.getOrDefault(group, 0) + chars <= groupBudget.getOrDefault(group, 0);
        }

        private void take(FusedCandidate candidate, int chars) {
            selected.add(candidate);
            usedChars += chars;
            groupUsed.merge(quotaGroup(candidate.candidate().sourceKind()), chars, Integer::sum);
            incrementChatSource(candidate, chatSourceCounts);
        }
    }

    private static List<FusedCandidate> conflictPair(
            List<FusedCandidate> ranked, int index, List<FusedCandidate> selected) {
        FusedCandidate seed = ranked.get(index);
        List<FusedCandidate> pair = new ArrayList<>();
        if (!selected.contains(seed)) {
            pair.add(seed);
        }
        ranked.stream()
                .filter(item -> item.candidate().stableId().equals(seed.candidate().conflictingWithId()))
                .filter(item -> !selected.contains(item))
                .findFirst()
                .ifPresent(pair::add);
        return pair.size() == 2 ? pair : List.of();
    }

    private static boolean isNearDuplicate(FusedCandidate candidate, List<FusedCandidate> selected) {
        Set<String> candidateTokens = tokens(candidate.candidate().content());
        return selected.stream().filter(item -> !item.candidate().conflicting()).anyMatch(item -> {
            Set<String> existingTokens = tokens(item.candidate().content());
            if (candidateTokens.equals(existingTokens)) {
                return true;
            }
            Set<String> intersection = new HashSet<>(candidateTokens);
            intersection.retainAll(existingTokens);
            Set<String> union = new HashSet<>(candidateTokens);
            union.addAll(existingTokens);
            return !union.isEmpty() && intersection.size() / (double) union.size() >= 0.80;
        });
    }

    private static Set<String> tokens(String content) {
        String normalized = ToolText.fold(content == null ? "" : content)
                .replaceAll("[^a-z0-9]+", " ").trim();
        return normalized.isBlank() ? Set.of() : new HashSet<>(Arrays.asList(normalized.split(" +")));
    }

    private static boolean exceedsChatSourceCap(FusedCandidate candidate, Map<Object, Integer> counts, int cap) {
        return "chat_turn".equals(candidate.candidate().sourceKind())
                && counts.getOrDefault(diversityKey(candidate), 0) >= cap;
    }

    private static void incrementChatSource(FusedCandidate candidate, Map<Object, Integer> counts) {
        if ("chat_turn".equals(candidate.candidate().sourceKind())) {
            counts.merge(diversityKey(candidate), 1, Integer::sum);
        }
    }

    private static Object diversityKey(FusedCandidate candidate) {
        return candidate.candidate().diversityGroupId() != null
                ? candidate.candidate().diversityGroupId() : candidate.candidate().sourceId();
    }
}
