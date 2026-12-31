package io.mrkuhne.mezo.feature.companion.service;

import java.util.regex.Pattern;

/**
 * mezo-r36n9.606: what may stand on a „Jól tudom?” card of A heted. He answers it with Igen / Nem /
 * Pontosítom and a yes stores the text as a fact, so it has to be one statement about him in his own
 * voice (every stored fact is first person), and the line under it has to be something he can recall.
 * The prompts carry {@link #STATEMENT_RULES}; {@link #answerable} is the cheap check behind them. Pure.
 */
public final class FactCardWording {

    /** One sentence on a card; longer text is prose. */
    public static final int MAX_CHARS = 200;
    private static final int BASIS_MAX_CHARS = 300;

    public static final String STATEMENT_RULES =
            "EGYETLEN rövid, teljes magyar mondat, ponttal a végén, egyes szám első személyben, mintha ő mondaná "
            + "magáról (például: „Hosszú munkanap után később fekszem le.”), hétköznapi szavakkal, amire igennel vagy "
            + "nemmel felelhet. Az életéről, szokásairól vagy közérzetéről szóljon, ne arról, hogyan mér, számol vagy "
            + "rögzít a rendszer. Nem témacímke és nem kérdés; név, szakszó, rövidítés, jel és idegen szó nélkül.";

    /** Signs, identifiers and the words of the system about itself; plus an English or „a felhasználó” answer. */
    private static final Pattern MACHINE = Pattern.compile(
            "[↔→←⇒±=]|\\p{L}+_\\p{L}+|\\{\\{"
            + "|\\b(owner|user|the|and|with)\\b"
            + "|felhasználó|rögzít|naplóz|adatpont|adathiány|adatminőség|minta-?esemény|korrel|szignifik",
            Pattern.CASE_INSENSITIVE | Pattern.UNICODE_CASE | Pattern.UNICODE_CHARACTER_CLASS);

    private FactCardWording() {
    }

    public static boolean answerable(String text) {
        if (text == null || text.isBlank()) {
            return false;
        }
        String t = text.strip();
        return t.length() <= MAX_CHARS && !t.endsWith("?") && !MACHINE.matcher(t).find();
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
