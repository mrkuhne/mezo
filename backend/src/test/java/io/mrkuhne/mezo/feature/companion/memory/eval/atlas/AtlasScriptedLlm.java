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
}
