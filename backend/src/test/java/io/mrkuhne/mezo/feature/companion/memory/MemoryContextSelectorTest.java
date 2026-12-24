package io.mrkuhne.mezo.feature.companion.memory;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryCandidate;
import io.mrkuhne.mezo.feature.companion.memory.dto.MemoryContextItem;
import io.mrkuhne.mezo.feature.companion.memory.dto.RecallPlan;
import io.mrkuhne.mezo.feature.companion.memory.dto.ScoreBreakdown;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryCandidateFusion.FusedCandidate;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryContextRenderer;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryContextSelector;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class MemoryContextSelectorTest {

    private final MemoryContextRenderer renderer = new MemoryContextRenderer(
            MemoryCandidateFusionTest.properties(), new io.mrkuhne.mezo.feature.companion.memory.service.MemoryFence(
                    new io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties(
                            false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, 0.88, 0.93, 0.80, 0.65, false, io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties.UserModelBudget.DEFAULTS, io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties.SynthesisBudget.DEFAULTS, io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties.HistoryBudget.DEFAULTS, io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties.ContextLimits.DEFAULTS)));
    private final MemoryContextSelector selector = new MemoryContextSelector(renderer);

    @Test
    void testRender_shouldExposeSourceReference_whenFactOrGraphHasNoCanonicalItem() {
        for (String kind : List.of("knowledge_fact", "knowledge_edge")) {
            UUID source = UUID.randomUUID();
            var item = new MemoryContextItem(null, null, source, kind, kind, "Megőrzött részlet", null, "", null);
            assertThat(renderer.render(List.of(item), 500)).contains("source=" + kind, "id=" + source);
        }
    }

    @Test
    void testSelect_shouldCollapseNearDuplicatesAndCapChatTurns_whenCandidatesOverlap() {
        UUID conversation = UUID.randomUUID();
        List<FusedCandidate> ranked = List.of(
                fused("Első beszélgetés-emlék a futásról.", "chat_turn", UUID.randomUUID(),
                        conversation, false, null, 10),
                fused("Masodik beszelgetes emlek a futasrol", "chat_turn", UUID.randomUUID(),
                        conversation, false, null, 9),
                fused("Harmadik teljesen más beszélgetés-emlék.", "chat_turn", UUID.randomUUID(),
                        conversation, false, null, 8),
                fused("Negyedik teljesen más beszélgetés-emlék.", "chat_turn", UUID.randomUUID(),
                        conversation, false, null, 7));

        List<FusedCandidate> selected = selector.select(ranked, 500);

        assertThat(selected).hasSize(2);
    }

    @Test
    void testSelect_shouldKeepConflictPair_whenConflictingContentsAreSimilar() {
        UUID firstId = UUID.randomUUID();
        UUID secondId = UUID.randomUUID();
        List<FusedCandidate> ranked = List.of(
                fused(firstId, "A reggeli kávé javítja az alvást.", "knowledge_fact", firstId,
                        null, true, secondId, 10),
                fused(secondId, "A reggeli kávé nem javítja az alvást.", "knowledge_fact", secondId,
                        null, true, firstId, 9));

        assertThat(selector.select(ranked, 500)).hasSize(2);
    }

    @Test
    void testSelect_shouldKeepExactConflictPair_whenTwoPairsAreInterleaved() {
        UUID firstId = UUID.randomUUID();
        UUID firstPeerId = UUID.randomUUID();
        UUID secondId = UUID.randomUUID();
        UUID secondPeerId = UUID.randomUUID();
        List<FusedCandidate> ranked = List.of(
                fused(firstId, "Első állítás.", "knowledge_fact", firstId, null, true, firstPeerId, 10),
                fused(secondId, "Második állítás.", "knowledge_fact", secondId, null, true, secondPeerId, 9),
                fused(secondPeerId, "Második ellenállítás.", "knowledge_fact", secondPeerId,
                        null, true, secondId, 8),
                fused(firstPeerId, "Első ellenállítás.", "knowledge_fact", firstPeerId,
                        null, true, firstId, 7));

        assertThat(selector.select(ranked, 500))
                .extracting(item -> item.candidate().stableId())
                .containsExactly(firstId, firstPeerId, secondId, secondPeerId);
    }

    @Test
    void testSelect_shouldKeepStandaloneGraphConflict_whenEdgeAlreadyContainsBothSides() {
        FusedCandidate ordinary = fused("Alvás --CONFLICTS--> késői kávé", "journal_entry",
                UUID.randomUUID(), false, 11);
        FusedCandidate edge = fused("Alvás --CONFLICTS--> késői kávé", "knowledge_edge",
                UUID.randomUUID(), null, true, null, 10);

        assertThat(selector.select(List.of(ordinary, edge), 500)).containsExactly(ordinary, edge);
    }

    @Test
    void testRender_shouldStayWithinTokenBudgetAndNeverCutSelectedContent() {
        String content = "Ez egy teljes, rövid emlék.";
        FusedCandidate first = fused(content, "journal_entry", UUID.randomUUID(), false, 10);
        FusedCandidate second = fused("Ez a második elem már nem férhet bele a keretbe.",
                "journal_entry", UUID.randomUUID(), false, 9);
        int budget = (renderer.render(List.of(contextItem(first)), 1000).length() + 3) / 3;
        List<FusedCandidate> selected = selector.select(List.of(first, second), budget);
        List<MemoryContextItem> items = selected.stream().map(this::contextItem).toList();

        String block = renderer.render(items, budget);

        assertThat(block.length()).isLessThanOrEqualTo(budget * 3);
        assertThat(block).contains(content);
        assertThat(block).doesNotContain("már nem férhet");
    }

    @Test
    void testSelect_shouldIncludeRenderedIndicatorLength_whenCheckingExactBudget() {
        LocalDate asOf = LocalDate.of(2026, 9, 5);
        FusedCandidate old = withOccurredOn(fused("Pont a keret szélén lévő emlék.",
                "journal_entry", UUID.randomUUID(), false, 10), asOf.minusDays(400));
        MemoryContextItem oldItem = contextItem(old, asOf.minusDays(400), asOf);
        MemoryContextItem recentItem = contextItem(old, asOf.minusDays(1), asOf);
        int budgetThatFitsOnlyWithoutIndicator = (renderer.render(List.of(recentItem), 500).length() + 3) / 3;

        assertThat(selector.select(List.of(old), budgetThatFitsOnlyWithoutIndicator, asOf)).isEmpty();
        assertThat(renderer.render(List.of(oldItem), budgetThatFitsOnlyWithoutIndicator)).isEmpty();
    }

    /** mezo-r36n9.371: the chat quota shares the 6000-token budget across memory groups. */
    private static final Map<String, Double> CHAT_QUOTAS = Map.of("chat", 0.40, "days", 0.25, "own", 0.20, "periods", 0.15);

    private List<FusedCandidate> ranked(String sourceKind, int count, double topScore) {
        List<FusedCandidate> out = new java.util.ArrayList<>();
        for (int i = 0; i < count; i++) {
            out.add(fused(sourceKind + " egyedi" + i + " tartalom szo" + (i * 7) + " masik" + (i * 13) + " harmadik" + (i * 17),
                    sourceKind, UUID.randomUUID(), false, topScore - i * 0.0001));
        }
        return out;
    }

    private int budgetFor(List<FusedCandidate> sample, int items) {
        int line = renderer.candidateLineLength(sample.getFirst(), null);
        return (MemoryContextRenderer.headerLength() + line * items) / 3 + 1;
    }

    @Test
    void quotaGivesEachGroupItsShareThenSpills() {
        List<FusedCandidate> days = ranked("daily_summary", 20, 0.9);
        List<FusedCandidate> chats = ranked("chat_turn", 10, 0.5);
        List<FusedCandidate> all = new java.util.ArrayList<>(days);
        all.addAll(chats);
        int budget = budgetFor(days, 10);

        List<FusedCandidate> selected = selector.select(all, budget, null, CHAT_QUOTAS, 3);

        long chatCount = selected.stream().filter(c -> "chat_turn".equals(c.candidate().sourceKind())).count();
        assertThat(chatCount).isGreaterThanOrEqualTo(3);
        assertThat(selected).hasSizeGreaterThanOrEqualTo(9);
    }

    @Test
    void unusedShareSpillsToOthers() {
        List<FusedCandidate> days = ranked("daily_summary", 20, 0.9);
        int budget = budgetFor(days, 10);

        assertThat(selector.select(days, budget, null, CHAT_QUOTAS, 3)).hasSizeGreaterThanOrEqualTo(9);
    }

    @Test
    void chatSourceCapThreeForChatAmbient() {
        UUID conversation = UUID.randomUUID();
        List<FusedCandidate> turns = new java.util.ArrayList<>();
        for (int i = 0; i < 5; i++) {
            turns.add(fused("chat egyedi" + i + " szo" + (i * 7) + " masik" + (i * 13), "chat_turn", UUID.randomUUID(),
                    conversation, false, null, 0.9 - i * 0.01));
        }

        assertThat(selector.select(turns, 6000, null, CHAT_QUOTAS, 3)).hasSize(3);
        assertThat(selector.select(turns, 6000, null)).hasSize(2);
    }

    @Test
    void selectedKeepRankOrder() {
        List<FusedCandidate> days = ranked("daily_summary", 6, 0.9);
        List<FusedCandidate> chats = ranked("chat_turn", 6, 0.5);
        List<FusedCandidate> all = new java.util.ArrayList<>(days);
        all.addAll(chats);

        List<FusedCandidate> selected = selector.select(all, budgetFor(days, 6), null, CHAT_QUOTAS, 3);

        assertThat(selected).isSortedAccordingTo(java.util.Comparator.comparingInt(all::indexOf));
    }

    @Test
    void quotaGroupsCoverEveryKind() {
        assertThat(MemoryContextSelector.quotaGroup("chat_turn")).isEqualTo("chat");
        assertThat(MemoryContextSelector.quotaGroup("daily_summary")).isEqualTo("days");
        assertThat(MemoryContextSelector.quotaGroup("weekly_summary")).isEqualTo("periods");
        assertThat(MemoryContextSelector.quotaGroup("monthly_summary")).isEqualTo("periods");
        assertThat(MemoryContextSelector.quotaGroup("journal_entry")).isEqualTo("own");
        assertThat(MemoryContextSelector.quotaGroup("something_new")).isEqualTo("own");
    }

    // ---- Atlas 4.1 (mezo-r36n9.485.12): the planned selection ----

    private static final RecallPlan PLAN = new RecallPlan(20, 8, 220, 10_500, List.of());

    /** {@code count} distinct long memories: 24 own words each, so none is a near duplicate of another. */
    private List<FusedCandidate> longMemories(int count) {
        List<FusedCandidate> all = new java.util.ArrayList<>();
        for (int i = 0; i < count; i++) {
            StringBuilder text = new StringBuilder("Napló");
            for (int w = 0; w < 40; w++) {
                text.append(" szo").append(i).append('x').append(w).append("vegig");
            }
            all.add(fused(text.toString(), "journal_entry", UUID.randomUUID(), false, 100 - i));
        }
        return all;
    }

    private MemoryContextSelector.Selected planned(List<FusedCandidate> ranked, RecallPlan plan) {
        return selector.select(ranked, 12_000, null, CHAT_QUOTAS, 3, plan);
    }

    @Test
    void testSelect_shouldTakeTwentyTheFirstEightWhole_whenPlanned() {
        List<FusedCandidate> ranked = longMemories(45);

        MemoryContextSelector.Selected selected = planned(ranked, PLAN);

        assertThat(selected.selected()).containsExactlyElementsOf(ranked.subList(0, 20));
        assertThat(selected.shortened()).containsExactlyInAnyOrder(8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19);
        assertThat(selected.leftOut()).isTrue();
        String block = renderer.renderPlanned(selected.selected().stream().map(this::contextItem).toList(),
                selected.shortened(), 220, true);
        assertThat(block.length()).isLessThanOrEqualTo(10_500);
        assertThat(block).startsWith("[Hosszú távú memória]\n(Válogatás:");
        String[] lines = block.split("\n");
        assertThat(lines).hasSize(22);
        assertThat(lines[2]).contains("szo0x39vegig").doesNotContain("…");
        assertThat(lines[10]).contains("szo8x0vegig", "… [source=").doesNotContain("szo8x39vegig");
        // the text of a short line, without its label and reference, stays within its bound
        assertThat(lines[10].substring(lines[10].indexOf("Napló"), lines[10].indexOf(" [source=")).length())
                .isLessThanOrEqualTo(220);
    }

    @Test
    void testSelect_shouldStayInsideItsCharacters_whenThePlanIsSmall() {
        MemoryContextSelector.Selected selected = planned(longMemories(45), new RecallPlan(20, 8, 220, 3_000, List.of()));

        String block = renderer.renderPlanned(selected.selected().stream().map(this::contextItem).toList(),
                selected.shortened(), 220, true);
        assertThat(selected.selected()).isNotEmpty();
        assertThat(block.length()).isLessThanOrEqualTo(3_000);
    }

    @Test
    void testSelect_shouldKeepPinnedWholeAndAConflictPairInOneForm_whenPlanned() {
        List<FusedCandidate> ranked = new java.util.ArrayList<>(longMemories(12));
        FusedCandidate pinned = pinned(ranked.removeLast());
        ranked.add(pinned);
        UUID a = UUID.randomUUID();
        UUID b = UUID.randomUUID();
        String tail = " mert ezt mondta magáról egy hosszabb beszélgetésben".repeat(8);
        FusedCandidate left = fused(a, "Teát iszik" + tail, "knowledge_fact", a, null, true, b, 3);
        FusedCandidate right = fused(b, "Kávét iszik" + tail, "knowledge_fact", b, null, true, a, 2);
        ranked.add(left);
        ranked.add(right);

        MemoryContextSelector.Selected selected = planned(ranked, PLAN);

        assertThat(selected.selected()).contains(pinned, left, right);
        assertThat(selected.shortened()).doesNotContain(selected.selected().indexOf(pinned))
                .contains(selected.selected().indexOf(left), selected.selected().indexOf(right));
    }

    @Test
    void testSelect_shouldNotSplitAConflictPair_whenOnlyOnePlaceIsLeft() {
        UUID a = UUID.randomUUID();
        UUID b = UUID.randomUUID();
        List<FusedCandidate> ranked = new java.util.ArrayList<>(longMemories(1));
        ranked.add(fused(a, "Teát iszik reggel", "knowledge_fact", a, null, true, b, 3));
        ranked.add(fused(b, "Kávét iszik reggel", "knowledge_fact", b, null, true, a, 2));

        MemoryContextSelector.Selected selected = planned(ranked, new RecallPlan(2, 8, 220, 10_500, List.of()));

        assertThat(selected.selected()).containsExactly(ranked.getFirst());
        assertThat(selected.leftOut()).isTrue();
    }

    @Test
    void testSelect_shouldLeaveOutOnlyWhatAnotherBlockAlreadySays() {
        FusedCandidate same = fused("Kedden és csütörtökön otthonról dolgozik.", "journal_entry",
                UUID.randomUUID(), false, 9);
        FusedCandidate other = fused("Kedden és szerdán otthonról dolgozik.", "journal_entry",
                UUID.randomUUID(), false, 8);
        RecallPlan plan = new RecallPlan(20, 8, 220, 10_500,
                List.of("(élet) Kedden és csütörtökön otthonról dolgozom, a többi napon az irodában"));

        assertThat(planned(List.of(same, other), plan).selected()).containsExactly(other);
        assertThat(planned(List.of(same, other), PLAN).selected()).containsExactly(same, other);
    }

    /** What is known about somebody else never takes the place of what he said about himself. */
    @Test
    void testSelect_shouldLeaveOutAPersonsFact_onlyWhenTheMemoryNamesThatPerson() {
        FusedCandidate own = fused("Felhasználó: Szeretem a csípős thai ételeket.\nMezo: Értem.",
                "chat_turn", UUID.randomUUID(), false, 9);
        FusedCandidate together = fused("Zalánnal minden kedden úszni járok.", "journal_entry",
                UUID.randomUUID(), false, 8);
        FusedCandidate about = fused("Zalán szereti a csípős thai ételeket.", "journal_entry",
                UUID.randomUUID(), false, 7);
        RecallPlan plan = new RecallPlan(20, 8, 220, 10_500, List.of(), Map.of("Zalán",
                List.of("Szereti a csípős thai ételeket", "Minden kedden úszni jár")));

        assertThat(planned(List.of(own, together, about), plan).selected()).containsExactly(own, together);
    }

    /** A chat turn is his half and Atlas's: his half repeated is enough only when the answer was a bare acknowledgement. */
    @Test
    void testSelect_shouldLeaveOutARepeatedChatTurn_onlyWhenTheAnswerSaidNothing() {
        FusedCandidate acknowledged = fused("Felhasználó: Kedden és csütörtökön otthonról dolgozom.\nMezo: Rendben, értem.",
                "chat_turn", UUID.randomUUID(), false, 9);
        FusedCandidate answered = fused("Felhasználó: Kedden és csütörtökön otthonról dolgozom.\nMezo: Akkor a keddi "
                + "ebédet érdemes hétfőn este előkészíteni, a csütörtökit pedig szerdán, így marad idő sétálni is.",
                "chat_turn", UUID.randomUUID(), false, 8);
        RecallPlan plan = new RecallPlan(20, 8, 220, 10_500, List.of("Kedden és csütörtökön otthonról dolgozik."));

        assertThat(planned(List.of(acknowledged, answered), plan).selected()).containsExactly(answered);
    }

    @Test
    void testRenderPlanned_shouldCarryNoNote_whenNothingWasCut() {
        MemoryContextSelector.Selected selected = planned(longMemories(3), PLAN);

        assertThat(selected.leftOut()).isFalse();
        assertThat(selected.shortened()).isEmpty();
        List<MemoryContextItem> items = selected.selected().stream().map(this::contextItem).toList();
        assertThat(renderer.renderPlanned(items, selected.shortened(), 220, false))
                .isEqualTo(renderer.render(items, 12_000));
    }

    private FusedCandidate pinned(FusedCandidate item) {
        MemoryCandidate c = item.candidate();
        return new FusedCandidate(new MemoryCandidate(c.retriever(), c.candidateKind(), c.stableId(), c.memoryItemId(),
                c.sourceId(), c.sourceKind(), c.label(), c.content(), c.occurredOn(), c.localScore(), true,
                c.conflicting(), c.salience(), c.diversityGroupId(), c.conflictingWithId()), item.score(),
                item.retrieverRanks());
    }

    private FusedCandidate fused(
            String content, String sourceKind, UUID sourceId, boolean conflicting, double finalScore) {
        return fused(content, sourceKind, sourceId, null, conflicting, null, finalScore);
    }

    private FusedCandidate fused(
            String content, String sourceKind, UUID sourceId, UUID diversityGroupId,
            boolean conflicting, UUID conflictingWithId, double finalScore) {
        UUID stableId = UUID.randomUUID();
        return fused(stableId, content, sourceKind, sourceId, diversityGroupId,
                conflicting, conflictingWithId, finalScore);
    }

    private FusedCandidate fused(
            UUID stableId, String content, String sourceKind, UUID sourceId, UUID diversityGroupId,
            boolean conflicting, UUID conflictingWithId, double finalScore) {
        MemoryCandidate candidate = new MemoryCandidate("dense", "memory_item", stableId, stableId,
                sourceId, sourceKind, "Címke", content, LocalDate.of(2026, 9, 1), 1.0,
                false, conflicting, 0.5, diversityGroupId, conflictingWithId);
        ScoreBreakdown score = new ScoreBreakdown(0.01, 0, 0, 0, 0, 0, finalScore);
        return new FusedCandidate(candidate, score, Map.of("dense", 1));
    }

    private MemoryContextItem contextItem(FusedCandidate item) {
        MemoryCandidate candidate = item.candidate();
        return new MemoryContextItem(null, candidate.memoryItemId(), candidate.sourceId(),
                candidate.sourceKind(), candidate.label(), candidate.content(), candidate.occurredOn(),
                renderer.indicator(candidate, LocalDate.of(2026, 9, 5)), item.score());
    }

    private MemoryContextItem contextItem(FusedCandidate item, LocalDate occurredOn, LocalDate asOf) {
        MemoryCandidate original = item.candidate();
        MemoryCandidate dated = new MemoryCandidate(original.retriever(), original.candidateKind(),
                original.stableId(), original.memoryItemId(), original.sourceId(), original.sourceKind(),
                original.label(), original.content(), occurredOn, original.localScore(), original.pinned(),
                original.conflicting(), original.salience(), original.diversityGroupId(), original.conflictingWithId());
        return new MemoryContextItem(null, dated.memoryItemId(), dated.sourceId(), dated.sourceKind(),
                dated.label(), dated.content(), dated.occurredOn(), renderer.indicator(dated, asOf), item.score());
    }

    private FusedCandidate withOccurredOn(FusedCandidate item, LocalDate occurredOn) {
        MemoryCandidate original = item.candidate();
        MemoryCandidate dated = new MemoryCandidate(original.retriever(), original.candidateKind(),
                original.stableId(), original.memoryItemId(), original.sourceId(), original.sourceKind(),
                original.label(), original.content(), occurredOn, original.localScore(), original.pinned(),
                original.conflicting(), original.salience(), original.diversityGroupId(), original.conflictingWithId());
        return new FusedCandidate(dated, item.score(), item.retrieverRanks());
    }
}
