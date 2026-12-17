package io.mrkuhne.mezo.feature.companion.service;

import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * mezo-r36n9.391 — the planner only decides whether to look more up, so it reads each memory's first lines; the
 * answering call still gets every memory whole. The full gists were most of a planning call's input (30–40 thousand
 * characters, twice per question). A memory keeps its label, date and source reference, so a later
 * read_personal_records can still fetch the whole original.
 */
final class PlannerContext {

    static final int MEMORY_CHARS = 400;
    private static final String HEADER = "[Hosszú távú memória]\n";
    /** One rendered memory starts a line with "- label|yyyy-mm-dd" (MemoryContextRenderer); a bullet inside a
     *  past answer does not. */
    private static final Pattern ITEM = Pattern.compile("(?m)^- [^|\\n]{1,60}\\|(?:\\d{4}-\\d{2}-\\d{2}|n/a)\\|");
    private static final Pattern REFERENCE = Pattern.compile("\\s*(\\[source=[^\\]]*\\])\\s*$");

    private PlannerContext() {}

    static String trimMemories(String context, int maxChars) {
        if (context == null) {
            return null;
        }
        int start = context.indexOf(HEADER);
        if (start < 0) {
            return context;
        }
        int bodyStart = start + HEADER.length();
        int end = context.indexOf("\n\n[", bodyStart);
        // Atlas 1.4 (trust-fence): a fenced memories block ends at its closing marker, the next block opens a fence
        int fenceClose = context.indexOf("\n" + io.mrkuhne.mezo.feature.companion.memory.service.MemoryFence.CLOSE,
                bodyStart);
        if (fenceClose >= 0 && (end < 0 || fenceClose < end)) {
            end = fenceClose;
        }
        if (end < 0) {
            end = context.length();
        }
        String body = context.substring(bodyStart, end);
        Matcher m = ITEM.matcher(body);
        StringBuilder out = new StringBuilder();
        int from = -1;
        while (m.find()) {
            if (from >= 0) {
                out.append(trimItem(body.substring(from, m.start()), maxChars));
            } else if (m.start() > 0) {
                out.append(body, 0, m.start());
            }
            from = m.start();
        }
        if (from < 0) {
            return context;
        }
        out.append(trimItem(body.substring(from), maxChars));
        return context.substring(0, bodyStart) + out + context.substring(end);
    }

    private static String trimItem(String item, int maxChars) {
        String trailing = item.endsWith("\n") ? "\n" : "";
        String text = item.stripTrailing();
        Matcher ref = REFERENCE.matcher(text);
        String reference = "";
        if (ref.find()) {
            reference = " " + ref.group(1);
            text = text.substring(0, ref.start());
        }
        if (text.length() <= maxChars) {
            return text + reference + trailing;
        }
        return text.substring(0, maxChars).stripTrailing() + "…" + reference + trailing;
    }
}
