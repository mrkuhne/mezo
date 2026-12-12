package io.mrkuhne.mezo.feature.atlas.vision.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasImportProposal;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasComposition;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasBlockComposer;
import io.mrkuhne.mezo.feature.atlas.vision.entity.ImportProposalEntity;
import io.mrkuhne.mezo.feature.atlas.vision.support.ImportProposalPopulator;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;

/** The {@code import_preview} block request: a data table of the fields plus a source list. */
@ActiveProfiles("companion-fake")
@Import(ImportProposalPopulator.class)
class AtlasImportPreviewResolverIT extends AbstractIntegrationTest {

    @Autowired private AtlasBlockComposer composer;
    @Autowired private ImportProposalPopulator proposals;
    @Autowired private UserPopulator users;

    @Test
    void testCompose_shouldBuildADataTableAndASourceList_forTheOwnersProposal() {
        UUID owner = users.createUser("vision-a@test.local").getId();
        ImportProposalEntity p = proposals.createDraftWeight(owner, LocalDate.of(2026, 12, 1), 80.4, Instant.parse("2099-01-01T00:00:00Z"));

        AtlasComposition composition = composer.compose(owner, List.of(
            new AtlasBlockRequest("import_preview", Map.of("id", p.getId().toString())),
            new AtlasBlockRequest("import_preview_sources", Map.of("id", p.getId().toString()))));

        assertThat(composition.refusals()).isEmpty();
        assertThat(composition.response().getBlocks()).extracting(b -> b.getType()).containsExactly("data_table", "source_list");
        assertThat(composition.response().getBlocks().get(0).getFallbackText()).contains("Weight");
        assertThat(composition.response().getEvidence()).extracting(e -> e.getKind()).contains("import");
        assertThat(composition.response().getBlocks().get(0).getEvidenceRefs()).isNotEmpty();
    }

    @Test
    void testCompose_shouldRefuse_forAnotherOwnersProposalOrAMissingId() {
        UUID owner = users.createUser("vision-a@test.local").getId();
        UUID other = users.createUser("vision-b@test.local").getId();
        ImportProposalEntity p = proposals.createDraftWeight(owner, LocalDate.of(2026, 12, 1), 80.4, Instant.parse("2099-01-01T00:00:00Z"));

        AtlasComposition composition = composer.compose(other, List.of(
            new AtlasBlockRequest("import_preview", Map.of("id", p.getId().toString())),
            new AtlasBlockRequest("import_preview", Map.of())));

        assertThat(composition.response().getBlocks()).isEmpty();
        assertThat(composition.refusals()).hasSize(2);
    }
}
