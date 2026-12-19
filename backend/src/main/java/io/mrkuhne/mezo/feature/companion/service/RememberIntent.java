package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.techcore.text.TextFold;
import java.util.ArrayList;
import java.util.List;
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

    /** What a bare request leaves once its own phrase and the polite filler are gone: nothing to remember in it. */
    private static final Pattern FILLER = Pattern.compile(
            "\\b(?:ok|okay|oke|please|kerlek|hogy|ezt|azt|ezt is|that|this|can|could|would|will|you|just|also|then|so|"
            + "oh|well|na|jo)\\b");

    /**
     * Atlas 2.3 / B1 (mezo-r36n9.485.23): what the request points at, in the user's own text. The sentence that holds
     * the remember phrase; when that sentence is only the phrase („Ezt jegyezd meg.”, "Remember that."), the sentence
     * right before it. A one-sentence message: the whole message. Empty when the message is no request. With several
     * requests the scopes are joined. Facts are kept as REMEMBER only when their verified quote lies inside it.
     */
    public static String scope(String text) {
        if (!matches(text)) {
            return "";
        }
        List<String> sentences = sentencesOf(text);
        if (sentences.size() <= 1) {
            return text.strip();
        }
        StringBuilder scope = new StringBuilder();
        for (int i = 0; i < sentences.size(); i++) {
            String sentence = sentences.get(i);
            if (sentence.endsWith("?") && !POLITE.matcher(TextFold.fold(sentence)).find()) {
                continue; // a question only mentions remembering
            }
            String own = ForgetIntent.ownWords(sentence);
            Matcher phrase = requestIn(own);
            if (phrase == null) {
                continue;
            }
            String rest = FILLER.matcher((own.substring(0, phrase.start()) + " " + own.substring(phrase.end()))
                    .replaceAll("[^\\p{L}\\p{N}]+", " ")).replaceAll(" ").replaceAll("[^\\p{L}\\p{N}]+", "").strip();
            // a bare request points at the sentence before it („Kedden edzek. Ezt jegyezd meg.”), or, when it opens
            // the message, at the one after it („Jegyezd meg! Vegán vagyok.”)
            String pointed = !rest.isEmpty() ? sentence
                    : i > 0 ? sentences.get(i - 1)
                    : i + 1 < sentences.size() ? sentences.get(i + 1) : sentence;
            scope.append(pointed).append(' ');
        }
        return scope.length() == 0 ? text.strip() : scope.toString().strip();
    }

    private static final Pattern STOPS = Pattern.compile("[.!?]+");
    /** A dot after one of these is an abbreviation, not a sentence end („kb. 80 perc”, „pl. kedden”). */
    private static final Pattern ABBREVIATION = Pattern.compile(
            "(?i)(?:^|[^\\p{L}])(?:kb|pl|stb|ill|max|min|dr|cca|ca|approx|e\\.g|i\\.e)$");

    /**
     * The message's sentences for {@link #scope}. A dot does not end one inside a number („2.5 liter”), after a
     * number when the sentence goes on („2027. március 3-án”), or after an abbreviation („kb. 80 perc”) — otherwise
     * the scope would stop at „Jegyezd meg, hogy 2027.” and the fact's quote would never lie inside it.
     */
    static List<String> sentencesOf(String text) {
        List<String> out = new ArrayList<>();
        int start = 0;
        Matcher m = STOPS.matcher(text);
        while (m.find()) {
            int end = m.end();
            if (end < text.length() && !Character.isWhitespace(text.charAt(end))) {
                continue;
            }
            if (m.group().equals(".")) {
                String before = text.substring(start, m.start());
                int next = end;
                while (next < text.length() && Character.isWhitespace(text.charAt(next))) {
                    next++;
                }
                boolean goesOn = next < text.length()
                        && (Character.isLowerCase(text.charAt(next)) || Character.isDigit(text.charAt(next)));
                boolean afterDigit = !before.isEmpty() && Character.isDigit(before.charAt(before.length() - 1));
                if ((afterDigit && goesOn) || ABBREVIATION.matcher(before).find()) {
                    continue;
                }
            }
            if (!text.substring(start, end).isBlank()) {
                out.add(text.substring(start, end).strip());
            }
            start = end;
        }
        if (!text.substring(start).isBlank()) {
            out.add(text.substring(start).strip());
        }
        return out;
    }

    private static Matcher requestIn(String own) {
        Matcher hu = HU.matcher(own);
        if (hu.find()) {
            return hu;
        }
        Matcher en = EN.matcher(own);
        return en.find() ? en : null;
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
