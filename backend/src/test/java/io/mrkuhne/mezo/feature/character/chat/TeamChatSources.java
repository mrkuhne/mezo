package io.mrkuhne.mezo.feature.character.chat;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import io.mrkuhne.mezo.feature.companion.service.ContextSnapshotAssembler;
import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import java.time.LocalDate;
import java.time.ZoneId;

/** The picture of his days the two writers put after their own block, for the tests that build a writer by hand. */
final class TeamChatSources {

    static final String LIVED = "a napjai innen jönnek";

    private TeamChatSources() {}

    static ContextSnapshotAssembler snapshots() {
        ContextSnapshotAssembler snapshots = mock(ContextSnapshotAssembler.class);
        when(snapshots.render(any(AiFeature.class), any(), any())).thenReturn(LIVED);
        when(snapshots.render(any(), any(), any(), any())).thenReturn(LIVED);
        return snapshots;
    }

    static SensitivityGate gate() {
        SensitivityGate gate = mock(SensitivityGate.class);
        when(gate.forQuestion(any(), any(), any())).thenReturn(OpenAreas.ALL);
        return gate;
    }

    static OwnerToday today() {
        OwnerToday today = mock(OwnerToday.class);
        when(today.zone()).thenReturn(ZoneId.of("Europe/Budapest"));
        when(today.today()).thenReturn(LocalDate.now());
        return today;
    }
}
