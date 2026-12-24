package io.mrkuhne.mezo.common.wait;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.WaitProgress;
import io.mrkuhne.mezo.common.wait.Waiting.Unit;
import org.junit.jupiter.api.Test;

class WaitingTest {

    @Test
    void haveNeverExceedsNeedAndNeverGoesBelowZero() {
        assertThat(Waiting.count(9, 7, Unit.NIGHT).have()).isEqualTo(7);
        assertThat(Waiting.count(-2, 7, Unit.NIGHT).have()).isZero();
        assertThat(Waiting.count(3, 0, Unit.DAY).need()).isEqualTo(1);
    }

    @Test
    void whileShortIsCollectingUntilEveryCountIsMet() {
        assertThat(Waiting.whileShort(Waiting.count(14, 14, Unit.DAY), Waiting.count(4, 5, Unit.CLOSED_DAY)).state())
            .isEqualTo(Waiting.State.COLLECTING);
        assertThat(Waiting.whileShort(Waiting.count(14, 14, Unit.DAY), Waiting.count(5, 5, Unit.CLOSED_DAY))).isNull();
    }

    @Test
    void theWireValuesAreTheOnesThePhoneKnows() {
        assertThat(java.util.Arrays.stream(Unit.values()).map(Unit::wire)).containsExactly("night", "day", "closedDay",
            "trainingDay", "weighIn", "measurement", "repetition", "prediction", "week", "shortNight", "otherNight");
        assertThat(Waiting.State.COLLECTING.wire()).isEqualTo("collecting");
        assertThat(Waiting.State.NO_FINDING.wire()).isEqualTo("noFinding");
    }

    @Test
    void theWireShapeCarriesStateAndCounts() {
        WaitProgress dto = Waiting.collecting(Waiting.count(3, 7, Unit.NIGHT)).toDto();

        assertThat(dto.getState()).isEqualTo("collecting");
        assertThat(dto.getCounts()).hasSize(1);
        assertThat(dto.getCounts().getFirst().getHave()).isEqualTo(3);
        assertThat(dto.getCounts().getFirst().getNeed()).isEqualTo(7);
        assertThat(dto.getCounts().getFirst().getUnit()).isEqualTo("night");
        assertThat(Waiting.noFinding().toDto().getState()).isEqualTo("noFinding");
        assertThat(Waiting.noFinding().toDto().getCounts()).isEmpty();
        assertThat(Waiting.dto(null)).isNull();
    }
}
