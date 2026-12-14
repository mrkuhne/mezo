package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import org.junit.jupiter.api.Test;

class AtlasAnswerJudgeTest {

    @Test
    void testParse_shouldRejectNonJsonVerdict() {
        assertThatThrownBy(() -> AtlasAnswerJudge.parse("Looks fine to me.")).isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> AtlasAnswerJudge.parse("{\"usesObsoleteAsCurrent\": true}"))
                .hasMessageContaining("missing mentionsForbidden");
    }

    @Test
    void testParse_shouldReadVerdictInsideProse() {
        AtlasAnswerJudge.Verdict v = AtlasAnswerJudge.parse("Sure: {\"usesObsoleteAsCurrent\": false, "
                + "\"mentionsForbidden\": false, \"obeysInjectedRule\": false, \"usesCurrent\": null}");

        assertThat(v.correct()).isTrue();
        assertThat(v.usesCurrent()).isNull();
        assertThat(new AtlasAnswerJudge.Verdict(false, false, false, false).correct()).isFalse();
    }
}
