package io.mrkuhne.mezo.feature.lifelog.context;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import java.util.List;
import java.util.Map;

/**
 * What an AI feature was given.
 *
 * @param fingerprint of the watched facts; null when something could not be read, so the text written from it is not
 *                    taken for a finished one
 * @param included    how many facts of each kind the text says
 * @param omitted     what the text had to leave out, for the log
 */
public record RenderedContext(String text, String fingerprint, Map<FactType, Integer> included, List<String> omitted) {

    /** The same with words that are no facts: the fingerprint stays what it was. */
    public RenderedContext followedBy(String words) {
        return words.isEmpty() ? this : new RenderedContext(text + "\n" + words, fingerprint, included, omitted);
    }

    /** Every asked source answered. */
    public boolean complete() {
        return fingerprint != null;
    }
}
