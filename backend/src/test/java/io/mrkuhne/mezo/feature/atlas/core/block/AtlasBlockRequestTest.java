package io.mrkuhne.mezo.feature.atlas.core.block;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.LocalDate;
import java.util.Arrays;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class AtlasBlockRequestTest {

    private static AtlasBlockRequest of(String key, Object value) {
        Map<String, Object> params = new HashMap<>();
        params.put(key, value);
        return new AtlasBlockRequest("metric", params);
    }

    @Test
    void testText_shouldReadStringsAndScalars_andIgnoreTheRest() {
        assertThat(of("k", "  SLEEP  ").text("k")).contains("SLEEP");
        assertThat(of("k", 7).text("k")).contains("7");
        assertThat(of("k", "  ").text("k")).isEmpty();
        assertThat(of("k", List.of("a")).text("k")).isEmpty();
        assertThat(of("k", null).text("k")).isEmpty();
        assertThat(of("k", "x").text("missing")).isEmpty();
    }

    @Test
    void testInteger_shouldAcceptWholeNumbersAndNumericStrings() {
        assertThat(of("k", 14).integer("k")).hasValue(14);
        assertThat(of("k", 14.0).integer("k")).hasValue(14);
        assertThat(of("k", " 14 ").integer("k")).hasValue(14);
        assertThat(of("k", 14.5).integer("k")).isEmpty();
        assertThat(of("k", "abc").integer("k")).isEmpty();
        assertThat(of("k", 1e12).integer("k")).isEmpty();
        assertThat(of("k", true).integer("k")).isEmpty();
    }

    @Test
    void testDate_shouldParseIsoDates_andNeverThrow() {
        assertThat(of("k", "2026-12-12").date("k")).contains(LocalDate.of(2026, 12, 12));
        assertThat(of("k", LocalDate.of(2026, 1, 2)).date("k")).contains(LocalDate.of(2026, 1, 2));
        assertThat(of("k", "12/12/2026").date("k")).isEmpty();
        assertThat(of("k", 20261212).date("k")).isEmpty();
    }

    @Test
    void testUuid_shouldParseCanonicalStrings_andNeverThrow() {
        UUID id = UUID.randomUUID();
        assertThat(of("k", id.toString()).uuid("k")).contains(id);
        assertThat(of("k", id).uuid("k")).contains(id);
        assertThat(of("k", "nope").uuid("k")).isEmpty();
    }

    @Test
    void testTexts_shouldKeepNonBlankStrings_andWrapASingleString() {
        assertThat(of("k", Arrays.asList("a", " ", 3, null, "b")).texts("k")).containsExactly("a", "b");
        assertThat(of("k", "solo").texts("k")).containsExactly("solo");
        assertThat(of("k", 5).texts("k")).isEmpty();
        assertThat(of("k", "x").texts("missing")).isEmpty();
    }

    @Test
    void testFlag_shouldBeTrueOnlyForTrue() {
        assertThat(of("k", true).flag("k")).isTrue();
        assertThat(of("k", "TRUE").flag("k")).isTrue();
        assertThat(of("k", "yes").flag("k")).isFalse();
        assertThat(of("k", 1).flag("k")).isFalse();
        assertThat(of("k", false).flag("k")).isFalse();
    }

    @Test
    void testRecord_shouldTreatNullParamsAsEmpty() {
        AtlasBlockRequest request = new AtlasBlockRequest("metric", null);
        assertThat(request.params()).isEmpty();
        assertThat(request.text("x")).isEmpty();
    }
}
