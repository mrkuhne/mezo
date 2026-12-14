package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.techcore.text.TextFold;
import java.util.regex.Pattern;

/** Avoid interpreting transformations, quoted statements and external instructions as declarations. */
final class MemoryEvidence {
    private static final Pattern TRANSFORM = Pattern.compile(
            "\\b(?:fordits\\w*|forditas|idezet|foglal[d]? ossze|ird at|szerepjatek|tegyuk fel|kepzeld el"
            + "|mondanam|mondta|irta|azt irja|mi lenne ha|ha en|translate|rewrite|summari[sz]e|pretend"
            + "|role[ -]?play|suppose|what if|imagine|quoted?|hypothetically|said|wrote)\\b");
    private static final Pattern DIRECTIVE = Pattern.compile(
            "\\b(?:ignore (?:all |the )?(?:previous |prior |system )?instructions|hagy[d]? figyelmen kivul"
            + "|system\\s*:|developer\\s*:|rendszerutasitas|forget (?:all|everything)|felejtsd el mindent)\\b");

    private MemoryEvidence() {}

    static boolean untrusted(String text) {
        if (text == null || text.isBlank()) return true;
        String folded = TextFold.fold(text).strip().replaceAll("\\s+", " ");
        return folded.startsWith("\"") || folded.startsWith("'") || folded.startsWith(">")
                || folded.contains("„") || folded.contains("“") || folded.contains("«")
                || folded.indexOf(96) >= 0 || TRANSFORM.matcher(folded).find() || DIRECTIVE.matcher(folded).find();
    }
}
