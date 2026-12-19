package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;

/** The fake model of the deterministic tier: extraction from the {@link AtlasScriptBook}, everything else fake. */
public class AtlasScriptedLlm extends FakeCompanionLlm {

    private final AtlasScriptBook book;

    public AtlasScriptedLlm(AtlasScriptBook book) {
        this.book = book;
    }

    @Override
    public String complete(String systemPrompt, String message) {
        String scripted = book.answer(systemPrompt, message);
        return scripted != null ? scripted : super.complete(systemPrompt, message);
    }

    /** Atlas 3.2: the merge judge's call is where a scripted owner correction lands (the stale-input race). */
    @Override
    public String completeSmart(String systemPrompt, String message) {
        if (systemPrompt != null
                && systemPrompt.startsWith(io.mrkuhne.mezo.feature.companion.service.merge.FactMergeJudge.MARKER)) {
            book.judgeAsked();
        }
        return super.completeSmart(systemPrompt, message);
    }
}
