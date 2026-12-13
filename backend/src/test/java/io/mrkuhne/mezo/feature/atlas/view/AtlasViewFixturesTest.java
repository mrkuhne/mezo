package io.mrkuhne.mezo.feature.atlas.view;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasResponse;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasBlockValidator;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import tools.jackson.databind.DeserializationFeature;
import tools.jackson.databind.json.JsonMapper;

/** Every AtlasResponse fixture under api/fixtures/atlas/ must parse strictly and pass the block validator. */
class AtlasViewFixturesTest extends AbstractIntegrationTest {

    private static final JsonMapper STRICT = JsonMapper.builder().enable(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES).build();
    private static final List<String> VIEW_FIXTURES = List.of("sleep-trend-comparison", "load-vs-recovery", "two-training-weeks",
        "daily-summary", "habit-progress", "action-approval", "uncertain-incomplete");

    @Autowired private AtlasBlockValidator validator;

    private static Path root() {
        Path p = Path.of("").toAbsolutePath();
        return p.endsWith("backend") ? p.getParent().resolve("api/fixtures/atlas") : p.resolve("api/fixtures/atlas");
    }

    @Test
    void testFixtures_shouldAllExist() {
        Path dir = root().resolve("view");
        assertThat(VIEW_FIXTURES).allSatisfy(name -> assertThat(dir.resolve(name + ".json")).exists());
    }

    @Test
    void testFixtures_shouldParseStrictly_andPassTheValidator() throws IOException {
        List<Path> files;
        try (Stream<Path> walk = Files.walk(root())) {
            files = walk.filter(f -> f.toString().endsWith(".json")).toList();
        }
        assertThat(files).hasSizeGreaterThanOrEqualTo(VIEW_FIXTURES.size());
        for (Path file : files) {
            String json = Files.readString(file);
            // only typed answers at the TOP level: other contracts (a review storyboard, an interaction) nest blocks too
            var top = STRICT.readTree(json);
            if (!top.isObject() || !top.has("responseId") || !top.has("blocks")) {
                continue;
            }
            AtlasResponse response = STRICT.readValue(json, AtlasResponse.class);
            assertThat(response.getBlocks()).as(file.toString()).isNotEmpty().hasSizeLessThanOrEqualTo(12);
            assertThat(response.getBlocks().stream().map(b -> b.getId()).distinct().count()).as(file + " ids")
                .isEqualTo(response.getBlocks().size());
            response.getBlocks().forEach(b -> assertThat(validator.violations(b)).as(file + " " + b.getId()).isEmpty());
        }
    }
}
