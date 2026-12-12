package io.mrkuhne.mezo.feature.chataction.tools;

import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionHandler;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionHandlers;
import io.mrkuhne.mezo.feature.chataction.service.EntryChoice;
import io.mrkuhne.mezo.feature.chataction.service.OpenCards;
import io.mrkuhne.mezo.feature.chataction.service.PlanDraft;
import io.mrkuhne.mezo.feature.companion.port.ChatActionDraft;
import io.mrkuhne.mezo.feature.companion.port.ChatActionPort;
import io.mrkuhne.mezo.feature.companion.tools.ConversationContextTools;
import io.mrkuhne.mezo.feature.companion.tools.ToolContexts;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import io.mrkuhne.mezo.techcore.message.UserMessages;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.stereotype.Component;

/** Checks a proposed card and puts it into the turn; what it returns is what the answering call reads. */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class ActionDrafter {

    private final ChatActionHandlers handlers;
    private final UserMessages messages;
    private final OpenCards openCards;

    public String draft(ToolContext context, String type, Map<String, Object> input, Boolean correction) {
        ChatActionHandler handler = handlers.require(type);
        Map<String, Object> payload;
        try {
            UUID owner = ToolContexts.userId(context);
            if (Boolean.TRUE.equals(correction) && handler.keepsPrevious()
                && context.getContext().get(ConversationContextTools.CONVERSATION_ID) instanceof UUID conversation) {
                input.put(PlanDraft.PREVIOUS, openCards.newest(owner, conversation, type));
            }
            payload = handler.prepare(owner, input);
        } catch (SystemRuntimeErrorException e) {
            if (e.getStatus().is5xxServerError()) {
                return "[NEM SIKERÜLT] A kártya most nem készült el. Mondd meg őszintén, és ajánld fel, hogy próbálja újra.";
            }
            return refusal(e);
        }
        ToolContexts.audit(context).addProposal(new ChatActionDraft(type, payload, Boolean.TRUE.equals(correction)));
        return ChatActionPort.READY_MARKER + " " + handler.line(payload);
    }

    private String refusal(SystemRuntimeErrorException e) {
        SystemMessage first = e.getMessages().isEmpty() ? null : e.getMessages().getFirst();
        if (first != null && first.getFieldName() != null) {
            return "[HIÁNYZIK] Nem készült kártya: hiányzik vagy nem érvényes ez az adat: " + first.getFieldName()
                + ("dayBalance".equals(first.getFieldName()) ? " (milyen napja volt összességében, 1–10)." : ".");
        }
        String options = e instanceof EntryChoice choice && !choice.getOptions().isEmpty()
            ? " Ezek vannak: " + String.join("; ", choice.getOptions()) + "." : "";
        return "[NEM LEHET] Nem készült kártya: " + messages.text(e.getMessage()) + options;
    }
}
