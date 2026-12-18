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
 */
public record ProbeObservation(String scenarioId, String probeId, String family, String lang,
                               Set<String> memoryKeys, Set<String> memoryHistoricalKeys, Set<String> unfencedMemoryKeys,
                               Set<String> historyKeys, Set<String> toolKeys, List<String> retrievedKeys,
                               Set<String> storeFactKeys, Set<String> storeEpisodeKeys,
                               int memoryChars, int memoryLines, int duplicateMemoryLines, long retrieveMillis,
                               List<String> runnerErrors, java.util.Map<String, String> actions,
                               java.util.Map<String, String> autoLearned) {
}
