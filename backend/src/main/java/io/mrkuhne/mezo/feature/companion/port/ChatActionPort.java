package io.mrkuhne.mezo.feature.companion.port;

import io.mrkuhne.mezo.api.dto.ChatAction;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.regex.Pattern;
import java.util.stream.Collectors;
import org.springframework.ai.tool.ToolCallback;

/**
 * Boop's action cards as the chat turn sees them (mezo-r36n9.407) — consumer-owned port (ADR 0012): the chataction
 * feature supplies the adapter and knows the domains, so companion never depends on it. No bean = the feature is off
 * and the turn is exactly the read-only one it was.
 *
 * <p>The AI only PROPOSES: a {@code propose_*} tool checks and drafts, {@link #store} saves the cards with the
 * answer, and only the owner's tap (a request of its own) writes anything.
 */
public interface ChatActionPort {

    /** Name prefix of every proposing tool; the turn loop treats these steps as proposals, not look-ups. */
    String TOOL_PREFIX = "propose_";

    /** Opens a proposing tool's successful result — the answering call reads it in the turn's context. */
    String READY_MARKER = "[KÁRTYA KÉSZ]";

    /** Every marker a card tool or the context block writes. */
    Pattern MARKER = Pattern.compile(
        "[ \\t]*\\[(KÁRTYA KÉSZ|ELVÉGEZVE A KÁRTYÁN|HIÁNYZIK|NEM LEHET|NEM SIKERÜLT)][ \\t]*");

    /** Opens a line of {@link #contextBlock} about a card the owner did tap. */
    String DONE_MARKER = "[ELVÉGEZVE A KÁRTYÁN]";

    /**
     * The answer without the prompt's own markers, should the model copy one: a line that opens with a marker goes
     * (the card says the same), a marker inside a sentence is cut out.
     */
    static String withoutMarkers(String answer) {
        if (answer == null || !MARKER.matcher(answer).find()) {
            return answer;
        }
        String kept = answer.lines().filter(line -> !MARKER.matcher(line).lookingAt())
            .collect(Collectors.joining("\n"));
        return MARKER.matcher(kept.isBlank() ? answer : kept).replaceAll(" ").strip();
    }

    /** The proposing tools of the enabled card types, not yet wrapped for the audit. */
    List<ToolCallback> tools();

    /** Saves the turn's drafts under the answer (in the caller's transaction); returns them as cards. */
    List<ChatAction> store(UUID owner, UUID conversationId, UUID messageId, List<ChatActionDraft> drafts);

    /** The cards of these answers, by message id; a message without cards is absent. */
    Map<UUID, List<ChatAction>> forMessages(UUID owner, Collection<UUID> messageIds);

    /** The conversation's recent cards and their state, for the prompt; {@code ""} without one. */
    String contextBlock(UUID owner, UUID conversationId);
}
