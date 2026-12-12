package io.mrkuhne.mezo.feature.atlas.twin;

import io.mrkuhne.mezo.api.dto.AtlasTwinEvidenceItem;
import io.mrkuhne.mezo.api.dto.AtlasTwinHistoryItem;
import io.mrkuhne.mezo.api.dto.ObservationEvidenceItem;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** Maps what the existing stores hand out as evidence onto the twin's own evidence item. */
public final class TwinEvidence {

    private TwinEvidence() {
    }

    /** {@code ObservationEvidenceItem} (record re-read at read time, or a short tag) to an {@link AtlasTwinEvidenceItem}. */
    public static List<AtlasTwinEvidenceItem> fromObservation(List<ObservationEvidenceItem> items) {
        List<AtlasTwinEvidenceItem> out = new ArrayList<>();
        int index = 0;
        for (ObservationEvidenceItem e : items) {
            boolean record = "record".equals(e.getType());
            String label = record
                ? (e.getSource() == null ? "record" : e.getSource()) + (e.getDate() == null ? "" : " " + e.getDate())
                : e.getText();
            out.add(AtlasTwinEvidenceItem.builder()
                .id(e.getRef() != null ? e.getRef() : "tag:" + index)
                .kind(record ? "record" : "tag")
                .label(TwinNodes.cut(label == null ? "" : label, 300))
                .source(e.getSource()).date(e.getDate()).time(e.getTime()).quote(e.getQuote()).ref(e.getRef())
                .fields(e.getFields() == null ? new HashMap<>() : new LinkedHashMap<>(e.getFields()))
                .build());
            index++;
        }
        return out;
    }

    public static AtlasTwinHistoryItem history(Instant at, String kind, String label, String detail) {
        return AtlasTwinHistoryItem.builder().at(TwinNodes.at(at)).kind(kind).label(TwinNodes.cut(label, 300))
            .detail(TwinNodes.cut(detail, 300)).build();
    }

    /** A numeric statistic: the numbers go in {@code fields} as text, in a fixed key order. */
    public static AtlasTwinEvidenceItem statistic(String id, String label, Map<String, String> numbers) {
        return AtlasTwinEvidenceItem.builder().id(id).kind("statistic").label(TwinNodes.cut(label, 300))
            .fields(new LinkedHashMap<>(numbers)).build();
    }
}
