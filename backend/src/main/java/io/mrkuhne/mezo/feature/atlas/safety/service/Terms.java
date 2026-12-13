package io.mrkuhne.mezo.feature.atlas.safety.service;

import java.text.Normalizer;
import java.util.List;
import java.util.Locale;
import java.util.regex.Pattern;

/** Accent- and case-blind term matching: a plain phrase is "contained in", an entry starting with {@code re:} is a regex. */
public final class Terms {

    private static final Pattern MARKS = Pattern.compile("\\p{M}+");

    private Terms() {
    }

    public static String fold(String text) {
        return MARKS.matcher(Normalizer.normalize(text == null ? "" : text, Normalizer.Form.NFD)).replaceAll("")
            .toLowerCase(Locale.ROOT);
    }

    public static boolean containsAny(String folded, List<String> terms) {
        for (String term : terms) {
            if (term.startsWith("re:")) {
                if (Pattern.compile(fold(term.substring(3))).matcher(folded).find()) {
                    return true;
                }
            } else if (folded.contains(fold(term))) {
                return true;
            }
        }
        return false;
    }
}
