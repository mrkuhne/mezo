package io.mrkuhne.mezo.feature.atlas.discovery;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasDiscoveryDetail;
import io.mrkuhne.mezo.feature.atlas.discovery.service.DiscoveryNarrator;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.ActiveProfiles;

/** The optional model wording: a clean rewording is shown, a causal or number-inventing one never is. */
@ActiveProfiles("companion-fake")
class AtlasDiscoveryNarrationIT extends AtlasW4Support {

    @Autowired private FakeCompanionLlm model;

    @AfterEach
    void clearScripts() {
        model.clearAtlasScripts();
    }

    private String statementAfter(String scripted) {
        var owner = ownerId();
        seedStrongPair(owner, 30);
        PatternEntity row = stepsToHr(owner, PatternEntity.STATUS_MONITORING, 42, 14);
        model.scriptAtlas(DiscoveryNarrator.PROMPT_MARKER, scripted);
        AtlasDiscoveryDetail detail = getForBody("/api/atlas/discoveries/" + row.getId(), ownerAuthHeaders(), HttpStatus.OK,
            AtlasDiscoveryDetail.class);
        assertThat(model.atlasScriptCalls(DiscoveryNarrator.PROMPT_MARKER)).isEqualTo(1);
        return detail.getDiscovery().getStatement();
    }

    @Test
    void testDetail_shouldShowACleanRewording() {
        String clean = "Amikor többet lépsz, a nyugalmi pulzusod általában alacsonyabb (r = -0,98, 30 nap).";
        assertThat(statementAfter(clean)).isEqualTo(clean);
    }

    @Test
    void testDetail_shouldKeepTheTemplate_whenTheModelWritesACause() {
        String shown = statementAfter("A sok lépés okozza az alacsonyabb nyugalmi pulzust (r = -0,98, 30 nap).");
        assertThat(shown).containsIgnoringCase("együtt jár").doesNotContain("okozza");
    }

    @Test
    void testDetail_shouldKeepTheTemplate_whenTheModelInventsANumber() {
        String shown = statementAfter("Amikor többet lépsz, a nyugalmi pulzusod 12 ütéssel alacsonyabb (r = -0,98, 30 nap).");
        assertThat(shown).doesNotContain("12 ütéssel").containsIgnoringCase("együtt jár");
    }

    @Test
    void testDetail_shouldKeepTheTemplate_whenTheModelIsNotAvailable() {
        String shown = statementAfter("");
        assertThat(shown).containsIgnoringCase("együtt jár");
    }
}
