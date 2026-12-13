package io.mrkuhne.mezo.feature.atlas.core.evidence;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class EvidenceRefsTest {

    private static final LocalDate FROM = LocalDate.of(2026, 11, 29);
    private static final LocalDate TO = LocalDate.of(2026, 12, 12);
    private static final UUID ID = UUID.fromString("0b9a5c36-6a41-4c6a-9d3f-3f4d1d6f5a10");

    @Test
    void testMetric_shouldBuildTheDocumentedId() {
        AtlasEvidenceRef ref = EvidenceRefs.metric(MetricKey.SLEEP_DURATION_H, FROM, TO, "Alváshossz");
        assertThat(ref.getId()).isEqualTo("metric:SLEEP_DURATION_H:2026-11-29..2026-12-12");
        assertThat(ref.getKind()).isEqualTo("metric_series");
        assertThat(ref.getMetric()).isEqualTo("SLEEP_DURATION_H");
        assertThat(ref.getFrom()).isEqualTo(FROM);
        assertThat(ref.getTo()).isEqualTo(TO);
    }

    @Test
    void testBuilders_shouldBuildTheDocumentedShapes() {
        assertThat(EvidenceRefs.measurement("weight", ID, "x").getId()).isEqualTo("measurement:weight:" + ID);
        assertThat(EvidenceRefs.pattern(ID, "x").getId()).isEqualTo("pattern:" + ID);
        assertThat(EvidenceRefs.experiment(ID, "x").getId()).isEqualTo("experiment:" + ID);
        assertThat(EvidenceRefs.memory(ID, "x").getId()).isEqualTo("memory:" + ID);
        assertThat(EvidenceRefs.fact(ID, "x").getId()).isEqualTo("fact:" + ID);
        assertThat(EvidenceRefs.person(ID, "x").getId()).isEqualTo("person:" + ID);
        assertThat(EvidenceRefs.review("week", FROM, TO, "x").getId()).isEqualTo("review:week:2026-11-29..2026-12-12");
        assertThat(EvidenceRefs.action(ID, "x").getId()).isEqualTo("action:" + ID);
        assertThat(EvidenceRefs.importRef(ID, "x").getId()).isEqualTo("import:" + ID);
        assertThat(EvidenceRefs.event(ID, "x").getId()).isEqualTo("event:" + ID);
        assertThat(EvidenceRefs.importRef(ID, "x").getKind()).isEqualTo("import");
        assertThat(EvidenceRefs.pattern(ID, "x").getEntityId()).isEqualTo(ID);
    }

    @Test
    void testLabel_shouldBeCutToTwoHundredCharacters() {
        assertThat(EvidenceRefs.pattern(ID, "a".repeat(500)).getLabel()).hasSize(200);
        assertThat(EvidenceRefs.pattern(ID, null).getLabel()).isEmpty();
    }

    @Test
    void testParse_shouldRoundTripEveryShape() {
        EvidenceRefs.Parsed metric = EvidenceRefs.parse(EvidenceRefs.metric(MetricKey.DAILY_KCAL, FROM, TO, "k").getId()).orElseThrow();
        assertThat(metric.kind()).isEqualTo("metric_series");
        assertThat(metric.metric()).isEqualTo("DAILY_KCAL");
        assertThat(metric.from()).isEqualTo(FROM);
        assertThat(metric.to()).isEqualTo(TO);

        EvidenceRefs.Parsed measurement = EvidenceRefs.parse("measurement:weight:" + ID).orElseThrow();
        assertThat(measurement.kind()).isEqualTo("measurement");
        assertThat(measurement.metric()).isEqualTo("weight");
        assertThat(measurement.entityId()).isEqualTo(ID);

        EvidenceRefs.Parsed review = EvidenceRefs.parse("review:week:2026-11-29..2026-12-12").orElseThrow();
        assertThat(review.kind()).isEqualTo("review");
        assertThat(review.metric()).isEqualTo("week");
        assertThat(review.to()).isEqualTo(TO);

        for (String kind : new String[] {"pattern", "experiment", "memory", "fact", "person", "action", "import", "event"}) {
            EvidenceRefs.Parsed plain = EvidenceRefs.parse(kind + ":" + ID).orElseThrow();
            assertThat(plain.kind()).isEqualTo(kind);
            assertThat(plain.entityId()).isEqualTo(ID);
        }
    }

    @Test
    void testParse_shouldBeEmpty_whenShapeUnknownOrMalformed() {
        assertThat(EvidenceRefs.parse(null)).isEmpty();
        assertThat(EvidenceRefs.parse("")).isEmpty();
        assertThat(EvidenceRefs.parse("something:else")).isEmpty();
        assertThat(EvidenceRefs.parse("pattern:not-a-uuid")).isEmpty();
        assertThat(EvidenceRefs.parse("metric:SLEEP_DURATION_H:2026-13-45..2026-12-12")).isEmpty();
        assertThat(EvidenceRefs.parse("metric:sleep:2026-11-29..2026-12-12")).isEmpty();
    }

    @Test
    void testEvidenceBag_shouldKeepFirstUseOrderAndDropDuplicates() {
        EvidenceBag bag = new EvidenceBag();
        AtlasEvidenceRef first = EvidenceRefs.pattern(ID, "első");
        assertThat(bag.add(first)).isEqualTo("pattern:" + ID);
        bag.add(EvidenceRefs.fact(UUID.randomUUID(), "fact"));
        bag.add(EvidenceRefs.pattern(ID, "második"));
        assertThat(bag.all()).hasSize(2);
        assertThat(bag.all().getFirst().getLabel()).isEqualTo("első");
        assertThat(bag.contains("pattern:" + ID)).isTrue();
        assertThat(bag.contains("pattern:other")).isFalse();
        assertThat(bag.contains(null)).isFalse();
    }
}
