package io.mrkuhne.mezo.feature.atlas.core;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasMetricPayload;
import io.mrkuhne.mezo.api.dto.AtlasSeries;
import io.mrkuhne.mezo.api.dto.AtlasSeriesPoint;
import io.mrkuhne.mezo.api.dto.AtlasTimeSeriesPayload;
import io.mrkuhne.mezo.api.dto.AtlasValue;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlocks;
import io.mrkuhne.mezo.feature.atlas.core.block.StandardBlockPayloads;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.DeserializationFeature;
import tools.jackson.databind.json.JsonMapper;

class AtlasBlocksTest {

    private static final JsonMapper STRICT = JsonMapper.builder()
        .enable(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES)
        .build();

    @Test
    void payloadMap_shouldLeaveOutAbsentValues_whenThePayloadHasNullFields() {
        AtlasMetricPayload payload = new AtlasMetricPayload()
            .metric("SLEEP_HOURS")
            .label("Alvás")
            .value(new AtlasValue().formatted("7 ó 12 p").value(new BigDecimal("7.2")).unit("h"));

        Map<String, Object> map = AtlasBlocks.payloadMap(payload);

        assertThat(map).containsOnlyKeys("metric", "label", "value");
        assertThat(asMap(map.get("value"))).containsOnlyKeys("value", "unit", "formatted");
    }

    @Test
    void payloadMap_shouldWriteDaysAsIsoText_andKeepGapsVisible_whenASeriesHasADayWithoutData() {
        AtlasTimeSeriesPayload payload = new AtlasTimeSeriesPayload()
            .from(LocalDate.of(2026, 3, 1))
            .to(LocalDate.of(2026, 3, 2))
            .series(List.of(new AtlasSeries().metric("SLEEP_HOURS").label("Alvás").points(List.of(
                new AtlasSeriesPoint().date(LocalDate.of(2026, 3, 1)).value(new BigDecimal("6.5")),
                new AtlasSeriesPoint().date(LocalDate.of(2026, 3, 2))))));

        Map<String, Object> map = AtlasBlocks.payloadMap(payload);

        assertThat(map.get("from")).isEqualTo("2026-03-01");
        List<?> series = (List<?>) map.get("series");
        List<?> points = (List<?>) asMap(series.getFirst()).get("points");
        assertThat(points).hasSize(2);
        assertThat(asMap(points.get(1))).containsOnlyKeys("date");
    }

    @Test
    void payloadMap_shouldConvertBackStrictly_whenItWasBuiltFromTheGeneratedClass() {
        AtlasMetricPayload payload = new AtlasMetricPayload()
            .metric("WEIGHT_KG")
            .label("Testsúly")
            .value(new AtlasValue().formatted("82,4 kg").value(new BigDecimal("82.4")).unit("kg"))
            .from(LocalDate.of(2026, 3, 1))
            .to(LocalDate.of(2026, 3, 14))
            .sampleSize(12);

        AtlasMetricPayload back = STRICT.convertValue(AtlasBlocks.payloadMap(payload), AtlasMetricPayload.class);

        assertThat(back).isEqualTo(payload);
    }

    @Test
    void of_shouldCarryDistinctEvidenceIdsAndNoId_whenEvidenceRepeats() {
        AtlasEvidenceRef ref = new AtlasEvidenceRef().id("metric:SLEEP_HOURS:2026-03-01..2026-03-14");

        AtlasBlock block = AtlasBlocks.of(StandardBlockPayloads.METRIC, " ", "Alvás: 7 ó 12 p",
            new AtlasMetricPayload().metric("SLEEP_HOURS").label("Alvás").value(new AtlasValue().formatted("7 ó 12 p")),
            List.of(ref, ref), null);

        assertThat(block.getId()).isNull();
        assertThat(block.getTitle()).isNull();
        assertThat(block.getType()).isEqualTo("metric");
        assertThat(block.getEvidenceRefs()).containsExactly("metric:SLEEP_HOURS:2026-03-01..2026-03-14");
        assertThat(AtlasBlocks.withId("sleep", block).getId()).isEqualTo("sleep");
    }

    @Test
    void payloadTypes_shouldDeclareEveryBlockTypeOfTheContract() {
        assertThat(new StandardBlockPayloads().payloadTypes()).hasSize(19)
            .containsKeys("metric", "metric_group", "time_series", "comparison", "distribution", "timeline",
                "daily_summary", "insight", "evidence", "recommendation", "experiment_result", "routine_progress",
                "workout_summary", "action_preview", "confirmation", "question", "choice", "data_table",
                "source_list");
    }

    @SuppressWarnings("unchecked")
    private static Map<String, Object> asMap(Object value) {
        assertThat(value).isInstanceOf(Map.class);
        return (Map<String, Object>) value;
    }
}
