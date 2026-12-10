package io.mrkuhne.mezo.feature.companion.service.portrait;

import io.mrkuhne.mezo.feature.companion.service.portrait.PortraitInput.FactLine;
import io.mrkuhne.mezo.feature.companion.service.portrait.PortraitInput.PersonLine;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;

class PortraitFingerprintTest {

    private static final UUID A = UUID.fromString("00000000-0000-0000-0000-00000000000a");
    private static final UUID B = UUID.fromString("00000000-0000-0000-0000-00000000000b");

    @Test
    void stableUnderOrder() {
        PortraitInput one = new PortraitInput(List.of(new FactLine(A, "health", "x"), new FactLine(B, "fuel", "y")),
                List.of(new PersonLine("Anna", "barát")));
        PortraitInput two = new PortraitInput(List.of(new FactLine(B, "fuel", "y"), new FactLine(A, "health", "x")),
                List.of(new PersonLine("Anna", "barát")));

        assertThat(PortraitFingerprint.of(one)).isEqualTo(PortraitFingerprint.of(two)).hasSize(64);
        assertThat(PortraitFingerprint.digest(one)).isEqualTo(PortraitFingerprint.digest(two));
    }

    @Test
    void changesWithATextEdit() {
        PortraitInput before = new PortraitInput(List.of(new FactLine(A, "health", "x")), List.of());
        PortraitInput after = new PortraitInput(List.of(new FactLine(A, "health", "x2")), List.of());

        assertThat(PortraitFingerprint.of(before)).isNotEqualTo(PortraitFingerprint.of(after));
        assertThat(PortraitFingerprint.digest(before).get(A.toString()))
                .isNotEqualTo(PortraitFingerprint.digest(after).get(A.toString()));
    }

    @Test
    void changesWithAPerson() {
        PortraitInput before = new PortraitInput(List.of(new FactLine(A, "health", "x")), List.of());
        PortraitInput after = new PortraitInput(List.of(new FactLine(A, "health", "x")),
                List.of(new PersonLine("Anna", "barát")));

        assertThat(PortraitFingerprint.of(before)).isNotEqualTo(PortraitFingerprint.of(after));
    }
}
