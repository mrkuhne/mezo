package io.mrkuhne.mezo.feature.companion.service.portrait;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** Content hashes of a {@link PortraitInput} — stable under input order, moved by any text edit. */
public final class PortraitFingerprint {

    private PortraitFingerprint() {}

    /** SHA-256 hex over the sorted {@code id|text} fact lines and {@code name|relationship} person lines. */
    public static String of(PortraitInput input) {
        List<String> facts = input.facts().stream().map(f -> f.id() + "|" + f.text()).sorted().toList();
        List<String> people = input.people().stream().map(p -> p.name() + "|" + p.relationshipHu()).sorted().toList();
        return sha(String.join("\n", facts) + "\n--\n" + String.join("\n", people));
    }

    /** Fact id → sha of its text, in id order. */
    public static Map<String, String> digest(PortraitInput input) {
        Map<String, String> digest = new LinkedHashMap<>();
        input.facts().stream()
                .sorted((a, b) -> a.id().compareTo(b.id()))
                .forEach(f -> digest.put(f.id().toString(), sha(f.text())));
        return digest;
    }

    static String sha(String value) {
        try {
            return HexFormat.of().formatHex(
                    MessageDigest.getInstance("SHA-256").digest(value.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            throw new AssertionError(e); // SHA-256 is mandatory on every JVM
        }
    }
}
