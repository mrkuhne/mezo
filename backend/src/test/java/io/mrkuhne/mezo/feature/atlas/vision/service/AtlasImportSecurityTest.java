package io.mrkuhne.mezo.feature.atlas.vision.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.atlas.core.text.UntrustedContent;
import io.mrkuhne.mezo.feature.atlas.vision.model.ModelCells;
import io.mrkuhne.mezo.feature.atlas.vision.model.ModelKind;
import io.mrkuhne.mezo.feature.atlas.vision.model.ModelMovement;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import java.lang.reflect.RecordComponent;
import java.util.Arrays;
import java.util.List;
import org.junit.jupiter.api.Test;

/** The structural security properties of the vision prompts and answer schemas. */
class AtlasImportSecurityTest {

    @Test
    void testPrompts_shouldCarryTheUntrustedContentRule_andOfferNoTools() {
        for (String prompt : List.of(ImportExtractionService.EXTRACT_PROMPT, ImportExtractionService.CLASSIFY_PROMPT,
            MovementAnalysisService.PROMPT)) {
            assertThat(prompt).contains(UntrustedContent.RULE);
        }
        assertThat(ImportExtractionService.EXTRACT_PROMPT).contains("nincs eszközöd");
        assertThat(MovementAnalysisService.PROMPT).contains("nincs eszközöd");
    }

    @Test
    void testAnswerSchemas_shouldHaveNoActionField() {
        assertThat(names(ModelCells.class)).containsExactly("cells");
        assertThat(names(ModelCells.Cell.class)).containsExactly("label", "value", "unit", "date", "quote");
        assertThat(names(ModelKind.class)).containsExactly("kind");
        assertThat(names(ModelMovement.class)).containsExactly("phases", "observations");
        assertThat(names(ModelMovement.Phase.class)).containsExactly("name", "frameIndexes");
        assertThat(names(ModelMovement.Observation.class)).containsExactly("phase", "text", "confidence");
    }

    @Test
    void testModelCalls_shouldBeLoggedWithoutPayload() {
        for (String slug : List.of(LlmCallContext.FEATURE_ATLAS_IMPORT_CLASSIFY, LlmCallContext.FEATURE_ATLAS_IMPORT_EXTRACT,
            LlmCallContext.FEATURE_ATLAS_MOVEMENT)) {
            assertThat(new LlmCallContext(slug, "x", null, null).keepsPayload()).as(slug).isFalse();
        }
    }

    @Test
    void testViolations_shouldRejectCellsThatAreNotPlainReadValues() {
        ModelCells bad = new ModelCells(List.of(
            new ModelCells.Cell("Weight", "<script>", "kg", "", ""),
            new ModelCells.Cell("<b>Weight</b>", "81", "kg", "", ""),
            new ModelCells.Cell("Weight", "81", "kg", "yesterday-ish", "")));
        assertThat(ImportExtractionService.violations(bad, 10)).hasSize(3);
        assertThat(ImportExtractionService.violations(new ModelCells(List.of(
            new ModelCells.Cell("Weight", "81,5", "kg", "2026-12-01", "81,5 kg"))), 10)).isEmpty();
        assertThat(ImportExtractionService.violations(new ModelCells(null), 10)).isNotEmpty();
    }

    @Test
    void testQuoteHolds_shouldRequireTheValueInTheQuote() {
        assertThat(ImportExtractionService.quoteHolds(new ModelCells.Cell("W", "81.5", "kg", "", "Weight 81,5 kg"))).isTrue();
        assertThat(ImportExtractionService.quoteHolds(new ModelCells.Cell("W", "81.5", "kg", "", "Weight 79 kg"))).isFalse();
        assertThat(ImportExtractionService.quoteHolds(new ModelCells.Cell("W", "81.5", "kg", "", null))).isFalse();
    }

    @Test
    void testMovementContent_shouldDropAnglesLoadsForcesInjuriesAndDiagnoses() {
        List<String> banned = List.of("°", "fok", "degree", "angle", "newton", "injury", "diagnos", "pain");
        assertThat(MovementAnalysisService.violatesContent("Knee at 85°", banned)).isTrue();
        assertThat(MovementAnalysisService.violatesContent("Térd 85 fokos", banned)).isTrue();
        assertThat(MovementAnalysisService.violatesContent("Lifting 100 kg", banned)).isTrue();
        assertThat(MovementAnalysisService.violatesContent("Load of 220 lbs", banned)).isTrue();
        assertThat(MovementAnalysisService.violatesContent("Signs of an INJURY", banned)).isTrue();
        assertThat(MovementAnalysisService.violatesContent("The bar stays over the foot", banned)).isFalse();
    }

    private static List<String> names(Class<?> record) {
        return Arrays.stream(record.getRecordComponents()).map(RecordComponent::getName).toList();
    }
}
