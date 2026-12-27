package io.mrkuhne.mezo.feature.companion.memory.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthFacts;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthFinding;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthSignal;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryHealthStatus;
import java.time.Duration;
import java.time.Instant;
import java.util.EnumSet;
import java.util.List;
import java.util.Set;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Test;

/** Atlas 5.1 (mezo-r36n9.485.16): each signal fires on its fault and stays silent just under its limit. */
class MemoryHealthRulesTest {

    private static final Instant NOW = Instant.parse("2026-12-25T12:00:00Z");
    private static final String V = "openai-text-embedding-3-small-768-v1";

    /** A healthy installation with enough traffic for every share to be judged. */
    private static Facts healthy() {
        return new Facts();
    }

    @Test
    void healthyInstallationIsGreenAndNothingFires() {
        List<MemoryHealthFinding> findings = MemoryHealthRules.evaluate(healthy().build(), NOW);

        assertThat(fired(findings)).isEmpty();
        assertThat(MemoryHealthRules.status(findings)).isEqualTo(MemoryHealthStatus.GREEN);
        assertThat(findings).extracting(MemoryHealthFinding::signal)
                .containsExactly(MemoryHealthSignal.values());
    }

    @Test
    void canaryFiresOnlyOnTheSecondFailureInARow() {
        assertThat(firedOf(healthy().canary(false, true))).isEmpty();
        assertThat(firedOf(healthy().canary(true, false))).isEmpty();
        assertThat(firedOf(healthy().canary(false, false))).containsExactly(MemoryHealthSignal.EMBED_CANARY);
    }

    @Test
    void embedErrorsNeedThreeFailuresAndNoSuccessAfterThem() {
        assertThat(firedOf(healthy().embed(2, false))).isEmpty();
        assertThat(firedOf(healthy().embed(9, true))).isEmpty();
        assertThat(firedOf(healthy().embed(3, false))).containsExactly(MemoryHealthSignal.EMBED_ERRORS);
    }

    @Test
    void embedErrorsEndOnAQuietDayOnceTheProbeAnsweredTwiceAndTheLastFailureIsOld() {
        Duration old = Duration.ofHours(3);
        assertThat(firedOf(healthy().embed(3, false).lastEmbedFailure(old))).isEmpty();
        assertThat(firedOf(healthy().embed(3, false).lastEmbedFailure(Duration.ofMinutes(90))))
                .as("too fresh: the next hour decides").containsExactly(MemoryHealthSignal.EMBED_ERRORS);
        assertThat(firedOf(healthy().embed(3, false).lastEmbedFailure(old).canary(true, false)))
                .as("one good probe is not a recovery").containsExactly(MemoryHealthSignal.EMBED_ERRORS);
    }

    @Test
    void lostWorkIsRedFromTheFirstRow() {
        assertThat(firedOf(healthy().vectorsMissing(1))).containsExactly(MemoryHealthSignal.VECTORS_MISSING);
        assertThat(firedOf(healthy().writesLost(1))).containsExactly(MemoryHealthSignal.WRITES_LOST);
        assertThat(firedOf(healthy().jobsDead(1))).containsExactly(MemoryHealthSignal.JOBS_DEAD);
    }

    @Test
    void silentSynthesisFiresAfterTwoNightsAndOnlyWhenItIsSwitchedOn() {
        Instant threeNightsAgo = NOW.minus(Duration.ofHours(49));
        assertThat(firedOf(healthy().synthesis(true, NOW.minus(Duration.ofHours(47))))).isEmpty();
        assertThat(firedOf(healthy().synthesis(false, threeNightsAgo))).isEmpty();
        assertThat(firedOf(healthy().synthesis(true, null))).isEmpty();
        assertThat(firedOf(healthy().synthesis(true, threeNightsAgo)))
                .containsExactly(MemoryHealthSignal.BACKGROUND_SILENT);
    }

    @Test
    void anotherVectorGenerationThanTheMeasuredOneIsRed() {
        assertThat(firedOf(healthy().served("gemini-embedding-001-768-v1")))
                .containsExactly(MemoryHealthSignal.GENERATION_MISMATCH);
    }

    @Test
    void partialRecallsNeedTenRecallsAndMoreThanAFifth() {
        assertThat(firedOf(healthy().recalls(9, 9))).isEmpty();
        assertThat(firedOf(healthy().recalls(10, 2))).isEmpty();
        assertThat(firedOf(healthy().recalls(10, 3))).containsExactly(MemoryHealthSignal.RETRIEVAL_PARTIAL);
    }

    @Test
    void oneFallbackIsYellow() {
        List<MemoryHealthFinding> findings = MemoryHealthRules.evaluate(healthy().fallbacks(1).build(), NOW);

        assertThat(fired(findings)).containsExactly(MemoryHealthSignal.RETRIEVAL_FALLBACK);
        assertThat(MemoryHealthRules.status(findings)).isEqualTo(MemoryHealthStatus.YELLOW);
    }

    @Test
    void slowColdEmbeddingNeedsFiveSamples() {
        assertThat(firedOf(healthy().coldEmbed(4, 1700.0))).isEmpty();
        assertThat(firedOf(healthy().coldEmbed(5, 500.0))).isEmpty();
        assertThat(firedOf(healthy().coldEmbed(5, 501.0))).containsExactly(MemoryHealthSignal.RECALL_EMBED_SLOW);
    }

    @Test
    void usedShareIsJudgedOnlyOnTenAnswersAndAlwaysReported() {
        assertThat(firedOf(healthy().attribution(9, 0, 100, 1))).isEmpty();
        assertThat(firedOf(healthy().attribution(10, 0, 100, 5))).isEmpty();
        assertThat(firedOf(healthy().attribution(10, 0, 100, 4))).containsExactly(MemoryHealthSignal.USED_SHARE);
        assertThat(value(healthy().attribution(2, 0, 620, 64), MemoryHealthSignal.USED_SHARE))
                .isCloseTo(0.103, org.assertj.core.data.Offset.offset(0.001));
    }

    @Test
    void failedAttributionNeedsTenChecksAndMoreThanAFifth() {
        assertThat(firedOf(healthy().attribution(7, 2, 100, 20))).isEmpty();
        assertThat(firedOf(healthy().attribution(8, 2, 100, 20))).isEmpty();
        assertThat(firedOf(healthy().attribution(7, 3, 100, 20)))
                .containsExactly(MemoryHealthSignal.ATTRIBUTION_FAILED);
    }

    @Test
    void unlabelledFiresFromFiveAndOnlyWhileLabelsAreWritten() {
        assertThat(firedOf(healthy().unlabelled(true, 4))).isEmpty();
        assertThat(firedOf(healthy().unlabelled(false, 50))).isEmpty();
        assertThat(firedOf(healthy().unlabelled(true, 5))).containsExactly(MemoryHealthSignal.UNLABELLED);
    }

    @Test
    void longConversationFiresOnMessagesOrOnCharacters() {
        assertThat(firedOf(healthy().longest(59, 69_999))).isEmpty();
        assertThat(firedOf(healthy().longest(60, 100))).containsExactly(MemoryHealthSignal.LONG_CONVERSATION);
        assertThat(firedOf(healthy().longest(5, 70_000))).containsExactly(MemoryHealthSignal.LONG_CONVERSATION);
    }

    @Test
    void quietNeverRaisesTheVerdictHoweverLongItLasts() {
        List<MemoryHealthFinding> findings = MemoryHealthRules.evaluate(
                healthy().lastQuestion(NOW.minus(Duration.ofDays(40))).build(), NOW);

        assertThat(fired(findings)).isEmpty();
        assertThat(MemoryHealthRules.status(findings)).isEqualTo(MemoryHealthStatus.GREEN);
        assertThat(findings.get(findings.size() - 1).value()).isEqualTo(40.0);
    }

    @Test
    void aRedSignalOutranksAYellowOne() {
        List<MemoryHealthFinding> findings = MemoryHealthRules.evaluate(
                healthy().fallbacks(2).jobsDead(1).build(), NOW);

        assertThat(MemoryHealthRules.status(findings)).isEqualTo(MemoryHealthStatus.RED);
    }

    private static Set<MemoryHealthSignal> firedOf(Facts facts) {
        return fired(MemoryHealthRules.evaluate(facts.build(), NOW));
    }

    private static Set<MemoryHealthSignal> fired(List<MemoryHealthFinding> findings) {
        return findings.stream().filter(MemoryHealthFinding::fired).map(MemoryHealthFinding::signal)
                .collect(Collectors.toCollection(() -> EnumSet.noneOf(MemoryHealthSignal.class)));
    }

    private static Double value(Facts facts, MemoryHealthSignal signal) {
        return MemoryHealthRules.evaluate(facts.build(), NOW).stream()
                .filter(f -> f.signal() == signal).findFirst().orElseThrow().value();
    }

    /** A mutable healthy baseline; each test bends one thing. */
    private static final class Facts {
        private boolean canaryOk = true;
        private boolean previousCanaryOk = true;
        private long embedFailures;
        private boolean embedRecovered;
        private Instant embedLastFailureAt;
        private long vectorsMissing;
        private long writesLost;
        private long jobsDead;
        private boolean synthesisOn = true;
        private Instant synthesisLastDone = NOW.minus(Duration.ofHours(11));
        private String served = V;
        private long recalls = 40;
        private long recallsPartial = 1;
        private long fallbacks;
        private long coldSamples = 8;
        private Double coldP50 = 240.0;
        private long attributed = 30;
        private long attributionFailed = 1;
        private long shown = 600;
        private long used = 64;
        private boolean labelsOn = true;
        private long unlabelled = 1;
        private long longestMessages = 31;
        private long longestChars = 20_384;
        private Instant lastQuestionAt = NOW.minus(Duration.ofHours(3));

        Facts canary(boolean now, boolean before) { canaryOk = now; previousCanaryOk = before; return this; }
        Facts embed(long failures, boolean recovered) {
            embedFailures = failures; embedRecovered = recovered;
            embedLastFailureAt = failures == 0 ? null : NOW.minus(Duration.ofMinutes(30));
            return this;
        }
        Facts lastEmbedFailure(Duration ago) { embedLastFailureAt = NOW.minus(ago); return this; }
        Facts vectorsMissing(long n) { vectorsMissing = n; return this; }
        Facts writesLost(long n) { writesLost = n; return this; }
        Facts jobsDead(long n) { jobsDead = n; return this; }
        Facts synthesis(boolean on, Instant last) { synthesisOn = on; synthesisLastDone = last; return this; }
        Facts served(String version) { served = version; return this; }
        Facts recalls(long all, long partial) { recalls = all; recallsPartial = partial; return this; }
        Facts fallbacks(long n) { fallbacks = n; return this; }
        Facts coldEmbed(long samples, Double p50) { coldSamples = samples; coldP50 = p50; return this; }
        Facts attribution(long done, long failed, long shownItems, long usedItems) {
            attributed = done; attributionFailed = failed; shown = shownItems; used = usedItems; return this;
        }
        Facts unlabelled(boolean on, long n) { labelsOn = on; unlabelled = n; return this; }
        Facts longest(long messages, long chars) { longestMessages = messages; longestChars = chars; return this; }
        Facts lastQuestion(Instant at) { lastQuestionAt = at; return this; }

        MemoryHealthFacts build() {
            return new MemoryHealthFacts(canaryOk, previousCanaryOk, embedFailures, embedRecovered, embedLastFailureAt,
                    vectorsMissing,
                    writesLost, jobsDead, synthesisOn, synthesisLastDone, served, V, recalls, recallsPartial, fallbacks,
                    coldSamples, coldP50, attributed, attributionFailed, shown, used, labelsOn, unlabelled,
                    longestMessages, longestChars, lastQuestionAt);
        }
    }
}
