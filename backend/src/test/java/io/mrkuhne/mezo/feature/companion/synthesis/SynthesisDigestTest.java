package io.mrkuhne.mezo.feature.companion.synthesis;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.service.synthesis.SynthesisDigest;
import org.junit.jupiter.api.Test;

class SynthesisDigestTest {

    @Test
    void testOf_shouldBeStable_andA64CharLowercaseHex() {
        assertThat(SynthesisDigest.of("a", "b")).isEqualTo(SynthesisDigest.of("a", "b")).matches("[0-9a-f]{64}");
    }

    @Test
    void testOf_shouldMatchTheKnownSha256_ofTheSinglePartPlusSeparator() {
        // sha256("abc" + 0x1f) — pins the algorithm and the separator byte
        assertThat(SynthesisDigest.of("abc")).isEqualTo(
                java.util.HexFormat.of().formatHex(sha256(new byte[] {'a', 'b', 'c', 0x1f})));
    }

    @Test
    void testOf_shouldKeepPartBoundariesApart() {
        assertThat(SynthesisDigest.of("ab", "c")).isNotEqualTo(SynthesisDigest.of("a", "bc"));
    }

    @Test
    void testOf_shouldDependOnOrder_andTreatNullAsEmpty() {
        assertThat(SynthesisDigest.of("a", "b")).isNotEqualTo(SynthesisDigest.of("b", "a"));
        assertThat(SynthesisDigest.of("a", null)).isEqualTo(SynthesisDigest.of("a", ""));
        assertThat(SynthesisDigest.of((String) null)).isEqualTo(SynthesisDigest.of(""));
    }

    @Test
    void testOf_shouldDifferForDifferentText() {
        assertThat(SynthesisDigest.of("Reggel kávét iszik.")).isNotEqualTo(SynthesisDigest.of("Reggel teát iszik."));
    }

    private static byte[] sha256(byte[] input) {
        try {
            return java.security.MessageDigest.getInstance("SHA-256").digest(input);
        } catch (java.security.NoSuchAlgorithmException e) {
            throw new AssertionError(e);
        }
    }
}
