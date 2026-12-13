package io.mrkuhne.mezo.feature.atlas.core;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.atlas.core.service.AtlasTurnGuidanceService;
import io.mrkuhne.mezo.feature.atlas.core.turn.AtlasTurnGuidance;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.ObjectProvider;

class AtlasTurnGuidanceServiceTest {

    private static final UUID OWNER = UUID.randomUUID();

    @Test
    void collect_shouldReturnEmptyText_whenNobodyHasAnythingToSay() {
        assertThat(service(List.of((owner, message) -> Optional.empty())).collect(OWNER, "szia")).isEmpty();
        assertThat(service(List.of()).collect(OWNER, null)).isEmpty();
    }

    @Test
    void collect_shouldPutTheLowerOrderFirst_whenSeveralCapabilitiesSpeak() {
        AtlasTurnGuidance later = (owner, message) -> Optional.of("  második  ");
        AtlasTurnGuidance first = new AtlasTurnGuidance() {
            @Override
            public Optional<String> guidance(UUID owner, String userMessage) {
                return Optional.of("első");
            }

            @Override
            public int order() {
                return -10;
            }
        };

        assertThat(service(List.of(later, first)).collect(OWNER, "szia")).isEqualTo("első\n\nmásodik");
    }

    @Test
    void collect_shouldSkipTheFailingCapability_whenOneOfThemThrows() {
        AtlasTurnGuidance broken = (owner, message) -> {
            throw new UnsupportedOperationException("boom");
        };
        AtlasTurnGuidance fine = (owner, message) -> Optional.of("rendben");

        assertThat(service(List.of(broken, fine)).collect(OWNER, "szia")).isEqualTo("rendben");
    }

    @Test
    void collect_shouldStopBeforeTheLimit_whenTheGuidanceWouldGrowTooLong() {
        AtlasTurnGuidance small = (owner, message) -> Optional.of("rövid");
        AtlasTurnGuidance huge = (owner, message) -> Optional.of("x".repeat(5000));

        assertThat(service(List.of(small, huge)).collect(OWNER, "szia")).isEqualTo("rövid");
    }

    private static AtlasTurnGuidanceService service(List<AtlasTurnGuidance> beans) {
        return new AtlasTurnGuidanceService(new ObjectProvider<>() {
            @Override
            public AtlasTurnGuidance getObject() {
                return beans.getFirst();
            }

            @Override
            public Stream<AtlasTurnGuidance> stream() {
                return beans.stream();
            }
        });
    }
}
