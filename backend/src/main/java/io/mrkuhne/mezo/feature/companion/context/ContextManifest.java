package io.mrkuhne.mezo.feature.companion.context;

import io.mrkuhne.mezo.feature.companion.entity.ContextManifestEnvelope;
import io.mrkuhne.mezo.feature.companion.entity.ContextManifestEnvelope.Block;
import io.mrkuhne.mezo.feature.companion.entity.ContextManifestEnvelope.Item;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.List;
import java.util.UUID;

/** Atlas 4.1 (mezo-r36n9.485.12): collects what one request was built of. Takes texts, keeps only their lengths and hashes. */
public final class ContextManifest {

    private static final int HASH_BYTES = 8;

    private final ContextDepth depth;
    private final List<Block> blocks = new ArrayList<>();
    private final List<Item> items = new ArrayList<>();
    private int total;

    public ContextManifest(ContextDepth depth) {
        this.depth = depth;
    }

    /** An empty block is not listed unless something was left out of it. */
    public ContextManifest block(String name, int chars, int count, int dropped) {
        if (chars > 0 || dropped > 0) {
            blocks.add(new Block(name, chars, count, dropped));
            total += chars;
        }
        return this;
    }

    /** {@code text} may be null: the row is listed without a hash. */
    public ContextManifest item(String kind, UUID id, UUID memoryItemId, String text, boolean shortened) {
        items.add(new Item(kind, id, memoryItemId, text == null ? null : hash(text),
                shortened ? ContextManifestEnvelope.SHORT : ContextManifestEnvelope.FULL));
        return this;
    }

    public ContextManifestEnvelope build() {
        return new ContextManifestEnvelope(depth.name(), total, List.copyOf(blocks), List.copyOf(items));
    }

    static String hash(String text) {
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256").digest(text.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(digest, 0, HASH_BYTES);
        } catch (NoSuchAlgorithmException e) {
            throw new AssertionError(e); // SHA-256 is mandatory on every JVM
        }
    }
}
