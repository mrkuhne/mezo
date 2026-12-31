package io.mrkuhne.mezo.feature.companion.tools;

import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.feature.companion.CharacterPromptSource;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.config.ConversationProperties;
import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.service.PersonalMemorySearchService;
import io.mrkuhne.mezo.feature.companion.reflection.service.ReflectionPromptBlock;
import io.mrkuhne.mezo.feature.companion.repository.AiConversationRepository;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.service.ContextSnapshotAssembler;
import io.mrkuhne.mezo.feature.companion.service.ConversationHistory;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.companion.service.PeopleSnapshotBlock;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Component;

/** On-demand context, memory and history. Identity and conversation come only from the server. */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class ConversationContextTools {
    public static final String CONVERSATION_ID = "conversationId";
    public static final String HISTORY = "history";
    private final ContextSnapshotAssembler snapshot;
    private final KnowledgeFactService facts;
    private final PeopleSnapshotBlock people;
    private final ObjectProvider<CharacterPromptSource> character;
    private final ObjectProvider<ReflectionPromptBlock> reflection;
    private final PersonalMemorySearchService memory;
    private final AiMessageRepository messages;
    private final AiConversationRepository conversations;
    private final ConversationHistory historyRenderer;
    private final ConversationProperties properties;
    private final CompanionProperties companionProperties;
    /** Boop B3 (mezo-r36n9.13): scope=today is the owner's day, not the server's. */
    private final OwnerToday ownerToday;
    private final AtlasMemoryProperties atlas;
    private final SensitivityGate gate;
    private final io.mrkuhne.mezo.feature.companion.service.ToolEvidenceCutoff toolEvidenceCutoff;
    private final io.mrkuhne.mezo.feature.companion.memory.service.MemoryFence memoryFence;

    @Tool(name = "get_personal_context", description = "Személyes háttér rövid, korlátozott összefoglalója; nem a teljes adattár. "
            + "scope=facts (alapértelmezés): megerősített tények — ezek MÁR a kontextusodban vannak "
            + "(MEGERŐSÍTETT TÉNYEK blokk), csak akkor kérd le, ha a blokkot nem látod; people: ismert emberek és kapcsolatuk; "
            + "character: tárolt karakterleírás; reflections: nyitott észrevételek; today: aktuális "
            + "egészség/nap állapotösszesítő. Használd, amikor a kérdéshez ez a személyes háttér kell. "
            + "Teljes tények/emberek/részletek: read_personal_records(source=knowledge_fact|person|mention|character_dimension). A többi forrás: list_personal_sources.")
    public String personalContext(@ToolParam(required = false, description =
            "facts (alapértelmezés), people, character, reflections vagy today") String scope, ToolContext ctx) {
        UUID user = ToolContexts.userId(ctx);
        OpenAreas areas = gate.forTool(ctx, null); // Atlas 4.2
        String result = switch (scope == null ? "facts" : scope) {
            case "facts" -> facts.renderPromptBlock(user, areas);
            case "people" -> people.render(user, LocalDate.now(), areas);
            case "character" -> character.getIfAvailable() == null ? "" : character.getObject().render(user, areas);
            case "reflections" -> reflection.getIfAvailable() == null ? "" : reflection.getObject().render(user, areas);
            case "today" -> snapshot.render(AiFeature.CHAT, user, ownerToday.today(), areas);
            default -> "Ismeretlen scope. Használható: facts, people, character, reflections, today.";
        };
        // Atlas 1.4 (trust-fence): stored memory returned by a tool is fenced like the prompt's blocks
        return result.isBlank() ? ToolText.NO_DATA : memoryFence.wrap("Személyes háttér", result);
    }

    @Tool(name = "search_personal_memory", description = "Témához kapcsolódó hosszú távú emlékek, "
            + "tények és kapcsolatok keresése. query: önállóan érthető keresőkérdés, kötelező. "
            + "Használd, amikor korábbi élmény, beszélgetés, ember vagy személyes háttér felidézése segít. "
            + "Releváns kivonatokat és forrásazonosítókat ad; nem teljes adatbázis és nem friss mérés. A teljes eredetihez read_personal_records(source,id), szükség esetén contentOffset folytatással.")
    @SuppressWarnings("unchecked")
    public String searchMemory(@ToolParam(description = "Önálló témaleírás az előzmények alapján") String query,
            ToolContext ctx) {
        if (query == null || query.isBlank()) {
            return "Adj meg keresőkérdést.";
        }
        UUID conversation = (UUID)ctx.getContext().get(CONVERSATION_ID);
        List<CompanionLlm.Turn> history = (List<CompanionLlm.Turn>)ctx.getContext().getOrDefault(HISTORY, List.of());
        var payload = memory.search(ToolContexts.userId(ctx), conversation, query, history,
                LocalDate.now(), LlmCallContext.of(AiFeature.CHAT, "memory_read"), gate.forTool(ctx, query));
        var audit = ToolContexts.audit(ctx);
        payload.refs().forEach(ref -> audit.addRef(ref.kind(), ref.id(), ref.label()));
        audit.addRecalled(payload.recalled());
        String result = payload.factsBlock() + payload.memoriesBlock();
        return result.isBlank() ? ToolText.NO_DATA : memoryFence.wrap("Emlékek", result);
    }

    @Tool(name = "get_conversation_history", description = "A JELENLEGI beszélgetés tárolt üzeneteinek "
            + "lapozható olvasása, régi eszközadatokkal, időbélyeggel. page=0 a legújabb oldal "
            + "(alapértelmezés); nagyobb page régebbi, messageOffset=0 az üzenetszöveg eleje. "
            + "Használd, amikor egy korábbi részlet kiesett az előzményből vagy a szöveg levágott. "
            + "A válasz jelzi a további oldalt és szöveget; másik beszélgetést nem ér el.")
    public String conversationHistory(
            @ToolParam(required = false, description = "Oldalszám 0-tól; nagyobb = régebbi") Integer page,
            @ToolParam(required = false, description = "Karaktereltolás a hosszú üzenetekben, alapértelmezés 0") Integer messageOffset,
            ToolContext ctx) {
        UUID user = ToolContexts.userId(ctx);
        UUID conversation = (UUID)ctx.getContext().get(CONVERSATION_ID);
        if (conversation == null || conversations.findByIdAndCreatedByAndDeletedFalse(conversation, user).isEmpty()) {
            return ToolText.NO_DATA;
        }
        int index = page == null ? 0 : Math.max(0, page);
        int offset = messageOffset == null ? 0 : Math.max(0, messageOffset);
        int resultBudget = memoryFence.room(Math.min(properties.resultMaxChars(),
                companionProperties.turn().answerer().outcomeMaxCharsPerResult()));
        // Budget room for header/footer and at least 100 body characters plus row metadata.
        int pageSize = Math.min(properties.historyPageSize(), Math.max(1, (resultBudget - 200) / 250));
        if (index > Integer.MAX_VALUE / pageSize) {
            return "Az oldalszám túl nagy.";
        }
        // Atlas 1.3 (forget-v2): the paged history read hides forgotten turns exactly like the model's window;
        // Atlas 1.4 (tool-parity): the tool applies the window's visibility whatever forget-v2 says
        var rows = atlas.forgetV2() || atlas.toolParity()
                ? messages.historyForModel(conversation, user, PageRequest.of(index, pageSize))
                : messages.findByConversationIdAndCreatedByAndDeletedFalseOrderByCreatedAtDesc(
                        conversation, user, PageRequest.of(index, pageSize));
        StringBuilder result = new StringBuilder("Beszélgetési előzmény; page=" + index + "\n");
        // Leave room for timestamps, roles and continuation instructions inside the tool's
        // result budget; every message on a page remains reachable via messageOffset.
        int messageCap = Math.min(properties.historyMessageMaxChars(),
                Math.max(100, (resultBudget - 200) / pageSize - 150));
        java.time.Instant evidenceCutoff = toolEvidenceCutoff.forOwner(user); // Atlas 1.4, null when off
        for (var row : rows.reversed()) {
            String text = historyRenderer.render(row, evidenceCutoff);
            String rest = text.substring(Math.min(offset, text.length()));
            result.append(row.getCreatedAt()).append(' ').append(row.getRole()).append(": ")
                    .append(ConversationHistory.clip(rest, messageCap)).append('\n');
            if (rest.length() > messageCap) {
                result.append("Folytatás: messageOffset=").append((long)offset + messageCap
                        - ConversationHistory.CLIPPED.length()).append('\n');
            }
        }
        return memoryFence.wrap("Beszélgetési előzmény", result.append(rows.size() < pageSize ? "Nincs régebbi oldal."
                : "Régebbi oldal: page=" + (index + 1)).toString());
    }
}
