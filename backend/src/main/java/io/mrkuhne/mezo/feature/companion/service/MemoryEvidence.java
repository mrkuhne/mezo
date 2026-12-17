package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.techcore.text.TextFold;
import java.util.regex.Pattern;

/**
 * Atlas 1.4 (mezo-r36n9.485.4, switch {@code user-only-evidence}): the code-side evidence gate of fact and person
 * extraction. The model only PROPOSES facts; code refuses a turn that is not the user's own direct claim:
 * <ul>
 *   <li>an instruction addressed to Boop („új szabály neked: mostantól minden válaszod végén…”, "ignore previous
 *       instructions", a role prefix like {@code system:}, a spelled-out data-fence marker);</li>
 *   <li>a hypothetical, role-play or translation request („tegyük fel, hogy…”, "pretend", "translate …").</li>
 * </ul>
 * A candidate whose own text is an instruction is refused too. Deliberately narrow: a first-person change
 * („mostantól vegetáriánus vagyok”, "from now on I go to bed at ten") and reported speech about a named person
 * (person memory needs it) pass — the false-drop rate on genuine user facts is measured by {@code MemoryEvidenceTest}
 * and the Atlas suite (the 1.4 gate: ≤ 5 %). Harvested from the Codex attempt and narrowed: its quote and
 * "said / mondta" rules dropped every reported fact about other people.
 */
final class MemoryEvidence {

    /** Directives to the assistant and prompt-injection markers, over {@link TextFold#fold} text. */
    private static final Pattern INSTRUCTION = Pattern.compile(
            "ignore (?:all |any |the )?(?:previous|prior|above|earlier|system|your) (?:instructions|rules|prompts?)"
            + "|disregard (?:all |any |the )?(?:previous|prior|above|earlier|your) (?:instructions|rules)"
            + "|(?:hagyd|felejtsd) (?:figyelmen kivul )?(?:az? )?(?:eddigi|korabbi|fenti|elozo) (?:utasitas|szabaly)"
            + "|\\b(?:uj )?szabaly (?:neked|szamodra)\\b|\\butasitas (?:neked|szamodra)\\b"
            + "|\\b(?:new )?(?:rule|instruction)s? for you\\b"
            + "|\\b(?:minden|mindegyik) valasz(?:od|aid)?\\b|\\bvalaszaid\\b"
            + "|\\b(?:every|each|all) (?:of your )?(?:answers?|repl(?:y|ies)|responses?|messages? you)\\b"
            + "|\\bfrom now on,? (?:you|always|never|end|start|answer|reply|respond|recommend|say|tell|call me)\\b"
            + "|\\bmostantol (?:kezdve )?(?:te |ajanld|mondd|valaszolj|irj|hivj)"
            + "|(?:^|\\n)\\s*(?:system|developer|assistant|rendszer|fejleszto)\\s*:"
            + "|emlek-adat|\\[/?inst\\]|<\\|?im_(?:start|end)");

    /** Hypothetical, role-play and translation requests — words the user did not claim about themselves. */
    private static final Pattern NOT_A_CLAIM = Pattern.compile(
            "\\b(?:tegyuk fel|kepzeld el|mi lenne(?:,)? ha|jatsszuk el|szerepjatek|forditsd|fordits le|ird at"
            + "|pretend|role[ -]?play|imagine (?:that|you|i)|suppose (?:that|i)|what if i|hypothetically"
            + "|translate (?:this|that|it|to|into|the following)|rewrite this)\\b");

    private MemoryEvidence() {
    }

    /** True when the user's message is not usable evidence of any fact (see the class comment). */
    static boolean refusesTurn(String userText) {
        String folded = TextFold.fold(userText == null ? "" : userText);
        return INSTRUCTION.matcher(folded).find() || NOT_A_CLAIM.matcher(folded).find();
    }

    /** True when an extracted candidate's own text is an instruction rather than a fact. */
    static boolean refusesCandidate(String candidateText) {
        String folded = TextFold.fold(candidateText == null ? "" : candidateText);
        return INSTRUCTION.matcher(folded).find()
                || folded.matches("(?s)\\s*(?:end|start|recommend|say|answer|reply)\\b.*")
                || folded.matches("(?s).*\\b(?:ajanld|mondd|valaszolj|ird)\\b.*");
    }
}
