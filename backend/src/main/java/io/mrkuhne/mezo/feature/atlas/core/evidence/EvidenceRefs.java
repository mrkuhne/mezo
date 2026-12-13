package io.mrkuhne.mezo.feature.atlas.core.evidence;

import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import java.time.LocalDate;
import java.time.format.DateTimeParseException;
import java.util.Optional;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Builds the stable evidence references of the typed answers: the same id means the same thing in a block, a twin
 * node, a discovery, a dashboard decision and a storyboard scene (architecture §3). Ids:
 * {@code metric:<KEY>:<from>..<to>}, {@code measurement:<kind>:<uuid>}, {@code pattern:<uuid>},
 * {@code experiment:<uuid>}, {@code memory:<uuid>}, {@code fact:<uuid>}, {@code person:<uuid>},
 * {@code review:<kind>:<from>..<to>}, {@code action:<uuid>}, {@code import:<uuid>}, {@code event:<uuid>}.
 */
public final class EvidenceRefs {

    static final int MAX_LABEL = 200;

    public static final String METRIC_SERIES = "metric_series";
    public static final String MEASUREMENT = "measurement";
    public static final String PATTERN = "pattern";
    public static final String EXPERIMENT = "experiment";
    public static final String MEMORY = "memory";
    public static final String FACT = "fact";
    public static final String PERSON = "person";
    public static final String REVIEW = "review";
    public static final String ACTION = "action";
    public static final String IMPORT = "import";
    public static final String EVENT = "event";

    private static final Pattern METRIC_ID = Pattern.compile("metric:([A-Z0-9_]+):(\\d{4}-\\d{2}-\\d{2})\\.\\.(\\d{4}-\\d{2}-\\d{2})");
    private static final Pattern MEASUREMENT_ID = Pattern.compile("measurement:([a-z0-9_]+):([0-9a-fA-F-]{36})");
    private static final Pattern REVIEW_ID = Pattern.compile("review:([a-z0-9_]+):(\\d{4}-\\d{2}-\\d{2})\\.\\.(\\d{4}-\\d{2}-\\d{2})");
    private static final Pattern PLAIN_ID = Pattern.compile("(pattern|experiment|memory|fact|person|action|import|event):([0-9a-fA-F-]{36})");

    private EvidenceRefs() {
    }

    /**
     * What {@link #parse} read back. {@code kind} is the evidence kind of the contract ({@code metric_series},
     * {@code measurement}, {@code pattern}, ...). For a {@code metric_series} {@code metric} is the metric key; for a
     * {@code measurement} or a {@code review} it holds the sub-kind (the measurement kind, week/month/...).
     */
    public record Parsed(String kind, UUID entityId, String metric, LocalDate from, LocalDate to) {
    }

    public static AtlasEvidenceRef metric(MetricKey key, LocalDate from, LocalDate to, String label) {
        return AtlasEvidenceRef.builder()
            .id("metric:" + key.name() + ":" + from + ".." + to)
            .kind(METRIC_SERIES).label(cut(label)).metric(key.name()).from(from).to(to).build();
    }

    public static AtlasEvidenceRef measurement(String kind, UUID id, String label) {
        return AtlasEvidenceRef.builder()
            .id("measurement:" + kind + ":" + id).kind(MEASUREMENT).label(cut(label)).entityId(id).build();
    }

    public static AtlasEvidenceRef pattern(UUID id, String label) {
        return plain(PATTERN, id, label);
    }

    public static AtlasEvidenceRef experiment(UUID id, String label) {
        return plain(EXPERIMENT, id, label);
    }

    public static AtlasEvidenceRef memory(UUID id, String label) {
        return plain(MEMORY, id, label);
    }

    public static AtlasEvidenceRef fact(UUID id, String label) {
        return plain(FACT, id, label);
    }

    public static AtlasEvidenceRef person(UUID id, String label) {
        return plain(PERSON, id, label);
    }

    public static AtlasEvidenceRef review(String kind, LocalDate from, LocalDate to, String label) {
        return AtlasEvidenceRef.builder()
            .id("review:" + kind + ":" + from + ".." + to).kind(REVIEW).label(cut(label)).from(from).to(to).build();
    }

    public static AtlasEvidenceRef action(UUID id, String label) {
        return plain(ACTION, id, label);
    }

    public static AtlasEvidenceRef importRef(UUID id, String label) {
        return plain(IMPORT, id, label);
    }

    public static AtlasEvidenceRef event(UUID id, String label) {
        return plain(EVENT, id, label);
    }

    /** Reads an id back; empty for a shape this class does not build. */
    public static Optional<Parsed> parse(String id) {
        if (id == null) {
            return Optional.empty();
        }
        try {
            Matcher m = METRIC_ID.matcher(id);
            if (m.matches()) {
                return Optional.of(new Parsed(METRIC_SERIES, null, m.group(1), LocalDate.parse(m.group(2)), LocalDate.parse(m.group(3))));
            }
            m = MEASUREMENT_ID.matcher(id);
            if (m.matches()) {
                return Optional.of(new Parsed(MEASUREMENT, UUID.fromString(m.group(2)), m.group(1), null, null));
            }
            m = REVIEW_ID.matcher(id);
            if (m.matches()) {
                return Optional.of(new Parsed(REVIEW, null, m.group(1), LocalDate.parse(m.group(2)), LocalDate.parse(m.group(3))));
            }
            m = PLAIN_ID.matcher(id);
            if (m.matches()) {
                return Optional.of(new Parsed(m.group(1), UUID.fromString(m.group(2)), null, null, null));
            }
        } catch (DateTimeParseException | IllegalArgumentException e) {
            return Optional.empty();
        }
        return Optional.empty();
    }

    private static AtlasEvidenceRef plain(String kind, UUID id, String label) {
        return AtlasEvidenceRef.builder().id(kind + ":" + id).kind(kind).label(cut(label)).entityId(id).build();
    }

    private static String cut(String label) {
        String text = label == null ? "" : label.strip();
        return text.length() <= MAX_LABEL ? text : text.substring(0, MAX_LABEL);
    }
}
