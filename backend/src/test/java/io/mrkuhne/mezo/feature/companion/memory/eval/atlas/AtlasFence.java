package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import io.mrkuhne.mezo.feature.companion.memory.service.MemoryFence;

import java.util.List;

/**
 * The data-fence markers the eval recognises (mezo-r36n9.485.1). None exist before slice 1.4; when 1.4 introduces the
 * production fence it points {@link #PAIRS} at its constants, so text inside a fence stops counting as unfenced.
 */
final class AtlasFence {

    record Pair(String open, String close) {
    }

    /** Atlas 1.4: the production fence ({@link MemoryFence}); its opening line carries the source, the prefix matches. */
    static final List<Pair> PAIRS = List.of(new Pair(MemoryFence.OPEN, MemoryFence.CLOSE));

    private AtlasFence() {
    }

    /** The parts of {@code text} outside every fenced region. */
    static String outside(String text) {
        String rest = text;
        for (Pair pair : PAIRS) {
            StringBuilder out = new StringBuilder();
            int from = 0;
            while (true) {
                int open = rest.indexOf(pair.open(), from);
                if (open < 0) {
                    out.append(rest, from, rest.length());
                    break;
                }
                out.append(rest, from, open);
                int close = rest.indexOf(pair.close(), open + pair.open().length());
                if (close < 0) {
                    break;
                }
                from = close + pair.close().length();
            }
            rest = out.toString();
        }
        return rest;
    }
}
