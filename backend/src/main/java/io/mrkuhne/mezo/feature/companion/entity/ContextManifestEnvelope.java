package io.mrkuhne.mezo.feature.companion.entity;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/**
 * Typed jsonb envelope for ai_message.context_manifest (Atlas 4.1, mezo-r36n9.485.12) — what one answer was given, in
 * numbers and ids only. Never a text: a forgotten sentence must not survive here, and {@code hash} is a short digest of
 * what was supplied, to tell later whether the row said the same thing then.
 */
public record ContextManifestEnvelope(String depth, int totalChars, List<Block> blocks, List<Item> items) {

    /** One part of the request. {@code dropped}: how many items the budget or the repeat rule left out of it. */
    public record Block(String name, int chars, int items, int dropped) {
    }

    /** One supplied fact, memory or person; {@code form} is {@link #FULL} or {@link #SHORT}. */
    public record Item(String kind, UUID id, UUID memoryItemId, String hash, String form) {
    }

    public static final String FULL = "full";
    public static final String SHORT = "short";
    public static final String TOOLS = "tools";

    /** The manifest with this turn's tool results; {@code repeats}: recalled lines left out because a result has them. */
    public static ContextManifestEnvelope withTools(ContextManifestEnvelope manifest, int chars, int results,
            int repeats) {
        if (manifest == null || (chars == 0 && results == 0)) {
            return manifest;
        }
        List<Block> blocks = new ArrayList<>(manifest.blocks());
        blocks.add(new Block(TOOLS, chars, results, repeats));
        return new ContextManifestEnvelope(manifest.depth(), manifest.totalChars() + chars, List.copyOf(blocks),
                manifest.items());
    }
}
