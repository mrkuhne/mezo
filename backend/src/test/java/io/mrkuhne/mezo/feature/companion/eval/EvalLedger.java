package io.mrkuhne.mezo.feature.companion.eval;

import java.io.IOException;
import java.math.BigDecimal;
import java.nio.ByteBuffer;
import java.nio.channels.FileChannel;
import java.nio.channels.FileLock;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;
import java.time.Instant;
import java.util.ArrayList;
import java.util.EnumMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import java.util.UUID;
import tools.jackson.databind.DeserializationFeature;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * What the measurement programme has spent, on disk (mezo-r36n9.534). The in-memory cap of {@link ModelCompareMeter}
 * forgets everything when a JVM dies, and the result files are truncated on a re-run, so neither can stop a second
 * run from paying a share again.
 *
 * <p>One JSON object per line, appended only, under a file lock. A case writes {@code begin} with its estimate BEFORE
 * the first model call and {@code settle} with the real price afterwards; a case that crashed or timed out keeps
 * counting at its estimate. {@code scripts/eval/eval-ledger.mjs} reads the same lines.
 *
 * <p>Claude spend is held against the phase share and the 70 USD total; the OpenAI line (embeddings, the cross-check
 * judge) is separate. A damaged line stops the run: skipping it could drop money already spent.
 */
public final class EvalLedger {

    static final BigDecimal CLAUDE_LIMIT_USD = BigDecimal.valueOf(70);
    static final BigDecimal OPENAI_LIMIT_USD = BigDecimal.valueOf(3);

    /** Priced high until measured: the Opus-routed keys of production and the pattern findings. */
    static final Set<String> EXPENSIVE_KEYS = Set.of("proactive_weekly_review", "proactive_memoir",
        "companion_profile", "character/integrate", "character/integrate-complex", "companion_hypothesis");
    private static final BigDecimal EXPENSIVE_ESTIMATE_USD = new BigDecimal("0.30");
    private static final BigDecimal DEFAULT_ESTIMATE_USD = new BigDecimal("0.05");

    private static final JsonMapper JSON =
        JsonMapper.builder().enable(DeserializationFeature.USE_BIG_DECIMAL_FOR_FLOATS).build();

    /** Claude and OpenAI spend of one group of cases. */
    record Spend(BigDecimal claudeUsd, BigDecimal openaiUsd, int cases, int unsettled) {
        static final Spend NONE = new Spend(BigDecimal.ZERO, BigDecimal.ZERO, 0, 0);

        Spend plus(Case c) {
            return new Spend(claudeUsd.add(c.claude()), openaiUsd.add(c.openai()), cases + 1,
                unsettled + (c.settled ? 0 : 1));
        }
    }

    record Totals(BigDecimal claudeUsd, BigDecimal openaiUsd, Map<EvalPhase, Spend> phases,
                  Map<String, Spend> features) { }

    /** A case as its lines describe it. */
    private static final class Case {
        private final EvalPhase phase;
        private final String feature;
        private final BigDecimal estimate;
        private boolean settled;
        private BigDecimal claudeUsd;
        private BigDecimal openaiUsd;

        private Case(EvalPhase phase, String feature, BigDecimal estimate) {
            this.phase = phase;
            this.feature = feature;
            this.estimate = estimate;
        }

        /** The estimate stands until a real Claude price is known. */
        private BigDecimal claude() {
            return claudeUsd == null ? estimate : claudeUsd;
        }

        private BigDecimal openai() {
            return openaiUsd == null ? BigDecimal.ZERO : openaiUsd;
        }
    }

    private final Path file;
    private final EvalPhase phase;

    private EvalLedger(Path file, EvalPhase phase) {
        this.file = file;
        this.phase = phase;
    }

    public static EvalLedger open(Path file, EvalPhase phase) {
        return new EvalLedger(file, phase);
    }

    /** Throws when {@code cases} more cases of this feature would pass the share or either total. */
    public void requireRoom(String feature, int cases) {
        List<Case> all = read();
        Totals totals = totalsOf(all);
        BigDecimal n = BigDecimal.valueOf(cases);
        BigDecimal claude = estimate(all, feature).multiply(n);
        BigDecimal openai = all.stream().filter(c -> c.feature.equals(feature)).map(Case::openai)
            .reduce(BigDecimal.ZERO, BigDecimal::max).multiply(n);
        check(phase + " share", totals.phases().get(phase).claudeUsd(), claude, phase.shareUsd(), feature, cases);
        check("Claude total", totals.claudeUsd(), claude, CLAUDE_LIMIT_USD, feature, cases);
        check("OpenAI line", totals.openaiUsd(), openai, OPENAI_LIMIT_USD, feature, cases);
    }

    private static void check(String what, BigDecimal spent, BigDecimal more, BigDecimal limit, String feature,
                              int cases) {
        if (spent.add(more).compareTo(limit) > 0) {
            throw new IllegalStateException("Budget: " + cases + " case(s) of " + feature + " would pass the " + what
                + " (spent " + spent.toPlainString() + " + about " + more.toPlainString() + " > "
                + limit.toPlainString() + " USD)");
        }
    }

    /** The feature's highest settled price so far, else the default of its class. */
    public BigDecimal estimate(String feature) {
        return estimate(read(), feature);
    }

    private static BigDecimal estimate(List<Case> all, String feature) {
        BigDecimal highest = all.stream().filter(c -> c.feature.equals(feature) && c.claudeUsd != null)
            .map(c -> c.claudeUsd).reduce(BigDecimal.ZERO, BigDecimal::max);
        if (highest.signum() > 0) {
            return highest;
        }
        boolean expensive = EXPENSIVE_KEYS.stream().anyMatch(k -> feature.equals(k) || feature.startsWith(k + "/"));
        return expensive ? EXPENSIVE_ESTIMATE_USD : DEFAULT_ESTIMATE_USD;
    }

    /** Writes the case down before it may cost anything. */
    public UUID begin(String feature, String itemId, BigDecimal estimateUsd) {
        UUID id = UUID.randomUUID();
        Map<String, Object> line = line("begin", id);
        line.put("phase", phase.name());
        line.put("feature", feature);
        line.put("itemId", itemId);
        line.put("estimateUsd", estimateUsd);
        append(line);
        return id;
    }

    /** {@code claudeUsd} null = the price is unknown, so the estimate keeps counting. */
    public void settle(UUID id, BigDecimal claudeUsd, BigDecimal openaiUsd) {
        if (locked(channel -> !text(channel).contains("\"" + id + "\""))) {
            throw new IllegalArgumentException("No begun case " + id + " in " + file);
        }
        Map<String, Object> line = line("settle", id);
        line.put("claudeUsd", claudeUsd);
        line.put("openaiUsd", openaiUsd);
        append(line);
    }

    Totals totals() {
        return totalsOf(read());
    }

    private static Totals totalsOf(List<Case> all) {
        Map<EvalPhase, Spend> phases = new EnumMap<>(EvalPhase.class);
        for (EvalPhase p : EvalPhase.values()) {
            phases.put(p, Spend.NONE);
        }
        Map<String, Spend> features = new TreeMap<>();
        BigDecimal claude = BigDecimal.ZERO;
        BigDecimal openai = BigDecimal.ZERO;
        for (Case c : all) {
            claude = claude.add(c.claude());
            openai = openai.add(c.openai());
            phases.put(c.phase, phases.get(c.phase).plus(c));
            features.put(c.feature, features.getOrDefault(c.feature, Spend.NONE).plus(c));
        }
        return new Totals(claude, openai, phases, features);
    }

    private static Map<String, Object> line(String type, UUID id) {
        Map<String, Object> line = new LinkedHashMap<>();
        line.put("type", type);
        line.put("id", id.toString());
        // the wall clock: Instant.now() follows the measurement's pinned day
        line.put("at", Instant.ofEpochMilli(System.currentTimeMillis()).toString());
        return line;
    }

    private List<Case> read() {
        if (!Files.exists(file)) {
            return List.of();
        }
        Map<String, Case> cases = new LinkedHashMap<>();
        List<String> lines = locked(channel -> text(channel).lines().toList());
        for (int i = 0; i < lines.size(); i++) {
            if (lines.get(i).isBlank()) {
                continue;
            }
            try {
                JsonNode node = JSON.readTree(lines.get(i));
                String id = node.get("id").asString();
                if ("begin".equals(node.get("type").asString())) {
                    cases.put(id, new Case(EvalPhase.valueOf(node.get("phase").asString()),
                        node.get("feature").asString(), node.get("estimateUsd").decimalValue()));
                } else {
                    Case c = cases.get(id);
                    c.settled = true;
                    c.claudeUsd = money(node.get("claudeUsd"));
                    c.openaiUsd = money(node.get("openaiUsd"));
                }
            } catch (RuntimeException e) {
                throw new IllegalStateException("Damaged ledger line " + (i + 1) + " in " + file, e);
            }
        }
        return new ArrayList<>(cases.values());
    }

    private static BigDecimal money(JsonNode node) {
        return node == null || node.isNull() ? null : node.decimalValue();
    }

    /** One write per line; a torn last line is closed first so it cannot swallow the new one. */
    private void append(Map<String, Object> line) {
        locked(channel -> {
            String before = text(channel);
            String gap = before.isEmpty() || before.endsWith("\n") ? "" : "\n";
            ByteBuffer bytes =
                StandardCharsets.UTF_8.encode(gap + JSON.writeValueAsString(line) + "\n");
            long at = channel.size();
            while (bytes.hasRemaining()) {
                at += channel.write(bytes, at);
            }
            channel.force(false);
            return null;
        });
    }

    private interface LockedWork<T> {
        T apply(FileChannel channel) throws IOException;
    }

    /** The class monitor serialises this JVM's threads, the file lock the other processes. */
    private <T> T locked(LockedWork<T> work) {
        synchronized (EvalLedger.class) {
            try {
                Files.createDirectories(file.toAbsolutePath().getParent());
                try (FileChannel channel = FileChannel.open(file, StandardOpenOption.CREATE,
                        StandardOpenOption.READ, StandardOpenOption.WRITE);
                     FileLock ignored = channel.lock()) {
                    return work.apply(channel);
                }
            } catch (IOException e) {
                throw new IllegalStateException("Cannot use the ledger " + file, e);
            }
        }
    }

    private static String text(FileChannel channel) throws IOException {
        ByteBuffer bytes = ByteBuffer.allocate(Math.toIntExact(channel.size()));
        while (bytes.hasRemaining() && channel.read(bytes, bytes.position()) >= 0) {
            // read until full or at the end of the file
        }
        return new String(bytes.array(), 0, bytes.position(), StandardCharsets.UTF_8);
    }
}
