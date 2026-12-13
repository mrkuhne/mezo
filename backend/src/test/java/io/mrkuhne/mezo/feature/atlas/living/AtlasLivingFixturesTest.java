package io.mrkuhne.mezo.feature.atlas.living;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasDashboardDecision;
import io.mrkuhne.mezo.api.dto.AtlasLivingState;
import jakarta.validation.Validation;
import jakarta.validation.Validator;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Set;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import tools.jackson.databind.DeserializationFeature;
import tools.jackson.databind.json.JsonMapper;

/**
 * The fixtures the client mocks against (api/fixtures/atlas/living/) must match the contract: each file is read strictly
 * (an unknown field fails) into the generated DTO and passes the DTO's own validation.
 */
class AtlasLivingFixturesTest {

    private static final Path DIR = Path.of("..", "api", "fixtures", "atlas", "living");
    private static final JsonMapper STRICT = JsonMapper.builder().enable(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES).build();
    private static final Validator VALIDATOR = Validation.buildDefaultValidatorFactory().getValidator();
    private static final Set<String> MODULES = Set.of("problem", "message", "learning", "day", "habits", "routine", "experts", "timeline");

    @ParameterizedTest
    @ValueSource(strings = {"morning-recovered.json", "pre-workout.json", "rest-day-evening.json", "recovery-mode.json",
        "data-missing-low-confidence.json"})
    void testLivingFixture_shouldMatchTheContract(String file) throws IOException {
        AtlasLivingState state = STRICT.readValue(Files.readString(DIR.resolve(file)), AtlasLivingState.class);

        assertThat(VALIDATOR.validate(state)).isEmpty();
        assertThat(state.getSchemaVersion()).isEqualTo(1);
        assertThat(state.getValidUntil()).isAfter(state.getUpdatedAt());
        assertThat(state.getProgress().getShare().doubleValue()).isBetween(0.0, 1.0);
    }

    @ParameterizedTest
    @ValueSource(strings = {"default.json", "workout-soon.json", "new-discovery.json", "rest-day.json", "past-day.json",
        "personalisation-off.json"})
    void testDashboardFixture_shouldMatchTheContract(String file) throws IOException {
        AtlasDashboardDecision d = STRICT.readValue(Files.readString(DIR.resolve(file)), AtlasDashboardDecision.class);

        assertThat(VALIDATOR.validate(d)).isEmpty();
        assertThat(d.getModules()).hasSize(8);
        assertThat(d.getSectionOrder()).isSubsetOf(MODULES).doesNotHaveDuplicates();
        assertThat(d.getModules()).filteredOn(m -> m.getCore()).allMatch(m -> m.getVisible());
        assertThat(d.getHighlightedModules()).hasSizeLessThanOrEqualTo(2);
        assertThat(d.getRationale()).isNotEmpty();
        assertThat(d.getExpiresAt()).isAfter(d.getComputedAt());
        List<String> hiddenIds = d.getModules().stream().filter(m -> !m.getVisible()).map(m -> m.getId()).toList();
        hiddenIds.forEach(id -> assertThat(d.getSectionOrder()).doesNotContain(id));
    }
}
