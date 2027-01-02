package io.mrkuhne.mezo.feature.companion.tools;

import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.feature.companion.service.PersonalMemorySearchService;
import io.mrkuhne.mezo.feature.lifelog.ai.DerivedOperation;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class FeedContextTools {
    public static final String AS_OF_DATE = "feedAsOfDate";
    /** The label of the message the lookup is made for, so its cost lands there. */
    public static final String CALLER = "feedCaller";
    private final PersonalMemorySearchService memory;
    private final SensitivityGate gate;
    /** Atlas 1.4 (trust-fence): recalled memory returned by the tool is fenced; off = unchanged text. */
    private final io.mrkuhne.mezo.feature.companion.memory.service.MemoryFence memoryFence;

    @Tool(name = "search_personal_memory", description = "Kapcsolódó személyes emlékek és korábbi beszélgetések keresése. "
            + "query: kötelező önálló témaleírás. Használd, amikor az esemény korábbi megbeszéléshez, "
            + "élethelyzethez vagy más területhez kapcsolódhat. Dátumozott kivonat és forrásazonosító, "
            + "nem friss mérés vagy bizonyított ok; eredeti forrás: read_personal_records(source,id).")
    public String searchMemory(@ToolParam(description = "Önállóan érthető keresőkérdés") String query, ToolContext ctx) {
        if (query == null || query.isBlank()) return "Adj meg keresőkérdést.";
        var date = (LocalDate) ctx.getContext().getOrDefault(AS_OF_DATE, LocalDate.now());
        var caller = (LlmCallContext) ctx.getContext().getOrDefault(CALLER, LlmCallContext.UNBOUND);
        var result = memory.search(ToolContexts.userId(ctx), null, query, List.of(), date,
                caller.derived(DerivedOperation.MEMORY_READ), gate.proactive());
        var audit = ToolContexts.audit(ctx);
        result.refs().forEach(r -> audit.addRef(r.kind(), r.id(), r.label()));
        audit.addRecalled(result.recalled());
        String text = result.memoriesBlock();
        // Legacy facts have no dates: leave them for explicit source reads instead of presenting them as current.
        return text.isBlank() ? ToolText.NO_DATA : memoryFence.wrap("Emlékek", text);
    }
}
