package io.mrkuhne.mezo.feature.companion.tools;

import org.springframework.ai.chat.model.ToolContext;

import java.util.UUID;

/**
 * Keys + typed accessors for the per-turn Spring AI ToolContext. The user id ALWAYS comes from
 * here (JWT principal via ChatService), never from model-provided args — ownership scoping is
 * structural (spec §5).
 */
public final class ToolContexts {

    public static final String USER_ID = "userId";
    public static final String AUDIT = "audit";

    /** Atlas 4.2: set where Atlas writes a message by itself — no question opens an area for its tools. */
    public static final String STARTED_BY_ATLAS = "startedByAtlas";

    /** Set for the council's judges: record pages without bookkeeping fields, so more rows fit (mezo-r36n9.573). */
    public static final String COMPACT_RECORDS = "compactRecords";

    private ToolContexts() {
    }

    public static UUID userId(ToolContext ctx) {
        return (UUID) ctx.getContext().get(USER_ID);
    }

    /** The conversation the call belongs to; {@code null} outside one. */
    public static UUID conversationId(ToolContext ctx) {
        return ctx.getContext().get(ConversationContextTools.CONVERSATION_ID) instanceof UUID id ? id : null;
    }

    public static boolean startedByAtlas(ToolContext ctx) {
        return Boolean.TRUE.equals(ctx.getContext().get(STARTED_BY_ATLAS));
    }

    public static boolean compactRecords(ToolContext ctx) {
        return Boolean.TRUE.equals(ctx.getContext().get(COMPACT_RECORDS));
    }

    public static ToolCallAudit audit(ToolContext ctx) {
        return (ToolCallAudit) ctx.getContext().get(AUDIT);
    }
}
