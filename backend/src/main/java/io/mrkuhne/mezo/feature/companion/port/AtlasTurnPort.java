package io.mrkuhne.mezo.feature.companion.port;

import io.mrkuhne.mezo.api.dto.AtlasResponse;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.regex.Pattern;
import org.springframework.ai.tool.ToolCallback;

/**
 * Atlas typed answers as the chat turn sees them (mezo-r36n9.420) — consumer-owned port (ADR 0012), modelled on
 * {@link ChatActionPort}: the atlas feature supplies the adapter, so companion never depends on it. No bean = the
 * feature is off and the turn is exactly the one it was.
 *
 * <p>The model only says WHAT to show ({@code show_view}); the server reads every number from the owner's data.
 */
public interface AtlasTurnPort {

    /** Opens the tool's successful result — the answering call reads it in the turn's context. */
    String READY_MARKER = "[NÉZET KÉSZ]";

    /** Every marker the view tool writes. */
    Pattern MARKER = Pattern.compile("[ \\t]*\\[(NÉZET KÉSZ|NÉZET HIBA)][ \\t]*");

    /** The tools every Atlas capability offers the turn (the view tool among them), not yet wrapped for the audit. */
    List<ToolCallback> tools();

    /** A short paragraph for the turn's VOLATILE context (never the cached system prompt); {@code ""} when none. */
    String turnGuidance(UUID owner, String userMessage);

    /** Saves the turn's view under the answer (in the caller's transaction); {@code null} when the turn made none. */
    AtlasResponse store(UUID owner, UUID conversationId, UUID messageId, List<Object> drafts);

    /** The views of these answers, by message id; a message without one is absent. */
    Map<UUID, AtlasResponse> forMessages(UUID owner, Collection<UUID> messageIds);

    /** The answer without the tool's own markers, should the model copy one. */
    String withoutMarkers(String answer);
}
