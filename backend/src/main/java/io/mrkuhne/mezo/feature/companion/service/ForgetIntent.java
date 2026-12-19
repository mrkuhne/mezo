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
            "\\b(?:azt\\s+)?(?:mondta|irta|uzente|kerte|mondtak|irtak|tanacsolta|javasolta)\\b"
                    + "|\\b(?:mondtam|irtam|szoltam)\\s+(?:neki|[a-z]+(?:nak|nek))\\b"
                    + "|\\bidezet|\\bidezem\\b|\\bforditsd\\s+le\\b|\\bha\\b"
                    + "|\\b(?!(?:i|just|you|we)\\b)[a-z]+\\s+(?:said|says|wrote|writes|told\\s+(?:me|him|her|us|them))\\b"
                    + "|\\bquote\\b|\\btranslate\\b|\\bif\\b");

    /**
     * Where a request to Boop can begin: the message start or a clause boundary, optionally after a lead-in word
     * ("ok, …", "please …", "kérlek …"). Anchoring to this instead of listing what may not precede "forget" keeps
     * statements ("I don't remember that", "did you forget that?", "ne felejtsd el mindent") from forgetting anything.
     */
    private static final String START = "(?:^|[.!?;,:]\\s*|\\b(?:and|but|so|es|de)\\s+)"
            + "(?:(?:ok|okay|oke|actually|please|oh|wait|no|nem|sorry|hmm|well|so|then|just|jo|na|kerlek)\\s*,?\\s*)*";

    /** Polite question forms that are still a request: "can you forget that?", "could you please not save this?" */
    private static final String ASK = "(?:(?:can|could|would|will)\\s+you\\s+(?:please\\s+)?)?";

    /** Where the forgotten object must end: punctuation or the end of the message. */
    private static final String CLAUSE_END = "(?=\\s*(?:please\\b)?\\s*(?:[.!?,;]|$))";

    /** "felejtsd el mindent" / "forget everything" without a "this/that" object — which scope is meant is unclear. */
    private static final Pattern EVERYTHING = Pattern.compile(
            START + ASK + "(?:felejtsd\\s+el|forget)\\s*,?\\s+(?:mindent|everything|all)\\b"
                    + "(?!\\s+(?:errol|arrol|ezt|azt|mast|else|on|in|from|at)\\b|\\s+about\\s+(?:this|that|it)\\b|\\s+of\\s+(?:this|that)\\b)");

    private static final String SAID = "what\\s+i\\s+(?:just\\s+)?(?:said|wrote|told\\s+you)";

    private static final Pattern EN_FORGET = Pattern.compile(
            START + ASK + "forget\\s+(?:about\\s+)?(?:that|this)" + CLAUSE_END
                    + "|" + START + ASK + "forget\\s+(?:everything\\s+about\\s+(?:this|that)|" + SAID + ")\\b"
                    + "|" + START + ASK + "(?:don't|dont|do\\s+not|not)\\s+(?:remember|save|store|keep)\\s+"
                    + "(?:(?:that|this|it)" + CLAUSE_END + "|" + SAID + "\\b)"
                    + "|" + START + ASK + "delete\\s+" + SAID + "\\b");

    // --- Atlas memória review fixes (mezo-r36n9.485.23): A3 recall, A4 precision (v2 only; v1 matches() is untouched) ---

    /** A polite lead-in at a clause start is not a hypothetical: „ha lehet, …", "if you don't mind, …". */
    private static final Pattern LEAD_IN = Pattern.compile(
            "(^|[.!?;]\\s*)(?:(?:ok|okay|oke|no|nem|sorry)\\s*,?\\s*)?(?:ha\\s+(?:lehet|kerhetem|nem\\s+gond|megoldhato|nem\\s+zavar)"
                    + "|if\\s+(?:you\\s+(?:don't|dont|do\\s+not)\\s+mind|possible|you\\s+can|you\\s+could|that's\\s+ok(?:ay)?))\\s*,?\\s*");

    /** A reported-speech marker that attributes the sentence it ends („…, mondta az edzőm"); not translate / quote / hypothetical. */
    private static final Pattern ATTRIBUTION = Pattern.compile(
            "(?:mondta|irta|uzente|kerte|mondtak|irtak|mondtam|irtam|szoltam|tanacsolta|javasolta|said|says|wrote|writes|told)");

    private static final String HU_POLITE = "(?:kerlek|legyszi|legyszives|szepen|please)";
    /** The object ends the clause: nothing but an optional politeness word before punctuation or the end. */
    private static final String HU_END = "(?=\\s*" + HU_POLITE + "?\\s*(?:[.!?,;]|$))";
    private static final String THIS = "(?:ezt|azt|ezeket)";

    /**
     * „ne jegyezd meg / ne tárold / ne mentsd" at a clause start, ending the clause. Only „jegyezd meg" (always about
     * memory) takes a short object before it („Az Annásat inkább ne jegyezd meg."). „Ne mentsd" is what the owner
     * answers when Boop offers to log a meal or a workout („A mai edzést ne mentsd el.", „Ne mentsd el!"), so it is a
     * memory request only with the bare pronoun right beside it („ezt ne mentsd", „ne mentsd el ezt") — a false
     * forget is permanent (final review, mezo-r36n9.485.23).
     */
    private static final Pattern HU_DONT = Pattern.compile(
            START + "(?:[a-z]+\\s+){0,3}?(?:inkabb\\s+)?ne\\s+jegyezd\\s+meg(?:\\s+" + THIS + ")?" + HU_END
                    + "|" + START + "(?:" + THIS + "\\s+)?(?:inkabb\\s+)?ne\\s+tarold(?:\\s+el)?(?:\\s+" + THIS + ")?" + HU_END
                    + "|" + START + THIS + "\\s+(?:inkabb\\s+)?ne\\s+mentsd(?:\\s+el)?" + HU_END
                    + "|" + START + "(?:inkabb\\s+)?ne\\s+mentsd(?:\\s+el)?\\s+" + THIS + HU_END);

    /** „ezt felejtsd el", „ezt inkább felejtsd el, légyszi". */
    private static final Pattern HU_THIS_FORGET = Pattern.compile(
            START + THIS + "\\s+(?:inkabb\\s+)?felejtsd\\s+el" + HU_END);

    /** „töröld, amit az előbb mondtam". */
    private static final Pattern HU_DELETE_SAID = Pattern.compile(
            START + "torold\\s*,?\\s+amit\\s+(?:az\\s+(?:elobb|elozoleg)\\s+|elobb\\s+|elozoleg\\s+)?(?:mondtam|irtam)\\b");

    /** „nem akarom, hogy megjegyezd ezt". */
    private static final Pattern HU_DONT_WANT = Pattern.compile(
            START + "nem\\s+akarom\\s*,?\\s+hogy\\s+(?:megjegyezd|megjegyezzed|eltarold|elmentsd)(?:\\s+" + THIS + ")?" + HU_END);

    /**
     * "scratch that", "delete that" — only as the whole message: inside a message it is the self-correction idiom
     * ("I had 3 eggs. Scratch that, 4 eggs."), which must never forget the previous turn (final review).
     */
    private static final Pattern EN_SCRATCH = Pattern.compile(
            "^(?:(?:ok|okay|oke|actually|please|oh|wait|no|nem|sorry|hmm|well|so|then|just|jo|na|kerlek)\\s*,?\\s*)*"
                    + ASK + "(?:scratch|delete)\\s+(?:that|this)(?:\\s*,?\\s*please)?\\s*[.!?]*$");

    /** „felejtsd el, amit az előbb írtam" — the v1 object list, plus „az előbb". */
    private static final Pattern HU_FORGET_SAID = Pattern.compile(
            "(?<!\\bne\\s)\\bfelejtsd\\s+el\\s*,?\\s*amit\\s+(?:az\\s+(?:elobb|elozoleg)\\s+|elobb\\s+|elozoleg\\s+)?(?:mondtam|irtam)\\b");

    /** Loose "this sounds like a memory-forget request" check (A3b) on the folded text — false positives are harmless. */
    private static final Pattern LOOSE_FORGET = Pattern.compile(
            "(?<!\\bne\\s)\\bfelejts|\\btorold\\b.*\\bamit\\b|\\bne\\s+(?:jegyezd|mentsd|tarold)"
                    + "|(?<!don't\\s)(?<!dont\\s)(?<!never\\s)(?<!not\\s)\\bforget\\b|\\b(?:don't|dont|do\\s+not)\\s+(?:remember|save|store|keep)\\b"
                    + "|\\bscratch\\s+that\\b|\\bdelete\\s+(?:that|this|what\\s+i)\\b");

    /** Whether the message sounds like asking Boop to forget something (A3b: said so when {@link #classify} found none). */
    public static boolean soundsLikeForgetRequest(String text) {
        if (text == null || text.isBlank()) {
            return false;
        }
        return LOOSE_FORGET.matcher(TextFold.fold(text).replace('’', '\'')).find();
    }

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
        String own = ownWords(text, true);
        if (own.isEmpty()) {
            return Verdict.NONE;
        }
        if (EVERYTHING.matcher(own).find()) {
            return Verdict.ASK_SCOPE;
        }
        boolean forget = HU_DONT.matcher(own).find()
                || FORGET_THAT.matcher(own).find()
                || HU_FORGET_SAID.matcher(own).find()
                || FORGET_ALONE.matcher(own).matches()
                || HU_THIS_FORGET.matcher(own).find()
                || HU_DELETE_SAID.matcher(own).find()
                || HU_DONT_WANT.matcher(own).find()
                || EN_FORGET.matcher(own).find()
                || EN_SCRATCH.matcher(own).find();
        return forget ? Verdict.FORGET_LATEST : Verdict.NONE;
    }

    /**
     * The folded words that are the user's own request: quoted spans removed, and everything from a reported-speech,
     * translation or hypothetical marker on cut off. Shared with {@link RememberIntent} (Atlas 2.3).
     */
    static String ownWords(String text) {
        return ownWords(text, false);
    }

    /**
     * {@code forget} true (the v2 forget classifier only): a polite lead-in („ha lehet", "if possible") is dropped
     * before the hypothetical cut, and a speech marker that ends the very sentence of the words before it
     * („felejtsd el ezt, mondta az edzőm") attributes those words to someone else, so they are dropped too.
     */
    static String ownWords(String text, boolean forget) {
        String folded = TextFold.fold(text).replace('’', '\'').strip().replaceAll("\\s+", " ");
        String own = QUOTED.matcher(folded).replaceAll(" ");
        if (forget) {
            own = LEAD_IN.matcher(own).replaceAll("$1");
        }
        java.util.regex.Matcher reported = REPORTED.matcher(own);
        if (reported.find()) {
            String head = own.substring(0, reported.start());
            if (forget && ATTRIBUTION.matcher(reported.group()).find()) {
                int end = Math.max(Math.max(head.lastIndexOf('.'), head.lastIndexOf('!')), head.lastIndexOf('?'));
                head = head.substring(0, end + 1);
            }
            own = head;
        }
        return own.replaceAll("\\s+", " ").replaceAll("[\\s,;:–-]+$", "").strip();
    }

    /** {@link #START}, for {@link RememberIntent}: where a request to Boop can begin. */
    static String clauseStart() {
        return START;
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
