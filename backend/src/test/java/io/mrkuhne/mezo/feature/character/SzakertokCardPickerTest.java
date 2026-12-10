package io.mrkuhne.mezo.feature.character;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.character.entity.CharacterClaimEntity;
import io.mrkuhne.mezo.feature.character.service.szakertok.SzakertokCardPicker;
import io.mrkuhne.mezo.feature.character.service.szakertok.SzakertokCardPicker.Candidates;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class SzakertokCardPickerTest {

    private static CharacterClaimEntity claim() {
        CharacterClaimEntity claim = new CharacterClaimEntity();
        claim.setId(UUID.randomUUID());
        claim.setProposedBy("edzo");
        return claim;
    }

    @Test
    void testPick_shouldFollowSpecOrder() {
        UUID result = UUID.randomUUID();
        UUID prediction = UUID.randomUUID();
        UUID offer = UUID.randomUUID();
        UUID next = UUID.randomUUID();
        CharacterClaimEntity confirm = claim();

        assertThat(SzakertokCardPicker.pick(new Candidates(Optional.of(result), Optional.of(prediction), true,
                Optional.of(offer), Optional.of(next), Optional.of(confirm))).orElseThrow().kind())
                .isEqualTo("EXPERIMENT_RESULT");
        assertThat(SzakertokCardPicker.pick(new Candidates(Optional.empty(), Optional.of(prediction), true,
                Optional.of(offer), Optional.of(next), Optional.of(confirm))).orElseThrow().kind())
                .isEqualTo("PREDICTION_RESULT");
        assertThat(SzakertokCardPicker.pick(new Candidates(Optional.empty(), Optional.empty(), false,
                Optional.of(offer), Optional.of(next), Optional.of(confirm))).orElseThrow().kind())
                .isEqualTo("EXPERIMENT_OFFER");
        assertThat(SzakertokCardPicker.pick(new Candidates(Optional.empty(), Optional.empty(), false,
                Optional.empty(), Optional.of(next), Optional.of(confirm))).orElseThrow().kind())
                .isEqualTo("PREDICTION_NEW");
        SzakertokCardPicker.Pick last = SzakertokCardPicker.pick(new Candidates(Optional.empty(), Optional.empty(), false,
                Optional.empty(), Optional.empty(), Optional.of(confirm))).orElseThrow();
        assertThat(last.kind()).isEqualTo("CONFIRM");
        assertThat(last.refId()).isEqualTo(confirm.getId());
        assertThat(last.expertKey()).isEqualTo("edzo");
        assertThat(SzakertokCardPicker.pick(new Candidates(Optional.empty(), Optional.empty(), false,
                Optional.empty(), Optional.empty(), Optional.empty()))).isEmpty();
    }

    @Test
    void testPick_shouldPutOpenOfferBeforeOlderPredictionResult_butNeverLoseTheResult() {
        UUID prediction = UUID.randomUUID();
        UUID offer = UUID.randomUUID();

        assertThat(SzakertokCardPicker.pick(new Candidates(Optional.empty(), Optional.of(prediction), false,
                Optional.of(offer), Optional.empty(), Optional.empty())).orElseThrow().kind())
                .isEqualTo("EXPERIMENT_OFFER");
        assertThat(SzakertokCardPicker.pick(new Candidates(Optional.empty(), Optional.of(prediction), true,
                Optional.of(offer), Optional.empty(), Optional.empty())).orElseThrow().kind())
                .isEqualTo("PREDICTION_RESULT");
        SzakertokCardPicker.Pick later = SzakertokCardPicker.pick(new Candidates(Optional.empty(),
                Optional.of(prediction), false, Optional.empty(), Optional.of(UUID.randomUUID()), Optional.empty()))
                .orElseThrow();
        assertThat(later.kind()).isEqualTo("PREDICTION_RESULT");
        assertThat(later.refId()).isEqualTo(prediction);
    }
}
