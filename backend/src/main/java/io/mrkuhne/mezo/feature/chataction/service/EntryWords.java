package io.mrkuhne.mezo.feature.chataction.service;

import java.text.Normalizer;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.function.Function;

/**
 * Finds what the owner named among his own things. The model only passes his words („az omegát", „csirkés rizs"), so
 * accents, case and Hungarian endings must not matter; a single letter must („D-vitamin" is never „C-vitamin").
 */
public final class EntryWords {

    private static final int MIN_STEM = 3;

    private EntryWords() {
    }

    /** The items {@code words} may mean: the exact name if there is one, else the ones holding every word. */
    public static <T> List<T> find(String words, List<T> items, Function<T, String> name) {
        List<String> asked = split(words);
        if (asked.isEmpty()) {
            return List.of();
        }
        List<T> exact = items.stream().filter(i -> split(name.apply(i)).equals(asked)).toList();
        return exact.isEmpty()
            ? items.stream().filter(i -> {
                List<String> has = split(name.apply(i));
                return asked.stream().allMatch(a -> has.stream().anyMatch(h -> same(a, h)));
            }).toList()
            : exact;
    }

    private static List<String> split(String s) {
        String plain = Normalizer.normalize(s == null ? "" : s, Normalizer.Form.NFD).replaceAll("\\p{M}", "");
        return Arrays.stream(plain.toLowerCase(Locale.ROOT).split("[^a-z0-9]+"))
            .filter(w -> !w.isEmpty() && !List.of("a", "az").contains(w)).toList();
    }

    /** The same word with another ending: one is the start of the other, or only the last two letters differ. */
    private static boolean same(String a, String b) {
        if (a.equals(b)) {
            return true;
        }
        int shorter = Math.min(a.length(), b.length());
        if (shorter < MIN_STEM || Character.isDigit(a.charAt(0)) || Character.isDigit(b.charAt(0))) {
            return false;
        }
        int common = 0;
        while (common < shorter && a.charAt(common) == b.charAt(common)) {
            common++;
        }
        return common >= Math.max(MIN_STEM, shorter - 1) || common >= MIN_STEM + 1 && common >= shorter - 2;
    }
}
