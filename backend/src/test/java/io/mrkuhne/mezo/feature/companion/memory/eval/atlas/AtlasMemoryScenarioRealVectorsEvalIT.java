package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import static org.assertj.core.api.Assertions.assertThat;

import com.fasterxml.jackson.databind.ObjectMapper;
import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.companion.llm.FakeEmbeddingAdapter;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Set;
import org.junit.jupiter.api.AfterEach;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 4.5 (mezo-r36n9.485.22): the row {@code real-vectors} — {@code phase-4} replayed with the vectors the production
 * embedder gave the suite's texts, on the thresholds production runs today. Its only purpose is the comparison with
 * {@code real-vectors-tuned}; a metric here may be worse than on {@code phase-4}, whose similarity is made up.
 */
@Import(AtlasMemoryScenarioRealVectorsEvalIT.RecordedConfiguration.class)
@TestPropertySource(properties = {
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.supersede-on-correction=true",
    "mezo.companion.atlas.forget-v2=true",
    "mezo.companion.atlas.trust-fence=true",
    "mezo.companion.atlas.user-only-evidence=true",
    "mezo.companion.atlas.tool-parity=true",
    "mezo.companion.atlas.structured-extraction=true",
    "mezo.companion.atlas.decision-engine=true",
    "mezo.companion.atlas.durable-jobs=true",
    "mezo.companion.atlas.auto-learn=true",
    "mezo.companion.atlas.explicit-remember=true",
    "mezo.companion.atlas.user-model=true",
    "mezo.companion.atlas.background-synthesis=true",
    "mezo.companion.atlas.change-history=true",
    "mezo.companion.atlas.context-budget=true",
    "mezo.companion.atlas.query-intent=true",
    "mezo.companion.atlas.sensitivity-gate=true",
    "mezo.companion.atlas.fast-recall=true"
})
class AtlasMemoryScenarioRealVectorsEvalIT extends AtlasMemoryScenarioEvalIT {

    @Autowired private AtlasRecordedEmbedding recorded;

    @Override
    protected String switchSet() {
        return "real-vectors";
    }

    @Override
    protected AtlasMemoryProperties expectedSwitches() {
        return switches(0.88, 0.80, 0.65, false);
    }

    static AtlasMemoryProperties switches(double forgetVeto, double ambiguous, double vetoNear, boolean guard) {
        return new AtlasMemoryProperties(true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, forgetVeto, 0.93, ambiguous, vetoNear, guard, AtlasMemoryProperties.UserModelBudget.DEFAULTS, AtlasMemoryProperties.SynthesisBudget.DEFAULTS,
                AtlasMemoryProperties.HistoryBudget.DEFAULTS, AtlasMemoryProperties.ContextLimits.DEFAULTS);
    }

    @AfterEach
    void everyTextHasARecordedVector() throws IOException {
        Set<String> missing = recorded.missing();
        Path file = AtlasVectorRecorderIT.missingFile(switchSet());
        Files.createDirectories(file.getParent());
        new ObjectMapper().writeValue(file.toFile(), missing);
        assertThat(missing).as("texts without a recorded vector — run AtlasVectorRecorderIT (needs OPENAI_API_KEY)")
                .isEmpty();
    }

    @TestConfiguration
    static class RecordedConfiguration extends AtlasMemoryScenarioEvalIT.Configuration {

        @Override
        @Bean
        @Primary
        EmbeddingPort atlasParaphraseEmbedding(AtlasScriptBook book, FakeEmbeddingAdapter fake) {
            return new AtlasRecordedEmbedding(fake);
        }
    }
}
