package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.techcore.text.TextFold;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Atlas 2.3 (mezo-r36n9.485.7, switch {@code explicit-remember}): „jegyezd meg” / "remember that" — the owner's explicit
 * request to remember what he says. Code decides, deliberately narrow, judged like {@link ForgetIntent}: only on the
 * user's own words (quoted spans, reported speech, translations and hypotheticals removed first), and the request must
 * open a clause („Jegyezd meg: …”, „…, jegyezd meg.”). A forget request always wins („ezt ne jegyezd meg”).
 *
 * <p>Precision over recall: a missed request leaves an ordinary proposal (one more tap); a false one would persist a
 * fact — even a health fact — without a yes. Statements and questions about remembering ("I remember that trip",
 * „emlékszel, mit mondtam?”, "do you remember…") never match.
 */
public final class RememberIntent {

    private static final String START = ForgetIntent.clauseStart();

    /** "can you …", "could you please …" — still a request. */
    private static final String ASK = "(?:(?:can|could|would|will)\\s+you\\s+(?:please\\s+)?)?";

    /**
     * What follows an English "remember that": the end of the clause, or a sentence about the user — but not a pointer
     * back at something said before ("remember that I told you…" recalls, it does not ask).
     */
    private static final String ABOUT_ME = "(?:\\s*(?:[.!,;:]|$)|(?=\\s+(?:i|i'm|im|i've|ive|my|we|we're|me|mine)\\b)"
            + "(?!\\s+(?:i|we)\\s+(?:told|said|mentioned|asked|talked|wrote)\\b))";

    /** One sentence with its closing marks. */
    private static final Pattern SENTENCE = Pattern.compile("[^.!?]+[.!?]*");

    /** "can you … ?", "could you please … ?" — the one question that is still a request. */
    private static final Pattern POLITE = Pattern.compile("\\b(?:can|could|would|will)\\s+you\\b");

    private static final Pattern HU = Pattern.compile(START + "(?:"
            + "(?:(?:ezt|azt)\\s+)?jegyezd\\s+(?:meg|fel)\\b"
            + "|ne\\s+(?:felejtsd\\s+el|feledd)\\s*,?\\s*hogy\\b"
            + "|tartsd\\s+(?:eszben|fejben)\\b"
            + "|emlekezz\\s+(?:ra|arra)\\s*,?\\s*hogy\\b)");

    private static final Pattern EN = Pattern.compile(START + ASK + "(?:"
            + "remember\\s*:"
            + "|remember\\s+(?:that|this)" + ABOUT_ME
            + "|keep\\s+in\\s+mind(?:\\s+that\\b|\\s*:)"
            + "|(?:don't|dont|do\\s+not)\\s+forget(?:\\s+that\\b|\\s*:)"
            + "|(?:note|write\\s+down)\\s+(?:this|that)\\s*:"
            + "|make\\s+a\\s+note(?:\\s+that\\b|\\s*:)"
            + "|write\\s+(?:this|that)\\s+down\\b)");

    private RememberIntent() {
    }

    public static boolean matches(String text) {
        if (text == null || text.isBlank()) {
            return false;
        }
        if (ForgetIntent.matches(text) || ForgetIntent.classify(text) != ForgetIntent.Verdict.NONE) {
            return false; // „ezt ne jegyezd meg”, "don't remember that": the opposite request
        }
        String own = ForgetIntent.ownWords(statements(text));
        return !own.isEmpty() && (HU.matcher(own).find() || EN.matcher(own).find());
    }

    /**
     * The text without its questions: "remember that I mentioned my knee?" and „jegyezd meg, hogy…?” only mention
     * remembering. A polite "can you remember that …?" stays — it is the request.
     */
    private static String statements(String text) {
        StringBuilder kept = new StringBuilder();
        Matcher m = SENTENCE.matcher(text);
        while (m.find()) {
            String sentence = m.group();
            if (!sentence.strip().endsWith("?") || POLITE.matcher(TextFold.fold(sentence)).find()) {
                kept.append(sentence).append(' ');
            }
        }
        return kept.toString().strip();
    }
}
