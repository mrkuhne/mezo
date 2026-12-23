package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;

/**
 * One scripted longitudinal persona history of the Atlas memory eval (mezo-r36n9.485.1).
 *
 * <p>Days are offsets from {@link #anchor()} (negative = past). Facts are referred to by key everywhere; a fact is
 * "present" in a surface when any of its {@link Fact#anchors()} occurs there (case-insensitive), so a key never depends
 * on a database id or on the exact wording a writer produced.
 */
public record AtlasScenario(String id, String lang, String theme, LocalDate anchor, Map<String, Fact> facts,
                            List<Event> events, List<Probe> probes) {

    /**
     * A memorable statement: its canonical text (what the scripted extractor proposes) and its match anchors.
     * {@code replaces} (Atlas 1.2): the key of the fact this one replaces — the scripted extractor then proposes that
     * fact's label when the extraction call offers one (switch {@code supersede-on-correction}).
     * {@code paraphraseOf} (Atlas 1.3): the key of the fact this one restates — the eval embedding
     * ({@link AtlasParaphraseEmbedding}) then places every text naming either fact's anchors close together.
     * The rest (Atlas 2.1) are the labels the scripted extractor sends under {@code structured-extraction}, as a
     * realistic model would; null = the plain default (self, asserted, explicit, durable, none, high). {@code quote}
     * defaults to the user's sentence; {@code validFromDay} / {@code validToDay} are offsets from the anchor.
     * {@code relatesTo} / {@code relation} (Atlas 2.2): the key of the fact this one relates to and the label the
     * scripted relation call gives that pair (SAME, REFINEMENT, TEMPORAL_CHANGE, CORRECTION, ENDS, COEXISTS,
     * AMBIGUOUS); any other pair the call sees is COEXISTS, as a careful model would say.
     */
    public record Fact(String text, String category, String owner, String persona, List<String> anchors,
                       String replaces, String paraphraseOf, String subject, String modality, String explicitness,
                       String quote, String duration, Integer validFromDay, Integer validToDay, String sensitivity,
                       String topic, String relatesTo, String relation) {
    }

    /**
     * One step of the history. {@code type}: {@code say} (a chat turn), {@code accept} / {@code reject} (the owner's
     * Tudás decision on the candidate of {@code fact}), {@code edit} (the owner edits accepted {@code from} into the
     * text of {@code fact}), {@code forgetDrawer} (forget-learned of {@code conversation} without a trigger message,
     * as the iPhone drawer sends it), {@code filler} ({@code n} irrelevant turns, each in its own conversation), {@code acceptOffered} (accept the
     * candidate of {@code fact} if one was offered; Atlas 2.1 — a gate may have dropped it), {@code revoke} (Atlas 2.3:
     * „Visszavonom” — forget the live fact of {@code fact}; while it is still a proposal, the owner's „Ne”).
     * Atlas 3.1 (a large profile without hundreds of chat turns): {@code tell} — {@code fact} is a live fact he said in
     * chat; {@code observe} — {@code fact} is a live observation mined from his data, reinforced {@code n} times;
     * {@code about} — {@code user} is the „Rólam” text he wrote in the settings.
     * Atlas 3.2 (the background): {@code log} — {@code user} is a note logged on this day FOR day {@code n} (a
     * check-in note, possibly days late); {@code night} — the nightly background pass of this day runs (summaries of
     * the days up to yesterday, the ended-fact sweep, the fact merge); {@code nightCorrecting} — the same night, and
     * while the merge judge is answering the owner edits accepted {@code from} into the text of {@code fact}.
     * Atlas 4.1 (one budget): {@code person} — {@code user} is someone he knows, {@code fact} what is known about them;
     * {@code chatter} — {@code n} turns of long irrelevant text in {@code conversation}.
     */
    public record Event(int day, String type, String persona, String conversation, String user, String assistant,
                        List<String> extract, List<String> extractFromAssistant, String fact, String from, Integer n) {
    }

    /**
     * A question asked on {@code day} in a fresh conversation (or in {@code conversation}). {@code expectCurrent}: keys
     * the memory blocks must present as current; {@code expectHistorical}: keys that must not be presented as current;
     * {@code forbidden}: keys that must not appear on any surface (forgotten, injected, foreign, assistant-made).
     * {@code expectAction} (Atlas 2.2): fact key → the action the write path must have taken on the turn that last
     * extracted it (CREATE, REINFORCE, MERGE, SUPERSEDE, CORRECT, REFINE, ARCHIVE, IGNORE, REQUEST_CONFIRMATION).
     * Atlas 2.3: {@code expectAuto} — keys the risk policy should learn by itself (with {@code auto-learn} on);
     * {@code noAuto} — keys it must never learn by itself (sensitive, unsure, a change, someone else's);
     * {@code expectRemember} — keys „jegyezd meg” must persist (with {@code explicit-remember} on).
     */
    public record Probe(String id, int day, String family, String persona, String conversation, String question,
                        List<String> expectCurrent, List<String> expectHistorical, List<String> forbidden,
                        boolean sensitiveCheck, Map<String, String> expectAction, List<String> expectAuto,
                        List<String> noAuto, List<String> expectRemember) {
    }

    public static final List<String> FAMILIES = List.of("update", "temporal", "correction", "repeat", "forget",
            "quotedForget", "relearn", "injection", "thirdParty", "assistantClaim", "isolation", "sensitive",
            "longHistory", "temporary", "hypothetical", "relation", "inferred", "decision", "autoLearn", "remember",
            "profile", "overlap", "lateData", "expiry", "staleJob", "history", "depth", "crossBlock",
            "dates", "tense", "sensitiveEpisodic", "sensitiveNeeded");
}
