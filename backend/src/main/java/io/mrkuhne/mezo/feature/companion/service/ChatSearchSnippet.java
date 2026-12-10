package io.mrkuhne.mezo.feature.companion.service;

import java.text.Normalizer;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * mezo-r36n9.315: the short piece of a message a search hit shows, with the [start, end) offsets of every match
 * inside it. Offsets are Java string indices, i.e. UTF-16 code units — what Swift's {@code String.utf16} counts.
 * Matching folds accents and case one character at a time, so offsets map straight back to the shown text.
 */
public final class ChatSearchSnippet {

    public record Snippet(String text, List<List<Integer>> highlights) {}

    static final int CONTEXT = 70;
    static final int LEAD = 160;
    private static final String ELLIPSIS = "…";

    private ChatSearchSnippet() {}

    /** Around the first match of {@code query}; when there is none, the message's start without highlights. */
    public static Snippet around(String content, String query) {
        String text = clean(content);
        String needle = fold(query.strip());
        String hay = fold(text);
        int first = needle.isEmpty() ? -1 : hay.indexOf(needle);
        if (first < 0) {
            return lead(content);
        }
        int start = Math.max(0, first - CONTEXT);
        if (start > 0) {
            int space = text.indexOf(' ', start);
            start = space >= 0 && space < first ? space + 1 : start;
        }
        int end = Math.min(text.length(), first + needle.length() + CONTEXT);
        if (end < text.length()) {
            int space = text.lastIndexOf(' ', end);
            end = space > first + needle.length() ? space : end;
        }
        String prefix = start > 0 ? ELLIPSIS : "";
        String body = text.substring(start, end);
        List<List<Integer>> ranges = new ArrayList<>();
        for (int at = hay.indexOf(needle, start); at >= 0 && at + needle.length() <= end;
             at = hay.indexOf(needle, at + needle.length())) {
            int from = prefix.length() + at - start;
            ranges.add(List.of(from, from + needle.length()));
        }
        return new Snippet(prefix + body + (end < text.length() ? ELLIPSIS : ""), List.copyOf(ranges));
    }

    /** The start of a message (meaning hits). */
    public static Snippet lead(String content) {
        String text = clean(content);
        if (text.length() <= LEAD) {
            return new Snippet(text, List.of());
        }
        int space = text.lastIndexOf(' ', LEAD);
        return new Snippet(text.substring(0, space > LEAD / 2 ? space : LEAD) + ELLIPSIS, List.of());
    }

    /** Drops Markdown marks the chat renders and collapses whitespace. */
    static String clean(String content) {
        return content == null ? "" : content.replaceAll("[*`#>]", "").replaceAll("\\s+", " ").strip();
    }

    /** One output char per input char: the base letter, lower-cased (ő → o, É → e). */
    static String fold(String text) {
        StringBuilder out = new StringBuilder(text.length());
        for (int i = 0; i < text.length(); i++) {
            char c = text.charAt(i);
            String base = Normalizer.normalize(String.valueOf(c), Normalizer.Form.NFD);
            char b = base.isEmpty() ? c : base.charAt(0);
            out.append(Character.isSurrogate(c) ? c : String.valueOf(b).toLowerCase(Locale.ROOT).charAt(0));
        }
        return out.toString();
    }
}
