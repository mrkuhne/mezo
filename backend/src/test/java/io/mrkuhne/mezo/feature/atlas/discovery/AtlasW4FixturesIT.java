package io.mrkuhne.mezo.feature.atlas.discovery;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.api.dto.AtlasDiscoveryDetail;
import io.mrkuhne.mezo.api.dto.AtlasExperimentDraft;
import io.mrkuhne.mezo.api.dto.AtlasExperimentResultView;
import io.mrkuhne.mezo.api.dto.AtlasResponse;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasBlockValidator;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import jakarta.validation.Validator;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import tools.jackson.databind.DeserializationFeature;
import tools.jackson.databind.json.JsonMapper;

/** Every W4 fixture deserialises strictly into the generated DTO and passes the block validator: a drifting fixture fails the build. */
class AtlasW4FixturesIT extends AbstractIntegrationTest {

    private static final Path ROOT = Path.of("..", "api", "fixtures", "atlas");
    private static final JsonMapper STRICT = JsonMapper.builder().enable(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES).build();
    private static final List<String> CAUSAL = List.of("okozza", "okozó", "emiatt", "causes", "caused by", "because of", "leads to");

    @Autowired private AtlasBlockValidator blockValidator;
    @Autowired private Validator validator;

    private <T> T read(String file, Class<T> type) throws Exception {
        T value = STRICT.readValue(Files.readString(ROOT.resolve(file)), type);
        assertThat(validator.validate(value)).as(file).isEmpty();
        return value;
    }

    private void assertBlocksValid(String file, List<AtlasBlock> blocks) {
        assertThat(blocks).as(file).isNotEmpty();
        for (AtlasBlock block : blocks) {
            assertThat(blockValidator.violations(block)).as(file + " / " + block.getId()).isEmpty();
        }
    }

    @Test
    void testDiscoveryFixtures_shouldMatchTheContractAndStayAssociative() throws Exception {
        for (String name : List.of("sleep-vs-next-day-energy", "exploratory-weak", "confounded-by-load")) {
            String file = "discovery/" + name + ".json";
            AtlasDiscoveryDetail detail = read(file, AtlasDiscoveryDetail.class);

            assertBlocksValid(file, detail.getView().getBlocks());
            assertThat(detail.getDiscovery().getStatement()).as(file).containsIgnoringCase("együtt jár").doesNotContain(CAUSAL.toArray(String[]::new));
            assertThat(detail.getDiscovery().getAlternativeExplanations()).as(file).isNotEmpty();
            assertThat(detail.getView().getBlocks()).extracting(AtlasBlock::getType).containsExactly("insight", "evidence", "time_series");
        }
        assertThat(read("discovery/exploratory-weak.json", AtlasDiscoveryDetail.class).getDiscovery().getSignificance().getSurvivesCorrection()).isFalse();
        assertThat(read("discovery/confounded-by-load.json", AtlasDiscoveryDetail.class).getDiscovery().getConfounders())
            .anySatisfy(c -> assertThat(c.getWeakens()).isTrue());
        assertThat(read("discovery/sleep-vs-next-day-energy.json", AtlasDiscoveryDetail.class).getDiscovery().getLagDays()).isEqualTo(1);
    }

    @Test
    void testExperimentDraftFixtures_shouldMatchTheContract() throws Exception {
        assertThat(read("experiment/draft-valid.json", AtlasExperimentDraft.class).getSafety().getAllowed()).isTrue();
        AtlasExperimentDraft refused = read("experiment/draft-refused-unsafe.json", AtlasExperimentDraft.class);
        assertThat(refused.getSafety().getAllowed()).isFalse();
        assertThat(refused.getSafety().getReasons()).isNotEmpty();
        assertThat(refused.getSafety().getSafeAlternative()).isNotBlank();
    }

    @Test
    void testExperimentResultFixtures_shouldMatchTheContractAndCarryTheirVerdict() throws Exception {
        String[][] cases = {{"result-supported", "supported"}, {"result-insufficient-data", "insufficient_data"},
            {"result-not-followed", "not_followed"}, {"result-outliers", "inconclusive"}, {"result-aborted", "aborted"}};
        for (String[] c : cases) {
            String file = "experiment/" + c[0] + ".json";
            AtlasExperimentResultView view = read(file, AtlasExperimentResultView.class);

            assertThat(view.getVerdict()).as(file).isEqualTo(c[1]);
            assertThat(view.getResult().getVerdict()).as(file).isEqualTo(c[1]);
            assertBlocksValid(file, view.getView().getBlocks());
        }
        assertThat(read("experiment/result-outliers.json", AtlasExperimentResultView.class).getDataQuality().getReasons()).contains("outliers");
        assertThat(read("experiment/result-not-followed.json", AtlasExperimentResultView.class).getDataQuality().getReasons()).contains("not_followed");
    }

    @Test
    void testExperimentResultView_shouldBeAValidAtlasResponse() throws Exception {
        AtlasResponse response = read("view/experiment-result.json", AtlasResponse.class);

        assertBlocksValid("view/experiment-result.json", response.getBlocks());
        assertThat(response.getBlocks()).extracting(AtlasBlock::getType).containsExactly("experiment_result");
    }
}
