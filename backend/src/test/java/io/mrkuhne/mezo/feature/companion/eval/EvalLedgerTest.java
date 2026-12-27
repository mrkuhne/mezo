package io.mrkuhne.mezo.feature.companion.eval;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.io.IOException;
import java.math.BigDecimal;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.UUID;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/** The spend on disk is the only thing that stops a re-run from paying a share twice (mezo-r36n9.534). */
class EvalLedgerTest {

    private static final Path FIXTURES = Path.of("src/test/resources/eval/full-measure");
    private static final String CHEAP = "day_review/narrate";
    private static final String DEAR = "proactive_memoir/generate";
    private static final int APPENDS = 100;

    @TempDir
    Path dir;

    private Path file() {
        return dir.resolve("full-measure/ledger.jsonl");
    }

    private static BigDecimal usd(String v) {
        return new BigDecimal(v);
    }

    private static void paid(EvalLedger ledger, String feature, String claude, String openai) {
        ledger.settle(ledger.begin(feature, "i", ledger.estimate(feature)), usd(claude), usd(openai));
    }

    @Test
    void requireRoom_shouldCountEarlierRuns_whenTheLedgerIsReopened() {
        paid(EvalLedger.open(file(), EvalPhase.SMOKE), CHEAP, "2.98", "0");

        EvalLedger reopened = EvalLedger.open(file(), EvalPhase.SMOKE);

        assertThat(reopened.totals().claudeUsd()).isEqualByComparingTo("2.98");
        assertThatThrownBy(() -> reopened.requireRoom(CHEAP, 1)).isInstanceOf(IllegalStateException.class)
            .hasMessageContaining("SMOKE");
    }

    @Test
    void requireRoom_shouldCountUnsettledCasesAtTheirEstimate() {
        EvalLedger.open(file(), EvalPhase.SMOKE).begin(CHEAP, "crashed", usd("2.90"));

        EvalLedger reopened = EvalLedger.open(file(), EvalPhase.SMOKE);

        reopened.requireRoom(CHEAP, 2);
        assertThatThrownBy(() -> reopened.requireRoom(CHEAP, 3)).isInstanceOf(IllegalStateException.class);
    }

    @Test
    void requireRoom_shouldThrow_whenThePhaseShareWouldBePassed() {
        EvalLedger ledger = EvalLedger.open(file(), EvalPhase.SMOKE);

        ledger.requireRoom(DEAR, 10);
        assertThatThrownBy(() -> ledger.requireRoom(DEAR, 11)).isInstanceOf(IllegalStateException.class)
            .hasMessageContaining("SMOKE");
    }

    @Test
    void requireRoom_shouldThrow_whenTheClaudeTotalWouldBePassed() {
        paid(EvalLedger.open(file(), EvalPhase.TUNE), CHEAP, "69.96", "0");

        EvalLedger ledger = EvalLedger.open(file(), EvalPhase.CONFIRM);

        assertThatThrownBy(() -> ledger.requireRoom(DEAR, 1)).isInstanceOf(IllegalStateException.class)
            .hasMessageContaining("70");
    }

    @Test
    void requireRoom_shouldThrow_whenTheOpenAiLineWouldBePassed() {
        EvalLedger ledger = EvalLedger.open(file(), EvalPhase.MEASURE);
        paid(ledger, CHEAP, "0.01", "1.4");

        ledger.requireRoom(CHEAP, 1);
        assertThatThrownBy(() -> ledger.requireRoom(CHEAP, 2)).isInstanceOf(IllegalStateException.class)
            .hasMessageContaining("OpenAI");
    }

    @Test
    void estimate_shouldBeTheHighestSettledPrice_orTheDefaultOfItsClass() {
        EvalLedger ledger = EvalLedger.open(file(), EvalPhase.MEASURE);

        assertThat(ledger.estimate(CHEAP)).isEqualByComparingTo("0.05");
        assertThat(ledger.estimate(DEAR)).isEqualByComparingTo("0.30");
        assertThat(ledger.estimate("companion_hypothesis/propose")).isEqualByComparingTo("0.30");
        assertThat(ledger.estimate("character/integrate-complex")).isEqualByComparingTo("0.30");
        assertThat(ledger.estimate("character/observe")).isEqualByComparingTo("0.05");

        paid(ledger, CHEAP, "0.02", "0");
        paid(ledger, CHEAP, "0.01", "0");
        assertThat(ledger.estimate(CHEAP)).isEqualByComparingTo("0.02");
    }

    @Test
    void phaseFromProperty_shouldNeverFallBackToAShare_whenNoneIsNamed() {
        String before = System.getProperty("mezo.eval.phase");
        try {
            System.clearProperty("mezo.eval.phase");
            assertThatThrownBy(EvalPhase::fromProperty).isInstanceOf(IllegalStateException.class);
            System.setProperty("mezo.eval.phase", "RESERVE");
            assertThat(EvalPhase.fromProperty()).isEqualTo(EvalPhase.RESERVE);
        } finally {
            if (before == null) {
                System.clearProperty("mezo.eval.phase");
            } else {
                System.setProperty("mezo.eval.phase", before);
            }
        }
    }

    @Test
    void totals_shouldMatchTheFixtureSharedWithTheNodeScript() throws IOException {
        JsonNode expected = JsonMapper.builder().build()
            .readTree(Files.readString(FIXTURES.resolve("ledger-fixture-totals.json")));

        EvalLedger.Totals totals =
            EvalLedger.open(FIXTURES.resolve("ledger-fixture.jsonl"), EvalPhase.MEASURE).totals();

        assertThat(totals.claudeUsd()).isEqualByComparingTo(expected.get("claudeUsd").decimalValue());
        assertThat(totals.openaiUsd()).isEqualByComparingTo(expected.get("openaiUsd").decimalValue());
        for (EvalPhase phase : EvalPhase.values()) {
            JsonNode want = expected.get("phases").get(phase.name());
            assertThat(totals.phases().get(phase).claudeUsd())
                .isEqualByComparingTo(want.get("claudeUsd").decimalValue());
            assertThat(totals.phases().get(phase).openaiUsd())
                .isEqualByComparingTo(want.get("openaiUsd").decimalValue());
        }
        assertThat(totals.features().keySet()).containsExactlyInAnyOrder(CHEAP, DEAR);
        totals.features().forEach((name, got) -> {
            JsonNode want = expected.get("features").get(name);
            assertThat(got.claudeUsd()).isEqualByComparingTo(want.get("claudeUsd").decimalValue());
            assertThat(got.openaiUsd()).isEqualByComparingTo(want.get("openaiUsd").decimalValue());
            assertThat(got.cases()).isEqualTo(want.get("cases").asInt());
            assertThat(got.unsettled()).isEqualTo(want.get("unsettled").asInt());
        });
    }

    @Test
    void settle_shouldKeepBothLines_whenTwoProcessesAppend() throws Exception {
        Path out = dir.resolve("child.log");
        Process other = new ProcessBuilder(Path.of(System.getProperty("java.home"), "bin", "java").toString(),
            "-cp", System.getProperty("java.class.path"), EvalLedgerTest.class.getName(), file().toString())
            .redirectErrorStream(true).redirectOutput(out.toFile()).start();

        appendMany(file());

        assertThat(other.waitFor(60, TimeUnit.SECONDS)).isTrue();
        assertThat(other.exitValue()).as(Files.readString(out)).isZero();
        EvalLedger.Totals totals = EvalLedger.open(file(), EvalPhase.TUNE).totals();
        assertThat(totals.features().get(CHEAP).cases()).isEqualTo(2 * APPENDS);
        assertThat(totals.features().get(CHEAP).unsettled()).isZero();
        assertThat(totals.claudeUsd()).isEqualByComparingTo(usd("0.001").multiply(BigDecimal.valueOf(2 * APPENDS)));
        assertThat(Files.readAllLines(file())).hasSize(4 * APPENDS);
    }

    @Test
    void settle_shouldThrow_whenTheCaseWasNeverBegun() {
        EvalLedger ledger = EvalLedger.open(file(), EvalPhase.SMOKE);

        assertThatThrownBy(() -> ledger.settle(UUID.randomUUID(), BigDecimal.ONE, BigDecimal.ZERO))
            .isInstanceOf(IllegalArgumentException.class);
    }

    /** The second process of the two-writer test. */
    public static void main(String[] args) {
        appendMany(Path.of(args[0]));
    }

    private static void appendMany(Path file) {
        EvalLedger ledger = EvalLedger.open(file, EvalPhase.TUNE);
        for (int i = 0; i < APPENDS; i++) {
            ledger.settle(ledger.begin(CHEAP, "i" + i, usd("0.05")), usd("0.001"), BigDecimal.ZERO);
        }
    }
}
