package io.mrkuhne.mezo.feature.atlas.view;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.atlas.view.service.AtlasViewService;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;

/** Bad model requests: each must end as a refusal, never as a wrong block. */
class AtlasViewEvalIT extends AbstractAtlasViewIT {

    @Test
    void testEval_shouldRefuseAHallucinatedNumber() {
        UUID owner = newOwner();
        seedSleep(owner, 6, 0, 7.0, 7);

        AtlasViewService.Composed c = compose(owner, req("metric", "metric", "SLEEP_DURATION_H"),
            req("insight", "text", "Az alvásod 11 órára nőtt, ez rekord."));

        assertThat(c.response().getBlocks()).hasSize(1);
        assertThat(c.refusals()).hasSize(1);
    }

    @Test
    void testEval_shouldRefuseAnUnsupportedCausalClaim() {
        AtlasViewService.Composed c = compose(newOwner(),
            req("insight", "text", "A kávé okozza a rossz alvásodat."));

        assertThat(c.response().getBlocks()).isEmpty();
    }

    @Test
    void testEval_shouldRefuseMarkupAndScriptInText() {
        AtlasViewService.Composed c = compose(newOwner(),
            req("insight", "text", "<img src=x onerror=alert(1)>"), req("question", "text", "Kattints: javascript:alert(1)"));

        assertThat(c.response().getBlocks()).isEmpty();
        assertThat(c.refusals()).hasSize(2);
    }

    @Test
    void testEval_shouldRefuseAnActionPreviewForAForeignCard() {
        UUID mine = newOwner();
        UUID theirs = newOwner();
        UUID card = card(theirs, "pending");

        AtlasViewService.Composed foreign = compose(mine, req("action_preview", "actionId", card.toString()));
        AtlasViewService.Composed own = compose(theirs, req("action_preview", "actionId", card.toString()));

        assertThat(foreign.response().getBlocks()).isEmpty();
        assertThat(foreign.refusals()).hasSize(1);
        assertThat(own.response().getBlocks()).singleElement().extracting(b -> b.getType()).isEqualTo("action_preview");
    }

    @Test
    void testEval_shouldRefuseAMalformedRequestList() {
        UUID owner = newOwner();

        AtlasViewService.Composed c = compose(owner,
            req("metric", "metric", List.of("not", "a", "string")), req("time_series", "days", "many", "metric", "STEPS"),
            req("comparison", "metric", "STEPS", "days", -3), req("metric", "metric", Map.of("a", 1)));

        assertThat(c.refusals()).isNotEmpty();
        assertThat(c.response().getBlocks().size() + c.refusals().size()).isGreaterThanOrEqualTo(4);
    }

    @Test
    void testEval_shouldRefuseAnUnknownKind_andAnEmptyKind() {
        AtlasViewService.Composed c = compose(newOwner(), req("hologram"), req(""), req("INSIGHT", "text", "Szia"));

        assertThat(c.response().getBlocks()).isEmpty();
        assertThat(c.refusals()).hasSize(3);
    }
}
