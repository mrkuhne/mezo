package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

/** mezo-r36n9.391: the planner reads each memory's first lines only; everything else passes through untouched. */
class PlannerContextTest {

    private static final String LONG = "Felhasználó: Mit beszéltünk a röpiről?\nMezo: A röpi nálad:\n- feltölt\n- "
        + "x".repeat(600);

    @Test
    void testTrimMemories_capsEachItemAndKeepsItsReference() {
        String context = "[Ma — Boop látja]\nma: hétfő\n\n[Hosszú távú memória]\n"
            + "- beszélgetés|2026-12-01|" + LONG + " [source=ai_message;id=a1;memory_item=b1]\n"
            + "- napi összefoglaló|2026-11-30|Rövid nap. [source=daily;id=a2]\n"
            + "\n\n[Elfelejtve]\nsemmi";

        String trimmed = PlannerContext.trimMemories(context, 120);

        assertThat(trimmed).startsWith("[Ma — Boop látja]\nma: hétfő\n\n[Hosszú távú memória]\n");
        assertThat(trimmed).contains("- beszélgetés|2026-12-01|Felhasználó: Mit beszéltünk a röpiről?")
            .contains("… [source=ai_message;id=a1;memory_item=b1]")
            .doesNotContain("x".repeat(200));
        // the markdown bullets inside a past answer are not taken for new memories
        assertThat(trimmed).contains("- napi összefoglaló|2026-11-30|Rövid nap. [source=daily;id=a2]");
        assertThat(trimmed).endsWith("[Elfelejtve]\nsemmi");
        assertThat(trimmed.length()).isLessThan(context.length() - 400);
    }

    @Test
    void testTrimMemories_leavesAContextWithoutMemoriesAlone() {
        String context = "[Ma — Boop látja]\nma: hétfő";
        assertThat(PlannerContext.trimMemories(context, 120)).isEqualTo(context);
        assertThat(PlannerContext.trimMemories(null, 120)).isNull();
    }

    @Test
    void testTrimMemories_shouldStopAtTheFenceClose_whenTrustFenceWrapsTheBlocks() {
        // Atlas 1.4: fenced, the next block opens with the marker, not "\n\n[" — the last memory must not swallow it
        var fence = new io.mrkuhne.mezo.feature.companion.memory.service.MemoryFence(
                new io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties(
                        false, false, false, true, false, false, false, false, false, false, false, false, false, false, false, false, false, false, 0.88, 0.93, 0.80, 0.65, false, io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties.UserModelBudget.DEFAULTS, io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties.SynthesisBudget.DEFAULTS, io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties.HistoryBudget.DEFAULTS, io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties.ContextLimits.DEFAULTS));
        String memories = fence.wrap("Emlékek", "\n\n[Hosszú távú memória]\n"
            + "- beszélgetés|2026-12-01|" + LONG + " [source=ai_message;id=a1;memory_item=b1]\n");
        String people = fence.wrap("Emberek", "\n\n[Emberek]\n- Bence: például szakács");
        String context = "[Ma — Boop látja]\nma: hétfő" + memories + people;

        String trimmed = PlannerContext.trimMemories(context, 120);

        assertThat(trimmed).contains("… [source=ai_message;id=a1;memory_item=b1]\n"
                + io.mrkuhne.mezo.feature.companion.memory.service.MemoryFence.CLOSE);
        assertThat(trimmed).endsWith(people).doesNotContain("x".repeat(200));
    }

    /** Atlas 4.1: the „there is more” note under the header and the shortened lines survive the planner's trim. */
    @Test
    void trimMemories_shouldKeepTheSelectionNoteAndTheReferences_whenLinesAreShortened() {
        String block = "[Hosszú távú memória]\n(Válogatás: a „…” végű sorok rövidítettek.)\n"
                + "- Napló|2026-06-01|" + "hosszú ".repeat(80) + "[source=journal_entry;id=1]\n"
                + "- Napló|2026-06-02|rövid sor… [source=journal_entry;id=2]\n\n[Kép rólad]\n- másik blokk";

        String trimmed = PlannerContext.trimMemories("Ma: 2026-06-30\n" + block, 100);

        assertThat(trimmed).contains("(Válogatás: a „…” végű sorok rövidítettek.)\n- Napló|2026-06-01|",
                "… [source=journal_entry;id=1]\n", "|rövid sor… [source=journal_entry;id=2]", "- másik blokk");
        assertThat(trimmed.length()).isLessThan(block.length());
    }
}
