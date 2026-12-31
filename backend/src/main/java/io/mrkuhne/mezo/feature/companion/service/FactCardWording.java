package io.mrkuhne.mezo.feature.companion.service;

import java.text.Normalizer;
import java.util.Locale;
import java.util.regex.Pattern;

/**
 * mezo-r36n9.606: what may stand on a „Jól tudom?” card of A heted. He answers it with Igen / Nem /
 * Pontosítom and a yes stores the text as a fact, so it has to be one statement about him in his own
 * voice (every stored fact is first person), and the line under it has to be something he can recall.
 * The prompts carry {@link #STATEMENT_RULES}; {@link #answerable} is the cheap check behind them. Pure.
 */
public final class FactCardWording {

    /** One short sentence on a card; longer text is prose. */
    public static final int MAX_CHARS = 140;
    private static final int BASIS_MAX_CHARS = 300;
    private static final int FLAGS =
            Pattern.CASE_INSENSITIVE | Pattern.UNICODE_CASE | Pattern.UNICODE_CHARACTER_CLASS;

    public static final String STATEMENT_RULES =
            "EGYETLEN rövid, teljes magyar mondat, ponttal a végén, egyes szám első személyben, mintha ő mondaná "
            + "magáról (például: „Hosszú munkanap után később fekszem le.”), hétköznapi szavakkal, amire igennel vagy "
            + "nemmel felelhet. Az életéről, szokásairól vagy közérzetéről szóljon, ne arról, hogyan mér, számol vagy "
            + "rögzít a rendszer. Nem témacímke, nem kérdés és nem „ha …, akkor …” tétel; szakszó, rövidítés, jel és "
            + "idegen szó nélkül. A saját neve és a rendszer belső nevei ne szerepeljenek benne, más emberek neve "
            + "maradhat.";

    /** Signs, identifiers and the words of the system about itself; plus an English or „a felhasználó” answer.
     *  „Product owner vagyok.” and „Naplózom a napomat.” are his own sentences, so only „az owner” and the system's
     *  way of speaking about records count. */
    private static final Pattern MACHINE = Pattern.compile(
            "[↔→←⇒±=]|\\p{L}+_\\p{L}+|\\{\\{"
            + "|^owner\\b|\\baz owner\\b|\\b(user|the|and|with|are|better)\\b"
            + "|felhasználó|rögzített(?!em)|rögzítés|naplózott|naplóztál|naplózol|naplózási|adatpont|adathiány|adatminőség|minta-?esemény|korrel|szignifik",
            FLAGS);

    /** „Ha keveset alszik az ember, akkor fáradtabb.” is a theorem, not something about him (#346). */
    private static final Pattern THEOREM = Pattern.compile("^ha\\b.*\\bakkor\\b", FLAGS);

    /** The second person the card's lower line speaks in: „kelsz”, „alszol”, „feküdtél”, „neked”. A cheap ending
     *  check for the common forms; the prompt is what asks for the first person. */
    private static final Pattern SECOND_PERSON = Pattern.compile(
            "\\b(te|téged|neked|veled|nálad|tőled|rólad|hozzád|benned|edzel)\\b"
            + "|\\p{L}[bdfgjklmprtv]sz\\b|(?<![sá])sz[eoö]l\\b(?<!\\bválaszol)(?<!\\bpanaszol)|\\p{L}[bdfgjklmnprstvz]t[áé]l\\b", FLAGS);

    /** A second sentence starts inside the text. */
    private static final Pattern SECOND_SENTENCE = Pattern.compile("[.!?…]\\s+\\p{Lu}");

    private FactCardWording() {
    }

    public static boolean answerable(String text) {
        if (text == null || text.isBlank()) {
            return false;
        }
        String t = text.strip();
        return t.length() <= MAX_CHARS && (t.endsWith(".") || t.endsWith("!"))
                && !MACHINE.matcher(t).find() && !THEOREM.matcher(t).find()
                && !SECOND_PERSON.matcher(t).find() && !SECOND_SENTENCE.matcher(t).find();
    }

    /**
     * The line under a chat fact: his words, but only when they really are his. The stored quote is the model's copy,
     * and the extraction gate keeps a paraphrase too, so it is shown only when it stands in the message literally
     * (case, accents and punctuation aside).
     */
    public static String hisWordsOrNull(String quote, String message) {
        if (quote == null || message == null || quote.strip().length() > BASIS_MAX_CHARS) {
            return null;
        }
        String q = folded(quote);
        return q.isBlank() || !folded(message).contains(q) ? null : "Ezt írtad: „" + quote.strip() + "”";
    }

    /** Lower case, no accents, every run of anything else one space; a space at both ends so words match whole. */
    private static String folded(String text) {
        String bare = Normalizer.normalize(text.toLowerCase(Locale.ROOT), Normalizer.Form.NFD)
                .replaceAll("\\p{M}+", "").replaceAll("[^\\p{L}\\p{N}]+", " ").strip();
        return bare.isEmpty() ? "" : " " + bare + " ";
    }

    /** The line under the statement, or null when it is empty, an essay or names the system's own parts. */
    public static String basisOrNull(String text) {
        if (text == null || text.isBlank()) {
            return null;
        }
        String t = text.strip();
        return t.length() > BASIS_MAX_CHARS || MACHINE.matcher(t).find() ? null : t;
    }
}
