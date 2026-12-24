package io.mrkuhne.mezo.feature.companion.service;

import org.springframework.test.context.TestPropertySource;

/** Atlas 4.4 (mezo-r36n9.485.15): the same turn with {@code fast-recall} on. */
@TestPropertySource(properties = "mezo.companion.atlas.fast-recall=true")
class FastRecallTurnIT extends FastRecallTurnOffIT {

    @Override
    boolean on() {
        return true;
    }
}
