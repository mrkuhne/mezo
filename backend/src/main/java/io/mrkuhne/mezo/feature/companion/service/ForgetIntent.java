package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.techcore.text.TextFold;
import java.util.regex.Pattern;

/**
 * S8 (mezo-d6ivw.12): "ezt ne jegyezd meg" — a deterministic, deliberately NARROW pre-screen (code
 * decides, the LLM never does). Matched on the {@link TextFold} form (lowercase, accents stripped),
 * so "Ne jegyezd meg" and "ne jegyezd meg" are one phrase. Precision over recall: a missed forget
 * request costs one more sentence from the user; a false positive silently deletes memory.
 *
 * <p>The traps pinned in {@code ForgetIntentTest}: "felejtsd el a tervet" (a plan, not memory),
 * "ne felejtsd el…" (the opposite request), "elfelejtettem" (the user forgot), "jegyezd meg"
 * without the negation.
 */
public final class ForgetIntent {

    /** (1) "ne jegyezd meg" anywhere. */
    private static final Pattern DONT_REMEMBER = Pattern.compile("\\bne\\s+jegyezd\\s+meg\\b");

    /** (2) "felejtsd el" + an explicit memory object — never after "ne". The short pronouns only
     *  count at a clause end ("felejtsd el ezt." yes, "felejtsd el ezt a tervet" no). */
    private static final Pattern FORGET_THAT = Pattern.compile(
            "(?<!\\bne\\s)\\bfelejtsd\\s+el\\s*,?\\s*(?:"
                    + "(?:ezt|azt|ezeket)(?=\\s*(?:[.!?,;]|$))"
                    + "|amit\\s+(?:mondtam|irtam)"
                    + "|az\\s+(?:elozot|elobbit|elobbieket)"
                    + "|mindent)");

    /** (3) the whole message is just the request. */
    private static final Pattern FORGET_ALONE = Pattern.compile(
            "^(?:kerlek\\s*,?\\s*)?felejtsd\\s+el(?:\\s*,?\\s*kerlek)?\\s*[.!]*$");

    /** (4) "ezt ne mentsd / ne tárold", or "ne tárold" anywhere. */
    private static final Pattern DONT_STORE = Pattern.compile(
            "\\b(?:ezt|azt|ezeket)\\s+(?:inkabb\\s+)?ne\\s+(?:mentsd|tarold)\\b|\\bne\\s+tarold\\b");

    // --- Atlas 1.3 (mezo-r36n9.485.3, switch forget-v2): EN phrases, quote/report guard, scope question ---

    /** What a message asks of memory (v2). */
    public enum Verdict { NONE, FORGET_LATEST, ASK_SCOPE }

    /** Quoted spans are someone else's words: „…” “…” "…" «…» ‘…’ and a straight '…' opening at a word start. */
    private static final Pattern QUOTED = Pattern.compile(
            "„[^”“\"]*[”“\"]|“[^”]*”|\"[^\"]*\"|«[^»]*»|‘[^’]*’|(?<=^|[\\s:(])'[^']*'");

    /** From a reported-speech, translation or hypothetical marker on, the words are not a request to Boop. */
    private static final Pattern REPORTED = Pattern.compile(
            "\\b(?:azt\\s+)?(?:mondta|irta|uzente|kerte|mondtak|irtak)\\b|\\b(?:mondtam|irtam|szoltam)\\s+neki\\b"
                    + "|\\bidezet|\\bidezem\\b|\\bforditsd\\s+le\\b|\\bha\\b"
                    + "|\\b(?!(?:i|just|you|we)\\b)[a-z]+\\s+(?:said|says|wrote|writes|told\\s+(?:me|him|her|us|them))\\b"
                    + "|\\bquote\\b|\\btranslate\\b|\\bif\\b");

    /** "felejtsd el mindent" / "forget everything" without a "this/that" object — which scope is meant is unclear. */
    private static final Pattern EVERYTHING = Pattern.compile(
            "\\b(?:felejtsd\\s+el|forget)\\s*,?\\s+(?:mindent|everything|all)\\b"
                    + "(?!\\s+(?:errol|arrol|ezt|azt|about\\s+(?:this|that|it)|of\\s+(?:this|that)))");

    private static final String NOT_BEFORE = "(?<!\\b(?:don't|dont|do not|never|not|won't|wont|can't|cant|cannot|i|i'll|"
            + "you'll|we|to)\\s)";

    private static final Pattern EN_FORGET = Pattern.compile(
            "^(?:please\\s*,?\\s*)?forget\\s+it(?:\\s*,?\\s*please)?\\s*[.!]*$"
                    + "|" + NOT_BEFORE + "\\bforget\\s+(?:about\\s+)?(?:that|this)(?=\\s*(?:[.!?,;]|$))"
                    + "|" + NOT_BEFORE + "\\bforget\\s+about\\s+it(?=\\s*(?:[.!?,;]|$))"
                    + "|" + NOT_BEFORE + "\\bforget\\s+(?:everything\\s+about\\s+(?:this|that)|what\\s+i\\s+(?:just\\s+)?"
                    + "(?:said|wrote|told\\s+you))\\b"
                    + "|\\b(?:don't|dont|do\\s+not)\\s+(?:remember|save|store|keep)\\s+(?:that|this|it|what\\s+i\\s+(?:just\\s+)?"
                    + "(?:said|wrote|told\\s+you))\\b"
                    + "|\\bdelete\\s+what\\s+i\\s+(?:just\\s+)?(?:said|wrote|told\\s+you)\\b");

    private ForgetIntent() {
    }

    /**
     * Atlas 1.3 (switch {@code forget-v2}): the v1 Hungarian phrases plus English ones, judged only on the words that
     * are the user's own request — quoted spans and everything after a reported-speech, translation or hypothetical
     * marker are removed first (Review Focus 2: „azt mondta: felejtsd el” never forgets). A bare "felejtsd el mindent" /
     * "forget everything" asks which scope is meant instead of acting.
     */
    public static Verdict classify(String text) {
        if (text == null || text.isBlank()) {
            return Verdict.NONE;
        }
        String folded = TextFold.fold(text).replace('’', '\'').strip().replaceAll("\\s+", " ");
        String own = QUOTED.matcher(folded).replaceAll(" ");
        java.util.regex.Matcher reported = REPORTED.matcher(own);
        if (reported.find()) {
            own = own.substring(0, reported.start());
        }
        own = own.replaceAll("\\s+", " ").replaceAll("[\\s,;:–-]+$", "").strip();
        if (own.isEmpty()) {
            return Verdict.NONE;
        }
        if (EVERYTHING.matcher(own).find()) {
            return Verdict.ASK_SCOPE;
        }
        boolean forget = DONT_REMEMBER.matcher(own).find()
                || FORGET_THAT.matcher(own).find()
                || FORGET_ALONE.matcher(own).matches()
                || DONT_STORE.matcher(own).find()
                || EN_FORGET.matcher(own).find();
        return forget ? Verdict.FORGET_LATEST : Verdict.NONE;
    }

    public static boolean matches(String text) {
        if (text == null || text.isBlank()) {
            return false;
        }
        String folded = TextFold.fold(text).strip().replaceAll("\\s+", " ");
        return DONT_REMEMBER.matcher(folded).find()
                || FORGET_THAT.matcher(folded).find()
                || FORGET_ALONE.matcher(folded).matches()
                || DONT_STORE.matcher(folded).find();
    }
}
