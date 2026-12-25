package io.mrkuhne.mezo.feature.companion.memory.repository;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ArrayNode;
import com.fasterxml.jackson.databind.node.ObjectNode;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthFinding;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthReport;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthSignal;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthStatus;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

/**
 * Atlas 5.1 (mezo-r36n9.485.16): the stored health checks ({@code memory_health_check}). One row per check;
 * {@code signals} is a list of {@code {key, level, fired, value, limit}} — keys and numbers, never text. The watcher,
 * the morning report and the metrics all read the newest row, so there is one verdict and not three.
 */
@Repository
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class MemoryHealthCheckStore {

    private static final String INSERT = """
        insert into memory_health_check (checked_at, status, canary_ok, canary_ms, fallbacks, signals)
        values (:checkedAt, :status, :canaryOk, :canaryMs, :fallbacks, cast(:signals as jsonb))
        """;
    private static final String LATEST = """
        select checked_at, status, canary_ok, canary_ms, fallbacks, signals::text as signals
        from memory_health_check order by checked_at desc limit 1
        """;
    private static final String PURGE = "delete from memory_health_check where checked_at < :cutoff";

    private final NamedParameterJdbcTemplate jdbc;
    private final ObjectMapper objectMapper;

    public void save(MemoryHealthReport report) {
        jdbc.update(INSERT, new MapSqlParameterSource()
                .addValue("checkedAt", Timestamp.from(report.checkedAt()))
                .addValue("status", report.status().key())
                .addValue("canaryOk", report.canaryOk())
                .addValue("canaryMs", report.canaryMs())
                .addValue("fallbacks", report.fallbacks())
                .addValue("signals", signals(report.findings())));
    }

    public Optional<MemoryHealthReport> latest() {
        return jdbc.query(LATEST, new MapSqlParameterSource(), mapper()).stream().findFirst();
    }

    public int purgeBefore(Instant cutoff) {
        return jdbc.update(PURGE, new MapSqlParameterSource("cutoff", Timestamp.from(cutoff)));
    }

    private String signals(List<MemoryHealthFinding> findings) {
        ArrayNode array = objectMapper.createArrayNode();
        for (MemoryHealthFinding finding : findings) {
            ObjectNode node = array.addObject();
            node.put("key", finding.signal().key());
            node.put("level", finding.signal().level() == null ? "info" : finding.signal().level().key());
            node.put("fired", finding.fired());
            node.put("value", finding.value());
            node.put("limit", finding.limit());
        }
        return array.toString();
    }

    private RowMapper<MemoryHealthReport> mapper() {
        return (rs, rowNum) -> {
            int canaryMs = rs.getInt("canary_ms");
            Integer ms = rs.wasNull() ? null : canaryMs;
            return new MemoryHealthReport(
                    rs.getObject("checked_at", OffsetDateTime.class).toInstant(),
                    MemoryHealthStatus.valueOf(rs.getString("status").toUpperCase(Locale.ROOT)),
                    rs.getBoolean("canary_ok"), ms, rs.getInt("fallbacks"), findings(rs.getString("signals")));
        };
    }

    /** A key this version does not know (a rolled-back signal) is skipped, not an error. */
    private List<MemoryHealthFinding> findings(String json) {
        List<MemoryHealthFinding> out = new ArrayList<>();
        JsonNode array;
        try {
            array = objectMapper.readTree(json);
        } catch (JsonProcessingException e) {
            return out;
        }
        for (JsonNode node : array) {
            String key = node.path("key").asText();
            for (MemoryHealthSignal signal : MemoryHealthSignal.values()) {
                if (signal.key().equals(key)) {
                    out.add(new MemoryHealthFinding(signal, node.path("fired").asBoolean(),
                            node.path("value").isNumber() ? node.path("value").asDouble() : null,
                            node.path("limit").isNumber() ? node.path("limit").asDouble() : null));
                }
            }
        }
        return out;
    }
}
