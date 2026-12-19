package io.mrkuhne.mezo.feature.companion.service;

import java.util.Set;

/**
 * Atlas 2.3 (mezo-r36n9.485.7; owner decision d-2026-12-14-automatikus-tanulas): which new candidate the code may
 * persist without the owner's yes. Pure — the labels come from {@link StructuredFactGate} (which only ever raises a
 * sensitivity), the action from {@link MemoryDecisionEngine}; the model never decides.
 *
 * <ul>
 *   <li><b>AUTO</b> (switch {@code auto-learn}) only when every condition holds: a NEW fact (CREATE — a change to
 *   existing knowledge always waits for a yes), said explicitly with a quote found in the message, high confidence,
 *   sensitivity none after the gate, topic not relationships or health, category not health, lasting or temporary
 *   with an end, at most {@link #MAX_AUTO_PER_TURN} per turn, and from the turn's own run — never from a replayed job
 *   (Atlas 2.4: a late replay may decide against knowledge a newer turn already changed).</li>
 *   <li><b>REMEMBER</b> (switch {@code explicit-remember}): the owner said „jegyezd meg” — his request is the consent,
 *   so health, relationship, inferred and unsure facts are kept too, and a replay still honours it. Only new facts:
 *   undoing a remembered change could not bring the replaced fact back, so a change stays a proposal.</li>
 *   <li>Everything else is a <b>PROPOSE</b>: the pre-2.3 proposal waiting in the inbox.</li>
 * </ul>
 */
final class AutoLearnPolicy {

    /** The rest of a turn's safe facts become proposals — one sentence never floods the knowledge. */
    static final int MAX_AUTO_PER_TURN = 3;

    /**
     * Paid run 2 (text-embedding-3-small, 768 dims): real paraphrases sit at cosine 0.65–0.90, unrelated pairs at
     * 0.04–0.83 (p50 0.35). Below the 0.88 forget veto a restatement of a forgotten fact can look new, so anything at or
     * above this to a forgotten fact's vector waits for a yes instead of being learned by itself.
     */
    static final double VETO_NEAR_SIMILARITY = 0.65;

    /**
     * Paid run 2: the real relation judge picked the right action 6 times in 20, and a reworded repeat can score below
     * the 0.80 judge band — so only a fact with no neighbour at or above this (cosine or stem overlap) is new enough
     * to learn by itself; anything near known or pending knowledge waits for a yes.
     */
    static final double NOVELTY_CEILING = 0.55;

    private static final Set<String> CLOSED_TOPICS = Set.of("kapcsolatok", "egeszseg");

    enum Verdict { AUTO, REMEMBER, PROPOSE }

    /**
     * @param action    the decision engine's action (CREATE when the engine is off and the candidate replaces nothing)
     * @param category  the candidate's category (train | fuel | health | life)
     * @param label     the gate's normalised labels; null when structured extraction did not run
     * @param remember  the owner asked for exactly this fact („jegyezd meg”, switch on; {@link #inScope})
     * @param fresh     the turn's own run (the listener), not a replayed job
     */
    record Input(MemoryAction action, String category, StructuredFactGate.StructuredFact label, boolean remember,
                 boolean fresh) {
    }

    /**
     * B1 (mezo-r36n9.485.23): „jegyezd meg” covers only what it points at — a fact is REMEMBER only when its quote is
     * verified in the user's words AND lies inside the request's scope ({@link RememberIntent#scope}), compared with
     * the gate's own folding. Everything else of the turn is judged as if nothing had been asked.
     */
    static boolean inScope(StructuredFactGate.StructuredFact label, String scope) {
        return label != null && scope != null && !scope.isBlank() && label.quoteVerified() && label.quote() != null
                && StructuredFactGate.quoteFound(label.quote(), scope);
    }

    private AutoLearnPolicy() {
    }

    /** {@code autoSoFar}: how many facts this turn already auto-learned (AUTO only; REMEMBER has no cap of its own). */
    static Verdict judge(Input in, int autoSoFar) {
        if (in.label() == null || in.action() != MemoryAction.CREATE) {
            return Verdict.PROPOSE;
        }
        if (in.remember()) {
            return Verdict.REMEMBER;
        }
        StructuredFactGate.StructuredFact l = in.label();
        boolean safe = in.fresh()
                && autoSoFar < MAX_AUTO_PER_TURN
                && StructuredFactGate.EXPLICIT.equals(l.explicitness()) && l.quoteVerified()
                && "high".equals(l.confidence())
                && StructuredFactGate.NONE.equals(l.sensitivity())
                && !CLOSED_TOPICS.contains(l.topic())
                && !"health".equals(in.category())
                && (StructuredFactGate.DURABLE.equals(l.duration())
                        || (StructuredFactGate.TEMPORARY.equals(l.duration()) && l.validTo() != null));
        return safe ? Verdict.AUTO : Verdict.PROPOSE;
    }
}
