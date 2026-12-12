package io.mrkuhne.mezo.feature.atlas.vision.controller;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasImportProposal;
import io.mrkuhne.mezo.api.dto.AtlasImportResult;
import io.mrkuhne.mezo.api.dto.AtlasMovementAnalysis;
import jakarta.validation.Validation;
import jakarta.validation.Validator;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.DeserializationFeature;
import tools.jackson.databind.json.JsonMapper;

/** Every vision fixture deserialises strictly into the generated DTO and passes bean validation. */
class AtlasVisionFixturesTest {

    private static final Path DIR = Path.of("../api/fixtures/atlas/vision");
    private static final JsonMapper STRICT = JsonMapper.builder().enable(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES).build();
    private static final Validator VALIDATOR = Validation.buildDefaultValidatorFactory().getValidator();

    private static <T> T load(String name, Class<T> type) throws IOException {
        T value = STRICT.readValue(Files.readString(DIR.resolve(name)), type);
        assertThat(VALIDATOR.validate(value)).as(name).isEmpty();
        return value;
    }

    @Test
    void testFixtures_shouldMatchTheProposalContract() throws IOException {
        for (String name : List.of("weight-table-csv-proposal.json", "scale-app-screenshot-proposal.json", "mixed-units-proposal.json",
            "duplicate-source-proposal.json", "lab-report-preview-only.json")) {
            AtlasImportProposal p = load(name, AtlasImportProposal.class);
            assertThat(p.getSchemaVersion()).as(name).isEqualTo(1);
            assertThat(p.getFields()).as(name).isNotEmpty();
        }
        assertThat(load("scale-app-screenshot-proposal.json", AtlasImportProposal.class).getFields())
            .filteredOn(f -> f.getNeedsReview()).hasSize(1);
        assertThat(load("lab-report-preview-only.json", AtlasImportProposal.class).getImportable()).isFalse();
        assertThat(load("duplicate-source-proposal.json", AtlasImportProposal.class).getFields()).allMatch(f -> !f.getInclude());
    }

    @Test
    void testFixtures_shouldMatchTheResultContract() throws IOException {
        assertThat(load("confirmed.json", AtlasImportResult.class).getOutcomes()).extracting(o -> o.getOutcome())
            .containsExactly("written", "written", "skipped");
        assertThat(load("undone-partially.json", AtlasImportResult.class).getOutcomes()).extracting(o -> o.getOutcome())
            .contains("removed", "kept_changed");
    }

    @Test
    void testFixtures_shouldMatchTheMovementContract() throws IOException {
        AtlasMovementAnalysis supported = load("movement-supported.json", AtlasMovementAnalysis.class);
        AtlasMovementAnalysis unsupported = load("movement-unsupported.json", AtlasMovementAnalysis.class);
        assertThat(supported.getSupported()).isTrue();
        assertThat(unsupported.getSupported()).isFalse();
        assertThat(unsupported.getUnsupportedReasons()).isNotEmpty();
    }
}
