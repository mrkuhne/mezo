package io.mrkuhne.mezo.feature.companion.context;

import io.mrkuhne.mezo.feature.companion.CompanionLlm.Role;
import io.mrkuhne.mezo.feature.companion.CompanionLlm.Turn;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties.ContextLimits;
import io.mrkuhne.mezo.feature.companion.memory.dto.RecallPlan;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Atlas 4.1 (mezo-r36n9.485.12): the character budget of one chat request, and what gives way when it is over. Pure:
 * lengths and texts in, lengths and texts out.
 *
 * <p>Order of giving way: the graph lines (empty since Atlas 5.2a), the picture's detail, the recall's tail, the stored
 * tool data of older messages, then the oldest messages. Never: the voice and the rules, what he said about himself,
 * the forget / remember / pause notes, the day block, the question, and the last {@code keepMessages} messages.
 */
public final class ContextBudget {

    /** The recall keeps this much even when the other blocks used the personal budget up. */
    public static final int RECALL_FLOOR = 3_000;
    /** Set aside for this turn's tool results, whose digest has its own cap (outcome-max-chars-total). */
    public static final int TOOL_RESERVE = 40_000;
    static final String IN_TOOL_RESULT = "(A felidézett emlékek az eszköz eredményében vannak.)";

    /** What {@code ConversationHistory.render} puts before each stored tool result. */
    private static final String EVIDENCE = "\n[Korábbi eszközadat — ";
    /** How {@code PeopleSnapshotBlock} starts the line of what is known about a person. */
    private static final String PERSON_FACTS = "  tudás: ";
    /** One rendered memory starts a line with "- label|yyyy-mm-dd|" (MemoryContextRenderer) and may have several
     *  lines; a bullet inside its text does not look like this. */
    public static final Pattern MEMORY_START = Pattern.compile("(?m)^- [^|\\n]{1,60}\\|(?:\\d{4}-\\d{2}-\\d{2}|n/a)\\|");
    /** What ends a memory: its source reference, at the end of a line. */
    private static final Pattern MEMORY_END = Pattern.compile("(?m)(\\[source=[^\\]\\n]+])$\\n?");

    private ContextBudget() {
    }

    /** {@code otherChars}: everything personal in the request except the detail and the recall itself. */
    public static RecallPlan recallPlan(ContextDepth depth, ContextLimits limits, int otherChars,
            List<String> alreadySaid, Map<String, List<String>> saidOfPeople) {
        int room = Math.max(RECALL_FLOOR, personal(depth, limits) - otherChars);
        return depth == ContextDepth.WIDE
                ? new RecallPlan(Integer.MAX_VALUE, Integer.MAX_VALUE, limits.recallShortChars(), room, alreadySaid,
                        saidOfPeople)
                : new RecallPlan(limits.recallItems(), limits.recallFullItems(), limits.recallShortChars(),
                        Math.min(limits.recallChars(), room), alreadySaid, saidOfPeople);
    }

    /** The picture's detail, cut so that an ordinary recall still has its room. */
    public static String detail(ContextDepth depth, ContextLimits limits, int otherChars, String detail) {
        return fitLines(detail, personal(depth, limits) - otherChars - limits.recallChars());
    }

    private static int personal(ContextDepth depth, ContextLimits limits) {
        return depth == ContextDepth.WIDE ? limits.personalCharsWide() : limits.personalChars();
    }

    /** The block's first whole lines within {@code maxChars}; „” when no item line would be left. */
    public static String fitLines(String block, int maxChars) {
        if (block == null || block.length() <= maxChars) {
            return block == null ? "" : block;
        }
        int end = maxChars <= 0 ? -1 : block.lastIndexOf('\n', maxChars - 1);
        String kept = end < 0 ? "" : block.substring(0, end + 1);
        return kept.startsWith("- ") || kept.contains("\n- ") ? kept : "";
    }

    /** What is left for the past messages beside {@code requestChars} (prompt, context, question). */
    public static int historyRoom(ContextLimits limits, int requestChars) {
        return Math.max(0, limits.totalChars() - TOOL_RESERVE - requestChars);
    }

    /**
     * @param evidenceChars characters of old tool data taken out
     * @param droppedTurns how many of the oldest messages were left out
     * @param over the messages that are never dropped are over the room by themselves
     */
    public record History(List<Turn> turns, int evidenceChars, int droppedTurns, boolean over) {
    }

    public static History trimHistory(List<Turn> history, int room, int keepMessages) {
        int chars = chars(history);
        if (chars <= room) {
            return new History(history, 0, 0, false);
        }
        List<Turn> turns = new ArrayList<>(history);
        int cut = Math.max(0, turns.size() - keepMessages);
        int evidence = 0;
        for (int i = 0; i < cut && chars - evidence > room; i++) {
            Turn turn = turns.get(i);
            int from = turn.role() == Role.ASSISTANT ? turn.content().indexOf(EVIDENCE) : -1;
            if (from >= 0) {
                evidence += turn.content().length() - from;
                turns.set(i, new Turn(turn.role(), turn.content().substring(0, from)));
            }
        }
        chars -= evidence;
        int dropped = 0;
        while (dropped < cut && (chars > room || (dropped > 0 && turns.get(dropped).role() == Role.ASSISTANT))) {
            chars -= turns.get(dropped++).content().length();
        }
        return new History(List.copyOf(turns.subList(dropped, turns.size())), evidence, dropped, chars > room);
    }

    public static int chars(List<Turn> turns) {
        return turns.stream().mapToInt(turn -> turn.content().length()).sum();
    }

    /** What a block says: its "- " items. */
    public static List<String> saidLines(String block) {
        return block == null ? List.of()
                : block.lines().filter(line -> line.startsWith("- ")).map(line -> line.substring(2)).toList();
    }

    /** What the people block says of each person: the pieces of the "tudás:" line under „Név — kapcsolat · …”. */
    public static Map<String, List<String>> saidOfPeople(String block) {
        Map<String, List<String>> said = new LinkedHashMap<>();
        String person = "";
        for (String line : block == null ? List.<String>of() : block.lines().toList()) {
            if (line.startsWith(PERSON_FACTS) && !person.isBlank()) {
                said.computeIfAbsent(person, name -> new ArrayList<>())
                        .addAll(List.of(line.substring(PERSON_FACTS.length()).split(" · ")));
            } else {
                int name = line.indexOf(" — ");
                person = name < 0 ? "" : line.substring(0, name);
            }
        }
        return said;
    }

    public record Deduplicated(String context, int dropped) {
    }

    /**
     * {@code context} without the recalled memories this turn's tool results carry too (matched by the whole source
     * reference, so only the same memory counts). The result has the memory whole; the recalled one may be shortened.
     */
    public static Deduplicated withoutRepeats(String context, String toolResults) {
        if (toolResults.isBlank()) {
            return new Deduplicated(context, 0);
        }
        Matcher start = MEMORY_START.matcher(context);
        Matcher end = MEMORY_END.matcher(context);
        StringBuilder kept = new StringBuilder();
        int from = 0;
        int dropped = 0;
        int left = 0;
        int firstDropped = -1;
        boolean found = start.find();
        while (found) {
            int begin = start.start();
            int first = start.end();
            found = start.find();
            if (!end.find(first) || (found && end.start() > start.start())) {
                continue; // a memory without a reference: nothing to match it by
            }
            if (!toolResults.contains(end.group(1))) {
                left++;
                continue;
            }
            kept.append(context, from, begin);
            if (firstDropped < 0) {
                firstDropped = kept.length();
            }
            from = end.end();
            dropped++;
        }
        if (dropped == 0) {
            return new Deduplicated(context, 0);
        }
        kept.append(context, from, context.length());
        if (left == 0) {
            kept.insert(firstDropped, IN_TOOL_RESULT + "\n");
        }
        return new Deduplicated(kept.toString(), dropped);
    }
}
