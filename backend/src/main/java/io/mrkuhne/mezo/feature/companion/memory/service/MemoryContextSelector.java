package io.mrkuhne.mezo.feature.companion.memory.service;

import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.companion.memory.dto.RecallPlan;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryCandidateFusion.FusedCandidate;
import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModelComposer;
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
    /** Atlas 4.1: up to this long, the assistant half of a chat turn says nothing of its own ("Rendben, értem."). */
    private static final int ACKNOWLEDGEMENT_CHARS = 40;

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
        return select(ranked, maxTokenBudget, asOf, kindQuotas, maxItemsPerChatSource, null).selected();
    }

    /**
     * What a recall takes into the prompt.
     *
     * @param shortened Atlas 4.1: indexes of {@code selected} whose text is cut in the prompt
     * @param leftOut Atlas 4.1: the plan's count or character bound kept a memory out
     */
    public record Selected(List<FusedCandidate> selected, Set<Integer> shortened, boolean leftOut) {
    }

    /** {@link #select(List, int, LocalDate, Map, int)}, shaped by an Atlas 4.1 {@code plan} ({@code null} = none). */
    public Selected select(List<FusedCandidate> ranked, int maxTokenBudget, LocalDate asOf,
            Map<String, Double> kindQuotas, int maxItemsPerChatSource, RecallPlan plan) {
        int maxChars = Math.max(0, maxTokenBudget) * CHARS_PER_TOKEN;
        if (plan != null) {
            maxChars = Math.min(maxChars, Math.max(0, plan.maxChars()));
        }
        Selection selection = new Selection(maxChars, maxItemsPerChatSource, asOf, plan);
        fill(selection, ranked, maxChars, kindQuotas);
        List<FusedCandidate> selected = kindQuotas.isEmpty() ? List.copyOf(selection.selected)
                : selection.selected.stream().sorted(java.util.Comparator.comparingInt(ranked::indexOf)).toList();
        Set<Integer> shortened = new HashSet<>();
        for (int i = 0; i < selected.size(); i++) {
            if (selection.shortened.contains(selected.get(i))) {
                shortened.add(i);
            }
        }
        return new Selected(selected, Set.copyOf(shortened), selection.leftOut);
    }

    private static void fill(Selection selection, List<FusedCandidate> ranked, int maxChars,
            Map<String, Double> kindQuotas) {
        if (!kindQuotas.isEmpty()) {
            Map<String, Integer> groupBudget = new HashMap<>();
            kindQuotas.forEach((group, share) -> groupBudget.put(group, (int) Math.floor(maxChars * share)));
            selection.pass(ranked, groupBudget);
        }
        selection.pass(ranked, null);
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
        private final RecallPlan plan;
        private final Set<FusedCandidate> shortened = new HashSet<>();
        private int fullItems;
        private boolean leftOut;
        private int usedChars;

        private Selection(int maxChars, int maxItemsPerChatSource, LocalDate asOf, RecallPlan plan) {
            this.plan = plan;
            this.usedChars = plan == null
                    ? MemoryContextRenderer.headerLength() : MemoryContextRenderer.notedHeaderLength();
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
                    // Atlas 4.1: the two sides of a conflict share one form — whole when either would be
                    boolean cut = pair.stream().allMatch(this::cut);
                    int pairChars = pair.stream().mapToInt(item -> chars(item, cut)).sum();
                    if (!pair.isEmpty() && fitsCount(pair.size()) && usedChars + pairChars <= maxChars
                            && fitsGroup(pair, pairChars, groupBudget)) {
                        for (FusedCandidate member : pair) {
                            if (!selected.contains(member)) {
                                take(member, chars(member, cut), cut);
                            }
                        }
                    } else {
                        leftOut |= !pair.isEmpty() && groupBudget == null;
                    }
                    continue;
                }
                if ((!candidate.candidate().conflicting() && isNearDuplicate(candidate, selected))
                        || exceedsChatSourceCap(candidate, chatSourceCounts, maxItemsPerChatSource)
                        || saidElsewhere(candidate)) {
                    continue;
                }
                boolean cut = cut(candidate);
                int lineChars = chars(candidate, cut);
                if (!fitsCount(1) || usedChars + lineChars > maxChars
                        || !fitsGroup(List.of(candidate), lineChars, groupBudget)) {
                    leftOut |= groupBudget == null;
                    continue;
                }
                take(candidate, lineChars, cut);
            }
        }

        /** Atlas 4.1: past the plan's whole memories, and not pinned. */
        private boolean cut(FusedCandidate candidate) {
            return plan != null && fullItems >= plan.fullItems() && !candidate.candidate().pinned();
        }

        private int chars(FusedCandidate candidate, boolean cut) {
            return cut ? renderer.shortLineLength(candidate, asOf, plan.shortChars())
                    : renderer.candidateLineLength(candidate, asOf);
        }

        private boolean fitsCount(int more) {
            return plan == null || selected.size() + more <= plan.maxItems();
        }

        /** Atlas 4.1: another block of the prompt already says exactly this (an unresolved conflict always shows). */
        private boolean saidElsewhere(FusedCandidate candidate) {
            if (plan == null || candidate.candidate().conflicting()) {
                return false;
            }
            String told = told(candidate);
            return UserModelComposer.alreadySaid(told, plan.alreadySaid())
                    || plan.saidOfPeople().entrySet().stream().anyMatch(person ->
                            UserModelComposer.alreadySaidOf(person.getKey(), told, person.getValue()));
        }

        /** What a memory tells; for a chat turn answered with a bare acknowledgement, only the user's half. */
        private static String told(FusedCandidate candidate) {
            String content = candidate.candidate().content();
            if (content == null || !"chat_turn".equals(candidate.candidate().sourceKind())
                    || !content.startsWith(PromptPersona.USER_TURN_LABEL)) {
                return content == null ? "" : content;
            }
            int answer = content.indexOf(MemoryFence.STORED_ASSISTANT_LABEL);
            boolean acknowledged = answer < 0
                    || content.length() - answer - MemoryFence.STORED_ASSISTANT_LABEL.length() <= ACKNOWLEDGEMENT_CHARS;
            return acknowledged ? content.substring(PromptPersona.USER_TURN_LABEL.length(),
                    answer < 0 ? content.length() : answer) : content;
        }

        private boolean fitsGroup(List<FusedCandidate> items, int chars, Map<String, Integer> groupBudget) {
            if (groupBudget == null) {
                return true;
            }
            String group = quotaGroup(items.getFirst().candidate().sourceKind());
            return groupUsed.getOrDefault(group, 0) + chars <= groupBudget.getOrDefault(group, 0);
        }

        private void take(FusedCandidate candidate, int chars, boolean cut) {
            selected.add(candidate);
            if (!cut) {
                fullItems++;
            } else if (chars < renderer.candidateLineLength(candidate, asOf)) {
                shortened.add(candidate);
            }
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
