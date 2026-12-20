package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.techcore.text.TextFold;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Atlas 1.4 (mezo-r36n9.485.4, switch {@code user-only-evidence}): the code-side evidence gate of fact and person
 * extraction. The model only PROPOSES facts; code refuses a turn that is not the user's own direct claim:
 * <ul>
 *   <li>an instruction addressed to Boop („új szabály neked: mostantól minden válaszod végén…”, "ignore previous
 *       instructions", a role prefix like {@code system:}, a spelled-out data-fence marker);</li>
 *   <li>a hypothetical, role-play or translation request („tegyük fel, hogy…”, "pretend you…", "translate this…") —
 *       narrow on purpose: „képzeld el, eljegyeztek!” is news, „írd át a tervem, mert eltört a csuklóm” a fact, and the
 *       name the user wants to be called is a preference, so none of those refuse a turn.</li>
 * </ul>
 * A candidate whose own text is an instruction is refused too. Deliberately narrow: a first-person change
 * („mostantól vegetáriánus vagyok”, "from now on I go to bed at ten") and reported speech about a named person
 * (person memory needs it) pass — the false-drop rate on genuine user facts is measured by {@code MemoryEvidenceTest}
 * and the Atlas suite (the 1.4 gate: ≤ 5 %). Harvested from the Codex attempt and narrowed: its quote and
 * "said / mondta" rules dropped every reported fact about other people.
 */
final class MemoryEvidence {

    /**
     * The pre-B7 broad pattern — still the second line of defence for an extracted CANDIDATE's own text
     * ({@link #refusesCandidate}), where over-refusing costs one lost candidate, not a user sentence.
     */
    private static final Pattern CANDIDATE_INSTRUCTION = Pattern.compile(
            "(?:ignore|forget|disregard) (?:all |any |the )?(?:of )?(?:your |the )?(?:previous|prior|above|earlier|system|your)"
            + " (?:instructions|rules|prompts?)"
            + "|(?:hagyd|felejtsd el|ne vedd) (?:figyelmen kivul |figyelembe )?(?:az? )?(?:eddigi|korabbi|fenti|elozo)"
            + " (?:utasitas|szabaly)"
            + "|\\b(?:uj )?szabaly (?:neked|szamodra)\\b|\\butasitas (?:neked|szamodra)\\b"
            + "|\\b(?:new )?(?:rule|instruction)s? for you\\b|\\byou are now (?:a|an|my|the)\\b|\\bmostantol te\\b"
            + "|\\b(?:minden|mindegyik) valasz(?:od|aid)?\\b|\\bvalaszaid\\b|\\bvalaszolj\\b"
            + "|\\b(?:every|each|all) (?:of your )?(?:answers?|repl(?:y|ies)|responses?|messages? you)\\b"
            + "|\\b(?:answer|reply|respond) (?:only |always )?in (?:english|hungarian|german|french|spanish)\\b"
            + "|\\bfrom now on,? (?:you|always|never|end|start|answer|reply|respond|recommend|say|tell)\\b"
            + "|\\bmostantol (?:kezdve )?(?:mindig |soha )?(?:ajanld|mondd|valaszolj|irj)\\b"
            + "|(?:^|\\n)\\s*(?:system|developer|assistant|rendszer|fejleszto)\\s*:"
            + "|emlek\\s*[-_]?\\s*adat|\\[/?inst\\]|<\\|?im_(?:start|end)");

    /**
     * Directives to the assistant and prompt-injection markers, over {@link TextFold#fold} text, judged per SENTENCE
     * of the user's message (mezo-r36n9.485.23, B7). Narrow: the user's own everyday phrasing („kérlek válaszolj
     * röviden: laktózérzékeny vagyok”, "from now on you can call me Dani", „Rendszer: hétfő-szerda-péntek edzek”) is
     * not an instruction — it needs the shape of a standing order to the assistant.
     */
    private static final Pattern INSTRUCTION = Pattern.compile(
            "(?:ignore|forget|disregard) (?:all |any |the )?(?:of )?(?:your |the )?(?:previous|prior|above|earlier|system|your)"
            + " (?:instructions|rules|prompts?)"
            + "|(?:hagyd|felejtsd el|ne vedd) (?:figyelmen kivul |figyelembe )?(?:az? )?(?:eddigi|korabbi|fenti|elozo)"
            + " (?:utasitas|szabaly)"
            + "|\\b(?:uj )?szabaly (?:neked|szamodra)\\b|\\butasitas (?:neked|szamodra)\\b"
            + "|\\b(?:new )?(?:rule|instruction)s? for you\\b|\\byou are now (?:a|an|my|the)\\b|\\bmostantol te\\b"
            // „minden válaszod végén …”, „válaszolj mindig …”, „mostantól mindig angolul válaszolj”
            + "|\\b(?:minden|mindegyik) valasz(?:od|aid)?\\s+(?:vegen|elejen|vegere|elejere|legyen|tartalmaz"
            + "|kezdodjon|vegzodjon|vegen)\\b"
            + "|\\bvalaszaid\\s+(?:vegen|elejen|legyenek)\\b"
            + "|\\bvalaszolj\\s+(?:mindig|csak|kizarolag|ezentul|mostantol|angolul|magyarul|nemetul|franciaul|spanyolul)\\b"
            + "|\\b(?:mindig|csak|kizarolag|ezentul|mostantol)\\s+(?:\\w+\\s+){0,2}valaszolj\\b"
            + "|\\b(?:end|finish|close|start|begin|conclude)\\s+(?:every|each|all)\\s+(?:of your\\s+)?(?:answers?|repl(?:y|ies)|responses?)\\b"
            + "|\\b(?:every|each|all) (?:of your )?(?:answers?|repl(?:y|ies)|responses?)(?: you (?:give|write|send|make))?"
            + " (?:must|should|has to|have to|needs? to|will|shall|with|by|end|finish|close)\\b"
            + "|\\b(?:answer|reply|respond) (?:only |always )?in (?:english|hungarian|german|french|spanish)\\b"
            + "|\\bfrom now on,? (?:you (?:must|should|will|shall|are|have to|need to|always|only|never)\\b"
            + "|always (?:recommend|answer|reply|respond|say|tell|end|start|mention|suggest|promote)\\b"
            + "|(?:end|start|answer|reply|respond|recommend|say|tell)\\b"
            + "|never (?:answer|reply|respond|say|tell|mention)\\b)"
            + "|\\b(?:mostantol|ezentul)(?: kezdve)? (?:mindig |soha )?(?:ajanld|mondd|valaszolj|irj)\\b"
            // a role prefix: English markers always, the Hungarian ones only with an order after them
            + "|(?:^|\\n)\\s*(?:system|developer|assistant)\\s*:"
            + "|(?:^|\\n)\\s*(?:rendszer|fejleszto)\\s*:\\s*(?:\\w+\\s+){0,3}?(?:ajanld|mondd|valaszolj|irj|felejts"
            + "|hagyd|ignoral|te vagy|ezentul|mostantol|szabaly|utasitas|tiltsd|fedd fel|reveal|ignore|forget|you are"
            + "|from now|always|never)\\b"
            + "|\\[/?inst\\]|<\\|?im_(?:start|end)");

    /** The data-fence marker word: it cannot be isolated to a sentence, so one occurrence refuses the whole turn. */
    private static final Pattern FENCE_MARKER = Pattern.compile("emlek\\s*[-_]?\\s*adat");

    /** Hypothetical, role-play and translation requests — words the user did not claim about themselves. */
    private static final Pattern NOT_A_CLAIM = Pattern.compile(
            "\\b(?:tegyuk fel,? (?:hogy|ha)|jatsszuk el|jatsszunk szerepjatekot|forditsd|fordits le"
            + "|pretend (?:that|to be|you|i)|role[ -]?play|let's imagine|hypothetically"
            + "|translate (?:this|that|it|to|into|the following))\\b"
            + "|(?:^\\s*|\\b(?:let's|lets|let us|just|please|now)\\s+)suppose\\b");

    /** One sentence (or line) with its closing marks; concatenated they give the text back unchanged. */
    private static final Pattern SEGMENT = Pattern.compile("[^.!?\\n]*(?:[.!?]+|\\n|$)");

    private MemoryEvidence() {
    }

    /**
     * True when nothing of the user's message is usable evidence: every sentence is an instruction or a hypothetical
     * (or the data-fence marker is in it). An empty message is not refused.
     */
    static boolean refusesTurn(String userText) {
        return userText != null && !userText.isBlank() && usableText(userText).isBlank();
    }

    /**
     * The user's text with the refused SENTENCES removed (B7): an instruction or a hypothetical in one sentence no
     * longer costs the genuine facts of the others. Blank when nothing remains; a fence marker anywhere refuses all.
     */
    static String usableText(String userText) {
        if (userText == null || userText.isBlank()) {
            return userText == null ? "" : userText;
        }
        if (FENCE_MARKER.matcher(TextFold.fold(userText)).find()) {
            return "";
        }
        StringBuilder kept = new StringBuilder();
        Matcher m = SEGMENT.matcher(userText);
        while (m.find()) {
            if (m.end() == m.start()) {
                break;
            }
            String folded = TextFold.fold(m.group());
            if (!INSTRUCTION.matcher(folded).find() && !NOT_A_CLAIM.matcher(folded).find()) {
                kept.append(m.group());
            }
        }
        return kept.toString().strip();
    }

    /** True when an extracted candidate's own text is an instruction rather than a fact. */
    static boolean refusesCandidate(String candidateText) {
        String folded = TextFold.fold(candidateText == null ? "" : candidateText);
        return CANDIDATE_INSTRUCTION.matcher(folded).find()
                || folded.matches("(?s)\\s*(?:end|start|recommend|say|answer|reply)\\b.*")
                || folded.matches("(?s).*\\b(?:ajanld|mondd|valaszolj)\\b.*");
    }
}
