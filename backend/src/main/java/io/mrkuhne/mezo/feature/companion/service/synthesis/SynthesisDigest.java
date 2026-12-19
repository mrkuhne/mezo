package io.mrkuhne.mezo.feature.companion.service.synthesis;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.HexFormat;

/** Atlas 3.2: the digest a background step stores of its input — SHA-256, hex; the text itself is never stored. */
public final class SynthesisDigest {

    private SynthesisDigest() {
    }

    /** The digest of the parts in order (a part separator keeps "ab","c" apart from "a","bc"); null parts count as empty. */
    public static String of(String... parts) {
        try {
            MessageDigest sha = MessageDigest.getInstance("SHA-256");
            for (String part : parts) {
                sha.update((part == null ? "" : part).getBytes(StandardCharsets.UTF_8));
                sha.update((byte) 0x1f);
            }
            return HexFormat.of().formatHex(sha.digest());
        } catch (NoSuchAlgorithmException e) {
            throw new AssertionError("SHA-256 is a mandatory JDK algorithm", e);
        }
    }
}
