package io.mrkuhne.mezo.feature.companion.port;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class ChatActionPortTest {

    @Test
    void testWithoutMarkers_shouldDropTheCopiedLine_whenTheModelRepeatsTheCard() {
        assertThat(ChatActionPort.withoutMarkers("Javítottam három tojásra.  \n[KÁRTYA KÉSZ] reggeli: tojás 3 db"))
            .isEqualTo("Javítottam három tojásra.");
        assertThat(ChatActionPort.withoutMarkers("Ez már [ELVÉGEZVE A KÁRTYÁN] megvan.")).isEqualTo("Ez már megvan.");
        assertThat(ChatActionPort.withoutMarkers("[KÁRTYA KÉSZ] víz, 300 ml")).isEqualTo("víz, 300 ml");
        assertThat(ChatActionPort.withoutMarkers("Sima válasz [1] hivatkozással.")).isEqualTo("Sima válasz [1] hivatkozással.");
        assertThat(ChatActionPort.withoutMarkers(null)).isNull();
    }
}
