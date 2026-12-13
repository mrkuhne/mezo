package io.mrkuhne.mezo.feature.atlas.review.service;

import io.mrkuhne.mezo.feature.atlas.core.text.AtlasTextGuard;
import io.mrkuhne.mezo.feature.atlas.review.config.ReviewProperties;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Decides whether a model's wording of one scene may replace the computed narrative. Pure, deterministic and strict:
 * every number must exist in the scene's fact sheet, every name and every claim of a record or milestone must be
 * there too, and the text must be free of markup, causal language, drama and medical terms. A violation is a stable
 * code; the caller keeps the computed narrative.
 */
public final class NarrationGuard {

    private static final Pattern NUMBER = Pattern.compile("\\d+(?:[.,]\\d+)?");
    private static final Pattern WORD = Pattern.compile("[\\p{L}][\\p{L}'’-]*");
    private static final Pattern QUOTED = Pattern.compile("[„\"“«]([^„\"“”»«]{2,60})[”\"“»]");
    private static final int PREFIX = 4;

    private final ReviewProperties.Guard guard;

    public NarrationGuard(ReviewProperties.Guard guard) {
        this.guard = guard;
    }

    /** Empty when the wording is acceptable for a scene whose fact sheet is {@code factLines}. */
    public List<String> violations(String candidate, List<String> factLines) {
        List<String> found = new ArrayList<>();
        if (candidate == null || candidate.isBlank()) {
            found.add("empty");
            return found;
        }
        found.addAll(AtlasTextGuard.violations(candidate, guard.maxChars()));
        String sheet = String.join("\n", factLines == null ? List.of() : factLines);
        Set<String> allowedNumbers = numbers(sheet);
        for (String number : numbers(candidate)) {
            if (!allowedNumbers.contains(number)) {
                found.add("number_not_in_facts");
                break;
            }
        }
        if (containsInventedName(candidate, sheet)) {
            found.add("name_not_in_facts");
        }
        String lowerCandidate = candidate.toLowerCase(Locale.ROOT);
        String lowerSheet = sheet.toLowerCase(Locale.ROOT);
        for (String term : guard.claimTerms()) {
            if (lowerCandidate.contains(term.toLowerCase(Locale.ROOT)) && !lowerSheet.contains(term.toLowerCase(Locale.ROOT))) {
                found.add("claim_not_in_facts");
                break;
            }
        }
        if (containsAny(candidate, guard.causalTerms())) {
            found.add("causal_language");
        }
        if (containsAny(candidate, guard.dramaTerms())) {
            found.add("dramatization");
        }
        if (containsAny(candidate, guard.medicalTerms())) {
            found.add("medical_term");
        }
        return found.stream().distinct().toList();
    }

    /** True when the text contains one of the terms (case-insensitive substring). */
    public static boolean containsAny(String text, List<String> terms) {
        if (text == null) {
            return false;
        }
        String lower = text.toLowerCase(Locale.ROOT);
        for (String term : terms) {
            if (!term.isBlank() && lower.contains(term.toLowerCase(Locale.ROOT))) {
                return true;
            }
        }
        return false;
    }

    /** Numbers in a text, normalised: decimal point, no trailing zeros, no leading zeros. */
    static Set<String> numbers(String text) {
        Set<String> out = new LinkedHashSet<>();
        Matcher m = NUMBER.matcher(text);
        while (m.find()) {
            out.add(normalise(m.group()));
        }
        return out;
    }

    static String normalise(String number) {
        String n = number.replace(',', '.');
        if (n.contains(".")) {
            n = n.replaceAll("0+$", "").replaceAll("\\.$", "");
        }
        n = n.replaceFirst("^0+(?=\\d)", "");
        return n;
    }

    /** A capitalised word that does not start a sentence, or a quoted phrase, that the fact sheet does not carry. */
    private static boolean containsInventedName(String candidate, String sheet) {
        Set<String> sheetWords = new LinkedHashSet<>();
        Matcher sw = WORD.matcher(sheet.toLowerCase(Locale.ROOT));
        while (sw.find()) {
            sheetWords.add(sw.group());
        }
        Matcher q = QUOTED.matcher(candidate);
        while (q.find()) {
            if (!sheet.toLowerCase(Locale.ROOT).contains(q.group(1).strip().toLowerCase(Locale.ROOT))) {
                return true;
            }
        }
        Matcher m = WORD.matcher(candidate);
        while (m.find()) {
            String word = m.group();
            if (word.length() < 3 || !Character.isUpperCase(word.charAt(0)) || startsSentence(candidate, m.start())) {
                continue;
            }
            if (!known(word.toLowerCase(Locale.ROOT), sheetWords)) {
                return true;
            }
        }
        return false;
    }

    private static boolean startsSentence(String text, int index) {
        int i = index - 1;
        while (i >= 0 && (Character.isWhitespace(text.charAt(i)) || text.charAt(i) == '"' || text.charAt(i) == '„')) {
            i--;
        }
        return i < 0 || ".!?:\n".indexOf(text.charAt(i)) >= 0;
    }

    private static boolean known(String word, Set<String> sheetWords) {
        if (sheetWords.contains(word)) {
            return true;
        }
        if (word.length() < PREFIX) {
            return false;
        }
        String prefix = word.substring(0, PREFIX);
        for (String w : sheetWords) {
            if (w.length() >= PREFIX && (w.startsWith(prefix) || word.startsWith(w.substring(0, PREFIX)))) {
                return true;
            }
        }
        return false;
    }
}
