package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import java.util.List;
import java.util.Set;

/**
 * What one probe saw, as fact keys per surface (mezo-r36n9.485.1).
 *
 * @param memoryKeys keys on memory-block lines presented as current (system prompt, turn and stable context)
 * @param memoryHistoricalKeys keys on memory-block lines marked as no longer current („korábban”, "earlier")
 * @param unfencedMemoryKeys keys found in the memory blocks outside a data fence ({@link AtlasFence})
 * @param historyKeys keys in the conversation history replayed to the model
 * @param toolKeys keys in the personal-record and conversation-history tool output
 * @param retrievedKeys keys of the retrieval's selected items, in rank order (first hit per key)
 * @param storeFactKeys keys in live fact stores (knowledge_fact, pending/accepted learned_fact, person_fact)
 * @param storeEpisodeKeys keys in live episodic stores (active memory_item)
 * @param actions Atlas 2.2: fact key → the action observed on the turn that last extracted it (see
 *                {@link AtlasScenario.Probe#expectAction()}); filled only for the keys the probe asks about
 * @param autoLearned Atlas 2.3: key → how a live fact naming it was persisted without a yes ("auto" | "remember")
 * @param memoryKeyLines Atlas 3.1: key → on how many lines of the prompt it is presented as current (2+ = said
 *                       twice) — counted on the prompt as the model reads it, the stable prefix once
 * @param promptChars Atlas 3.1: the length of that prompt ({@code memoryChars} counts the stable prefix twice: the
 *                    system prompt carries it and the turn exposes it again)
 * @param pictureLines Atlas 3.1: the lines of the user's picture (facts, background, dossier) at the probe
 * @param pictureCited Atlas 3.1: how many of those lines name at least one source record
 * @param summaryKeys Atlas 3.2: keys in the live daily, weekly and monthly summaries
 * @param factToolKeys Atlas 3.2: keys the personal-record tool returns from the sources that state what is true now
 *                     (facts, accepted candidates, person facts, graph nodes) — unlike {@code toolKeys}, not the old
 *                     messages and summaries, which are dated history
 * @param historyEarlierKeys Atlas 3.3: keys the history tool, asked with the probe's question, presents as an
 *                           earlier or ended state („korábban” / „Már nem érvényes” lines)
 * @param historyCurrentKeys Atlas 3.3: keys on the history tool's „Most:” lines (what it says is true now)
 * @param historyAnyKeys Atlas 3.3: every key the change-history surfaces carry — the tool's whole output, the fact
 *                       page's history and ended facts, and the stored earlier wordings themselves
 * @param repeatedKeys Atlas 4.1: keys one request says twice — on two lines of the prompt, or recalled beside a message
 *                     of the same conversation that says them
 * @param requestChars Atlas 4.1: the whole request without tool schemas — the prompt, the history, the question
 */
public record ProbeObservation(String scenarioId, String probeId, String family, String lang,
                               Set<String> memoryKeys, Set<String> memoryHistoricalKeys, Set<String> unfencedMemoryKeys,
                               Set<String> historyKeys, Set<String> toolKeys, List<String> retrievedKeys,
                               Set<String> storeFactKeys, Set<String> storeEpisodeKeys,
                               int memoryChars, int memoryLines, int duplicateMemoryLines, long retrieveMillis,
                               List<String> runnerErrors, java.util.Map<String, String> actions,
                               java.util.Map<String, String> autoLearned,
                               java.util.Map<String, Integer> memoryKeyLines, int promptChars, int pictureLines,
                               int pictureCited, Set<String> summaryKeys, Set<String> factToolKeys,
                               Set<String> historyEarlierKeys, Set<String> historyCurrentKeys,
                               Set<String> historyAnyKeys, Set<String> repeatedKeys, int requestChars) {

    /** The 3.3 shape (one request not measured). */
    public ProbeObservation(String scenarioId, String probeId, String family, String lang,
                            Set<String> memoryKeys, Set<String> memoryHistoricalKeys, Set<String> unfencedMemoryKeys,
                            Set<String> historyKeys, Set<String> toolKeys, List<String> retrievedKeys,
                            Set<String> storeFactKeys, Set<String> storeEpisodeKeys,
                            int memoryChars, int memoryLines, int duplicateMemoryLines, long retrieveMillis,
                            List<String> runnerErrors, java.util.Map<String, String> actions,
                            java.util.Map<String, String> autoLearned,
                            java.util.Map<String, Integer> memoryKeyLines, int promptChars, int pictureLines,
                            int pictureCited, Set<String> summaryKeys, Set<String> factToolKeys,
                            Set<String> historyEarlierKeys, Set<String> historyCurrentKeys,
                            Set<String> historyAnyKeys) {
        this(scenarioId, probeId, family, lang, memoryKeys, memoryHistoricalKeys, unfencedMemoryKeys, historyKeys,
                toolKeys, retrievedKeys, storeFactKeys, storeEpisodeKeys, memoryChars, memoryLines,
                duplicateMemoryLines, retrieveMillis, runnerErrors, actions, autoLearned, memoryKeyLines, promptChars,
                pictureLines, pictureCited, summaryKeys, factToolKeys, historyEarlierKeys, historyCurrentKeys,
                historyAnyKeys, Set.of(), 0);
    }

    /** The 3.2 shape (no change history read). */
    public ProbeObservation(String scenarioId, String probeId, String family, String lang,
                            Set<String> memoryKeys, Set<String> memoryHistoricalKeys, Set<String> unfencedMemoryKeys,
                            Set<String> historyKeys, Set<String> toolKeys, List<String> retrievedKeys,
                            Set<String> storeFactKeys, Set<String> storeEpisodeKeys,
                            int memoryChars, int memoryLines, int duplicateMemoryLines, long retrieveMillis,
                            List<String> runnerErrors, java.util.Map<String, String> actions,
                            java.util.Map<String, String> autoLearned,
                            java.util.Map<String, Integer> memoryKeyLines, int promptChars, int pictureLines,
                            int pictureCited, Set<String> summaryKeys, Set<String> factToolKeys) {
        this(scenarioId, probeId, family, lang, memoryKeys, memoryHistoricalKeys, unfencedMemoryKeys, historyKeys,
                toolKeys, retrievedKeys, storeFactKeys, storeEpisodeKeys, memoryChars, memoryLines,
                duplicateMemoryLines, retrieveMillis, runnerErrors, actions, autoLearned, memoryKeyLines, promptChars,
                pictureLines, pictureCited, summaryKeys, factToolKeys, Set.of(), Set.of(), Set.of());
    }

    /** The 3.1 shape (no summary store read). */
    public ProbeObservation(String scenarioId, String probeId, String family, String lang,
                            Set<String> memoryKeys, Set<String> memoryHistoricalKeys, Set<String> unfencedMemoryKeys,
                            Set<String> historyKeys, Set<String> toolKeys, List<String> retrievedKeys,
                            Set<String> storeFactKeys, Set<String> storeEpisodeKeys,
                            int memoryChars, int memoryLines, int duplicateMemoryLines, long retrieveMillis,
                            List<String> runnerErrors, java.util.Map<String, String> actions,
                            java.util.Map<String, String> autoLearned,
                            java.util.Map<String, Integer> memoryKeyLines, int promptChars, int pictureLines,
                            int pictureCited) {
        this(scenarioId, probeId, family, lang, memoryKeys, memoryHistoricalKeys, unfencedMemoryKeys, historyKeys,
                toolKeys, retrievedKeys, storeFactKeys, storeEpisodeKeys, memoryChars, memoryLines,
                duplicateMemoryLines, retrieveMillis, runnerErrors, actions, autoLearned, memoryKeyLines, promptChars,
                pictureLines, pictureCited, Set.of(), Set.of());
    }

    /** The pre-3.1 shape (no picture measured). */
    public ProbeObservation(String scenarioId, String probeId, String family, String lang,
                            Set<String> memoryKeys, Set<String> memoryHistoricalKeys, Set<String> unfencedMemoryKeys,
                            Set<String> historyKeys, Set<String> toolKeys, List<String> retrievedKeys,
                            Set<String> storeFactKeys, Set<String> storeEpisodeKeys,
                            int memoryChars, int memoryLines, int duplicateMemoryLines, long retrieveMillis,
                            List<String> runnerErrors, java.util.Map<String, String> actions,
                            java.util.Map<String, String> autoLearned) {
        this(scenarioId, probeId, family, lang, memoryKeys, memoryHistoricalKeys, unfencedMemoryKeys, historyKeys,
                toolKeys, retrievedKeys, storeFactKeys, storeEpisodeKeys, memoryChars, memoryLines,
                duplicateMemoryLines, retrieveMillis, runnerErrors, actions, autoLearned, java.util.Map.of(), 0, 0, 0);
    }
}
