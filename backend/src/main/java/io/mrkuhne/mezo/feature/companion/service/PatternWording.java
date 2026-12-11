package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;

/**
 * mezo-r36n9.403: what a statistical (catalog-pair) pattern SAYS to the owner — a plain Hungarian
 * sentence, never the old "Alvásminőség ↔ másnapi edzés-RPE" pair label nor the
 * "Közepes erősségű negatív együttjárás a(z) …" statistics prose. The title is the pair's own
 * direction sentence ({@code when-positive-hu} / {@code when-negative-hu}) with the strength slot
 * filled; the mechanism is the catalog's "why we look" line (or an honest "it runs the other way")
 * plus how much data the reading rests on. Pure — the detection job and the one-shot rewording
 * backfill share it, so a stored row and a fresh one always read the same.
 */
public final class PatternWording {

    /** The {@code {erősség}} slot of the catalog sentences. */
    static final String STRENGTH_SLOT = "{erősség}";

    private PatternWording() {
    }

    /** |r| → the strength word — the same 0.3 / 0.6 bands the rest of the pattern UI uses. */
    static String strengthWord(double r) {
        double abs = Math.abs(r);
        if (abs >= 0.6) {
            return "jóval";
        }
        return abs >= 0.3 ? "érezhetően" : "kicsit";
    }

    /** "A jobb alvás után érezhetően könnyebbnek érződött az edzés." */
    public static String title(CompanionProperties.PatternPair pair, double r) {
        String template = r >= 0 ? pair.whenPositiveHu() : pair.whenNegativeHu();
        return sentence(template.replace(STRENGTH_SLOT, strengthWord(r)));
    }

    /** The why-line (or "the other way round") + "12 nap adatából, az elmúlt 60 napból." */
    public static String mechanism(CompanionProperties.PatternPair pair, double r, int n, int lookbackDays) {
        boolean expected = "positive".equals(pair.expectedDirection()) ? r > 0 : r < 0;
        String why = expected
                ? sentence(pair.mechanism())
                : "Ez fordítva jött ki, mint ahogy általában lenni szokott.";
        return why + " " + n + " nap adatából, az elmúlt " + lookbackDays + " napból.";
    }

    /** Collapsed spaces, capital first letter, closing full stop. */
    static String sentence(String text) {
        String s = text.strip().replaceAll("\\s+", " ");
        if (s.isEmpty()) {
            return s;
        }
        s = Character.toUpperCase(s.charAt(0)) + s.substring(1);
        char last = s.charAt(s.length() - 1);
        return last == '.' || last == '!' || last == '?' ? s : s + ".";
    }
}
