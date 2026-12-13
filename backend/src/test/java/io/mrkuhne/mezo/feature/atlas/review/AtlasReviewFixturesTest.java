package io.mrkuhne.mezo.feature.atlas.review;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasInteraction;
import io.mrkuhne.mezo.api.dto.AtlasReviewStoryboard;
import jakarta.validation.Validation;
import jakarta.validation.Validator;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Set;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import tools.jackson.databind.DeserializationFeature;
import tools.jackson.databind.json.JsonMapper;

/** The mock fixtures under api/fixtures/atlas deserialise strictly into the generated types and satisfy their constraints. */
class AtlasReviewFixturesTest {

    private static final Path ROOT = Path.of("..", "api", "fixtures", "atlas");
    private static final JsonMapper MAPPER = JsonMapper.builder().enable(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES).build();
    private static final Validator VALIDATOR = Validation.buildDefaultValidatorFactory().getValidator();
    private static final Set<String> SCENE_KINDS = Set.of("opening_summary", "key_metrics", "significant_events", "milestones",
        "trend_comparison", "discoveries", "experiment_results", "routine_development", "reflection", "upcoming_focus", "next_actions");

    @ParameterizedTest
    @ValueSource(strings = {"week-training-heavy", "week-rest-and-recovery", "week-sparse-data", "month", "year", "custom-range"})
    void testReviewFixture_shouldDeserialiseStrictlyAndFollowTheContract(String name) throws IOException {
        AtlasReviewStoryboard s = MAPPER.readValue(Files.readString(ROOT.resolve("review").resolve(name + ".json")), AtlasReviewStoryboard.class);

        assertThat(VALIDATOR.validate(s)).isEmpty();
        assertThat(s.getSchemaVersion()).isEqualTo(1);
        assertThat(s.getScenes()).isNotEmpty();
        assertThat(s.getScenes().stream().map(x -> x.getKind()).toList()).isSubsetOf(SCENE_KINDS);
        assertThat(s.getScenes().getFirst().getKind()).isEqualTo("opening_summary");
        assertThat(s.getScenes().getLast().getKind()).isEqualTo("next_actions");
        assertThat(s.getScenes()).allSatisfy(x -> {
            assertThat(x.getNarrative()).isNotBlank();
            assertThat(x.getBlocks()).isNotEmpty();
            assertThat(x.getBlocks()).allSatisfy(b -> assertThat(b.getFallbackText()).isNotBlank());
        });
        assertThat(Files.readString(ROOT.resolve("review").resolve(name + ".json"))).doesNotContain("Mezo");
    }

    @ParameterizedTest
    @ValueSource(strings = {"chart-to-analysis", "discovery-to-chat", "workout-finished-celebrate", "review-scene-explain"})
    void testInteractionFixture_shouldDeserialiseStrictlyAndFollowTheContract(String name) throws IOException {
        AtlasInteraction i = MAPPER.readValue(Files.readString(ROOT.resolve("interaction").resolve(name + ".json")), AtlasInteraction.class);

        assertThat(VALIDATOR.validate(i)).isEmpty();
        assertThat(i.getInteractionId()).isNotNull();
        assertThat(i.getOpener().getSuggestedMessage()).isNotBlank();
        assertThat(i.getDestination().getKind()).isIn(List.of("chat", "view", "review", "experiment", "discovery", "twin_node"));
        assertThat(i.getContextRefs()).isNotEmpty();
    }

    @Test
    void testFixtures_shouldNotBeEmptyDirectories() throws IOException {
        try (var files = Files.list(ROOT.resolve("review"))) {
            assertThat(files.count()).isEqualTo(6);
        }
        try (var files = Files.list(ROOT.resolve("interaction"))) {
            assertThat(files.count()).isEqualTo(4);
        }
    }
}
