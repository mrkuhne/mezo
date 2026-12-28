package io.mrkuhne.mezo.feature.companion.eval;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.proactive.service.DailyMessageMaker;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.net.URI;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import tools.jackson.databind.ObjectMapper;

/**
 * Writes the three daily messages again for past days, on a LOCAL COPY of a database, with production's switches and
 * real model calls (mezo-r36n9.574): does a message repeat what the day's brief, the reviews and the earlier messages
 * already said? Opt-in and paid. Not an {@code AbstractIntegrationTest} on purpose: that would empty the copy.
 *
 * <p>{@code -Dmezo.eval.replay-db=jdbc:postgresql://localhost:PORT/mezo -Dmezo.eval.replay-from=2026-12-01
 * -Dmezo.eval.replay-days=7 -Dmezo.eval.replay-out=FILE}. The output holds personal data: keep it outside the repo.
 */
@Tag("eval")
@SpringBootTest
@Import(SubscriptionChatModel.Wiring.class)
@EnabledIfSystemProperty(named = "mezo.eval.replay-db", matches = "jdbc:postgresql://localhost:.+")
@Timeout(value = 60, unit = TimeUnit.MINUTES)
class DailyMessageReplayEvalIT {

    private static final Map<String, LocalTime> TIMES = new LinkedHashMap<>();

    static {
        TIMES.put("morning", LocalTime.of(9, 30));
        TIMES.put("midday", LocalTime.of(12, 30));
        TIMES.put("evening", LocalTime.of(21, 0));
    }

    @DynamicPropertySource
    static void copy(DynamicPropertyRegistry registry) {
        String url = System.getProperty("mezo.eval.replay-db");
        assertThat(URI.create(url.substring("jdbc:".length())).getHost()).isEqualTo("localhost");
        EvalArm.of(EvalArm.PRODUCTION_ARM).register(registry);
        registry.add("spring.datasource.url", () -> url);
        registry.add("spring.datasource.username", () -> "mezo");
        registry.add("spring.datasource.password", () -> "mezo");
    }

    @Autowired private DailyMessageMaker maker;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private ObjectMapper json;

    @Test
    void replay_shouldWriteTheMessagesOfPastDays() throws Exception {
        LocalDate from = LocalDate.parse(System.getProperty("mezo.eval.replay-from"));
        int days = Integer.getInteger("mezo.eval.replay-days", 7);
        UUID user = jdbc.queryForObject(
            "select created_by from day_review group by created_by order by count(*) desc limit 1", UUID.class);
        Path out = Path.of(System.getProperty("mezo.eval.replay-out"));
        var results = new ArrayList<Map<String, Object>>();
        try {
            for (LocalDate day = from; day.isBefore(from.plusDays(days)); day = day.plusDays(1)) {
                // the copy already holds that evening's review; it was not written yet at any of the three moments
                String review = "update day_review set date = date + ? where created_by = ? and date = ?";
                jdbc.update(review, 3650, user, day);
                try {
                    for (var time : TIMES.entrySet()) {
                        EvalClock.at(day.atTime(time.getValue()));
                        LocalDate today = day;
                        LlmActorContext.runAsCaptured(user, () -> {
                            maker.makeDue(user, today.atTime(time.getValue()));
                            return null;
                        });
                        results.add(result(user, day, time.getKey()));
                        Files.writeString(out, json.writerWithDefaultPrettyPrinter().writeValueAsString(results));
                    }
                } finally {
                    jdbc.update(review, -3650, user, day.plusDays(3650));
                }
            }
        } finally {
            EvalClock.reset();
        }
        assertThat(results).anyMatch(r -> r.get("message") != null);
    }

    private Map<String, Object> result(UUID user, LocalDate day, String kind) {
        var row = new LinkedHashMap<String, Object>();
        row.put("day", day.toString());
        row.put("kind", kind);
        row.put("message", one("select content::text from companion_message where created_by = ? and message_date = ?"
            + " and kind = ?", user, day, kind));
        row.put("brief", one("select payload::text from boop_brief where created_by = ? and date = ?", user, day));
        row.put("yesterdaysReview", one("select envelope->>'narrative' from day_review where created_by = ? and date = ?",
            user, day.minusDays(1)));
        return row;
    }

    private String one(String sql, Object... args) {
        List<String> rows = jdbc.queryForList(sql, String.class, args);
        return rows.isEmpty() ? null : rows.getFirst();
    }
}
