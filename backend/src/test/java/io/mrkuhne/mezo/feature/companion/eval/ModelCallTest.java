package io.mrkuhne.mezo.feature.companion.eval;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import org.junit.jupiter.api.Test;

class ModelCallTest {

    private static ModelCall call(String operation, String status) {
        return new ModelCall("proactive_feed", operation, "claude-sonnet-5-5", "s", "", "u", null, status, "SMART", 9);
    }

    @Test
    void failure_shouldNameTheFailedCalls_whenTheFeatureSwallowedTheError() {
        assertThat(ModelCall.failure(List.of(call("morning", "SUCCESS"), call("people", "ERROR"))))
            .isEqualTo("1 of 2 model calls failed: proactive_feed/people");
    }

    @Test
    void failure_shouldBeNull_whenEveryCallAnsweredOrNoneWasMade() {
        assertThat(ModelCall.failure(List.of(call("morning", "SUCCESS")))).isNull();
        assertThat(ModelCall.failure(List.of())).isNull();
    }
}
