package io.mrkuhne.mezo.feature.companion.eval;

import java.math.BigDecimal;
import java.sql.Timestamp;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.TreeSet;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.concurrent.ThreadPoolTaskExecutor;

/**
 * Reads back what an item cost from {@code llm_log_history} (mezo-r36n9.466). The log row is written asynchronously,
 * so {@link #await} polls until the row count for the user has stopped growing. Shared by the model-compare ITs, so
 * the {@code mezo.eval.budget-usd} cap spans every feature of a JVM.
 *
 * <p>Embedding rows are left out of the arm's numbers: the embedder is the same in every arm, so it would only add a
 * constant (and, without a real embedding key, failed rows) to every cost and call count. Their price is handed out
 * apart, because the spend ledger books it on the OpenAI line (mezo-r36n9.534).
 *
 * <p>Review focus 2: a SUCCESSFUL call whose row has no cost means the served model id has no pricing row (a dated
 * snapshot id, for instance) and would show as "0 c" in the report. {@link Usage#unpricedModels()} names those ids so
 * the IT can fail the run instead.
 */
public final class ModelCompareMeter {

    /**
     * Summed over the user's rows since the item started; {@code costUsd} null when no row carried a cost,
     * {@code embeddingCostUsd} likewise for the embedding rows, which no other field counts.
     */
    public record Usage(BigDecimal costUsd, int calls, Integer cachedTokens, Set<String> servedModels,
                        Set<String> unpricedModels, String modelInput, BigDecimal embeddingCostUsd) { }

    /** Caps for the judge's copy of what the first call received (system prompt, then user message). */
    static final int SYSTEM_CHARS = 6000;
    static final int USER_CHARS = 10000;

    private static BigDecimal spent = BigDecimal.ZERO;

    private final JdbcTemplate jdbc;
    private final ThreadPoolTaskExecutor[] pools;

    /**
     * @param pools the {@code llmLogExecutor} (writes the rows) and the {@code applicationTaskExecutor} (runs the
     *              after-the-answer work, which may still make a call); none = poll only
     */
    public ModelCompareMeter(JdbcTemplate jdbc, ThreadPoolTaskExecutor... pools) {
        this.jdbc = jdbc;
        this.pools = pools;
    }

    /** True while async work is running or queued: a row of the item may still be on its way. */
    private boolean writing() {
        for (ThreadPoolTaskExecutor pool : pools) {
            if (pool != null && (pool.getActiveCount() > 0 || !pool.getThreadPoolExecutor().getQueue().isEmpty())) {
                return true;
            }
        }
        return false;
    }

    /** Waits (at most {@code max}) for the item's rows to land and stop arriving, then sums them. */
    public Usage await(UUID user, Instant since, Duration max) {
        long deadline = System.nanoTime() + max.toNanos();
        List<Map<String, Object>> last = List.of();
        int stable = 0;
        while (true) {
            List<Map<String, Object>> rows = rows(user, since);
            // rows are written by an async pool: only a quiet pool AND a count that stopped growing is "all rows"
            stable = !rows.isEmpty() && rows.size() == last.size() && !writing() ? stable + 1 : 0;
            last = rows;
            if (stable >= 2 || System.nanoTime() > deadline) {
                break;
            }
            try {
                Thread.sleep(350);
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                break;
            }
        }
        BigDecimal cost = null;
        int cached = 0;
        boolean anyCached = false;
        Set<String> served = new TreeSet<>();
        Set<String> unpriced = new TreeSet<>();
        for (Map<String, Object> row : last) {
            BigDecimal c = (BigDecimal) row.get("cost_usd");
            String model = row.get("served_model") == null ? String.valueOf(row.get("requested_model"))
                : String.valueOf(row.get("served_model"));
            served.add(model);
            if (c != null) {
                cost = cost == null ? c : cost.add(c);
            } else if ("SUCCESS".equalsIgnoreCase(String.valueOf(row.get("status")))) {
                unpriced.add(model);
            }
            if (row.get("cached_tokens") != null) {
                cached += ((Number) row.get("cached_tokens")).intValue();
                anyCached = true;
            }
        }
        return new Usage(cost, last.size(), anyCached ? cached : null, served, unpriced, modelInput(last),
            embeddingCost(user, since));
    }

    /**
     * What the item's FIRST model call received, so the judge checks facts against the model's real input rather than
     * the raw persona (the generators add derived numbers: scores, targets, averages). Capped to keep judging cheap.
     */
    static String modelInput(List<Map<String, Object>> rows) {
        if (rows.isEmpty()) {
            return null;
        }
        Map<String, Object> first = rows.getFirst();
        return "SYSTEM:\n" + cap(first.get("system_prompt"), SYSTEM_CHARS)
            + "\n\nUSER:\n" + cap(first.get("user_message"), USER_CHARS);
    }

    private static String cap(Object text, int max) {
        String s = text == null ? "" : text.toString();
        return s.length() <= max ? s : s.substring(0, max) + " …[cut]";
    }

    private List<Map<String, Object>> rows(UUID user, Instant since) {
        return jdbc.queryForList("""
            select cost_usd, cached_tokens, served_model, requested_model, status, system_prompt, user_message
            from llm_log_history where created_by = ? and created_at >= ? and call_kind not like 'EMBED%'
            order by created_at
            """, user, Timestamp.from(since));
    }

    /** Read after {@link #await} saw the pools go quiet, so the embedding rows are in too. */
    private BigDecimal embeddingCost(UUID user, Instant since) {
        return jdbc.queryForList("""
                select cost_usd from llm_log_history
                where created_by = ? and created_at >= ? and call_kind like 'EMBED%'
                """, user, Timestamp.from(since)).stream()
            .map(row -> (BigDecimal) row.get("cost_usd"))
            .filter(Objects::nonNull)
            .reduce(BigDecimal::add)
            .orElse(null);
    }

    public static synchronized void spend(BigDecimal usd) {
        if (usd != null) {
            spent = spent.add(usd);
        }
    }

    public static synchronized BigDecimal spent() {
        return spent;
    }

    /** {@code -Dmezo.eval.budget-usd}: stop starting items once the summed cost reached it; absent = no cap. */
    public static synchronized boolean overBudget() {
        String raw = System.getProperty("mezo.eval.budget-usd");
        return raw != null && !raw.isBlank() && spent.compareTo(new BigDecimal(raw.trim())) >= 0;
    }

    /** {@code -Dmezo.eval.limit}: items per feature; absent = all. */
    public static int limit() {
        String raw = System.getProperty("mezo.eval.limit");
        return raw == null || raw.isBlank() ? Integer.MAX_VALUE : Integer.parseInt(raw.trim());
    }
}
