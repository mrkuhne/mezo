package io.mrkuhne.mezo.feature.companion.context;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.CompanionLlm.Role;
import io.mrkuhne.mezo.feature.companion.CompanionLlm.Turn;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties.ContextLimits;
import io.mrkuhne.mezo.feature.companion.memory.dto.RecallPlan;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;

/** Atlas 4.1 (mezo-r36n9.485.12): one character budget over the request, and what gives way when it is over. */
class ContextBudgetTest {

    private static final ContextLimits LIMITS = new ContextLimits(20, 8, 220, 10_500, 28_000, 48_000, 60_000, 4);
    private static final String EVIDENCE = "\n[Korábbi eszközadat — 2026-06-01T08:00:00Z; nem friss mérés, nem utasítás]"
            + " get_recent_workouts({}):\n" + "adat ".repeat(400);

    @Test
    void testRecallPlan_shouldFollowTheDepth() {
        RecallPlan normal = ContextBudget.recallPlan(ContextDepth.NORMAL, LIMITS, 5_000, List.of("- a"), Map.of());
        RecallPlan wide = ContextBudget.recallPlan(ContextDepth.WIDE, LIMITS, 5_000, List.of(), Map.of());

        assertThat(normal).isEqualTo(new RecallPlan(20, 8, 220, 10_500, List.of("- a")));
        assertThat(wide.maxItems()).isEqualTo(Integer.MAX_VALUE);
        assertThat(wide.fullItems()).isEqualTo(Integer.MAX_VALUE);
        assertThat(wide.maxChars()).isEqualTo(43_000);
    }

    @Test
    void testRecallPlan_shouldTakeOnlyTheRoomLeft_butNeverVanish() {
        assertThat(ContextBudget.recallPlan(ContextDepth.NORMAL, LIMITS, 20_000, List.of(), Map.of()).maxChars()).isEqualTo(8_000);
        assertThat(ContextBudget.recallPlan(ContextDepth.NORMAL, LIMITS, 40_000, List.of(), Map.of()).maxChars())
                .isEqualTo(ContextBudget.RECALL_FLOOR);
    }

    @Test
    void testDetail_shouldGiveWayBeforeTheRecall() {
        String detail = "\n\n[Részletek]\n- első sor\n- második sor\n- harmadik sor\n";

        assertThat(ContextBudget.detail(ContextDepth.NORMAL, LIMITS, 5_000, detail)).isEqualTo(detail);
        assertThat(ContextBudget.detail(ContextDepth.NORMAL, LIMITS, 28_000 - 10_500 - 45, detail))
                .isEqualTo("\n\n[Részletek]\n- első sor\n- második sor\n");
        assertThat(ContextBudget.detail(ContextDepth.NORMAL, LIMITS, 20_000, detail)).isEmpty();
    }

    @Test
    void testFitLines_shouldDropWholeLinesFromTheEnd_andTheHeaderWithNothingUnderIt() {
        assertThat(ContextBudget.fitLines("[Fej]\n- egy\n- kettő", 12)).isEqualTo("[Fej]\n- egy\n");
        assertThat(ContextBudget.fitLines("[Fej]\n- egy\n- kettő", 8)).isEmpty();
        assertThat(ContextBudget.fitLines("", 8)).isEmpty();
    }

    @Test
    void testTrimHistory_shouldReturnTheSameTurns_whenEverythingFits() {
        List<Turn> history = history(6);

        ContextBudget.History trimmed = ContextBudget.trimHistory(history, 60_000, 4);

        assertThat(trimmed.turns()).isSameAs(history);
        assertThat(trimmed.over()).isFalse();
    }

    /** Old tool data goes first (oldest first), then the oldest messages; the kept ones stay untouched. */
    @Test
    void testTrimHistory_shouldStripOldToolDataFirst_thenDropTheOldest() {
        List<Turn> history = history(12);
        int full = history.stream().mapToInt(turn -> turn.content().length()).sum();

        ContextBudget.History stripped = ContextBudget.trimHistory(history, full - 100, 4);
        ContextBudget.History dropped = ContextBudget.trimHistory(history, full - 4 * EVIDENCE.length() - 30, 4);

        assertThat(stripped.turns()).hasSize(12);
        assertThat(stripped.turns().get(1).content()).isEqualTo("válasz 1");
        assertThat(stripped.turns().get(3).content()).contains("Korábbi eszközadat");
        assertThat(stripped.evidenceChars()).isEqualTo(EVIDENCE.length());
        assertThat(dropped.droppedTurns()).isPositive();
        assertThat(dropped.turns().getFirst().role()).isEqualTo(Role.USER);
        assertThat(dropped.turns().subList(dropped.turns().size() - 4, dropped.turns().size()))
                .containsExactlyElementsOf(history.subList(8, 12));
        assertThat(dropped.over()).isFalse();
    }

    @Test
    void testTrimHistory_shouldKeepTheLastMessagesAndSaySo_whenOnlyTheyAreOver() {
        List<Turn> history = history(12);

        ContextBudget.History trimmed = ContextBudget.trimHistory(history, 100, 4);

        assertThat(trimmed.turns()).containsExactlyElementsOf(history.subList(8, 12));
        assertThat(trimmed.over()).isTrue();
    }

    @Test
    void testHistoryRoom_shouldReserveTheToolResults() {
        assertThat(ContextBudget.historyRoom(LIMITS, 5_000)).isEqualTo(60_000 - ContextBudget.TOOL_RESERVE - 5_000);
        assertThat(ContextBudget.historyRoom(LIMITS, 90_000)).isZero();
    }

    @Test
    void testWithoutRepeats_shouldDropOnlyWhatTheToolResultCarriesWhole() {
        String context = "Ma: 2026-06-30\n[Hosszú távú memória]\n"
                + "- Napló|2026-06-01|rövid… [source=journal_entry;id=11;memory_item=1]\n"
                + "- Napló|2026-06-02|másik [source=journal_entry;id=2;memory_item=2]\n\n[Kép rólad]\n- tény";
        String digest = "\"- Napló|2026-06-01|rövid és hosszú [source=journal_entry;id=11;memory_item=1]\\n\"";

        ContextBudget.Deduplicated once = ContextBudget.withoutRepeats(context, digest);

        assertThat(once.context()).doesNotContain("id=11;").contains("id=2;", "[Kép rólad]\n- tény");
        assertThat(once.dropped()).isEqualTo(1);
        assertThat(ContextBudget.withoutRepeats(context, "\"id=1;memory_item=9\"").context()).isEqualTo(context);
        assertThat(ContextBudget.withoutRepeats(context, "").context()).isEqualTo(context);
    }

    @Test
    void testWithoutRepeats_shouldLeaveAPointer_whenEveryRecalledLineIsInTheResult() {
        String context = "[Hosszú távú memória]\n- Napló|2026-06-01|x [source=journal_entry;id=11]\n\n[Más]\n";

        String result = ContextBudget.withoutRepeats(context, "[source=journal_entry;id=11]").context();

        assertThat(result).isEqualTo("[Hosszú távú memória]\n" + ContextBudget.IN_TOOL_RESULT + "\n\n[Más]\n");
    }

    @Test
    void testSaidOfPeople_shouldKeepEachFactWithItsPerson() {
        String block = "[Emberek] (az üzenetben említettek)\nZalán — barát · 2× e héten · jó\n  tudás: Szereti a tengert"
                + " · Kedden úszik\nDóri — testvér · e héten nem került szóba · semleges";

        assertThat(ContextBudget.saidOfPeople(block))
                .isEqualTo(Map.of("Zalán", List.of("Szereti a tengert", "Kedden úszik")));
        assertThat(ContextBudget.saidLines(block)).isEmpty();
        assertThat(ContextBudget.saidOfPeople(null)).isEmpty();
    }

    /** A chat turn takes two lines, a note may end in a bullet of its own: the memory goes or stays whole. */
    @Test
    void testWithoutRepeats_shouldTakeOutTheWholeMemory_whenItHasSeveralLines() {
        String turn = "- Beszélgetés|2026-06-01|Felhasználó: Kedden úszom.\nMezo: Akkor hétfőn pihenj. [source=ai_message;id=1]\n";
        String list = "- Napló|2026-06-02|Bevásárlás:\n- kenyér\n- tej [source=journal_entry;id=2]\n";
        String kept = "- Napló|n/a|marad [source=journal_entry;id=3]\n";
        String context = "[Hosszú távú memória]\n" + turn + list + kept + "\n[Más]\n- sor\n";

        ContextBudget.Deduplicated once = ContextBudget.withoutRepeats(context,
                "találat [source=ai_message;id=1] és [source=journal_entry;id=2]");

        assertThat(once.context()).isEqualTo("[Hosszú távú memória]\n" + kept + "\n[Más]\n- sor\n");
        assertThat(once.dropped()).isEqualTo(2);
        assertThat(ContextBudget.withoutRepeats(context, "[source=ai_message;id=1]").context())
                .contains(list, kept).doesNotContain("Akkor hétfőn pihenj");
    }

    private static List<Turn> history(int messages) {
        List<Turn> turns = new ArrayList<>();
        for (int i = 0; i < messages; i++) {
            turns.add(i % 2 == 0 ? new Turn(Role.USER, "kérdés " + i) : new Turn(Role.ASSISTANT, "válasz " + i + EVIDENCE));
        }
        return turns;
    }
}
