package io.mrkuhne.mezo.feature.companion.repository;

import java.time.OffsetDateTime;
import java.util.Collection;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

/**
 * mezo-r36n9.315: the caller's chat messages and conversation titles matched as an accent- and case-insensitive
 * fragment ({@code unaccent} + {@code lower}), plus the lookups the meaning part needs. Owner-scoped, skips deleted
 * messages and conversations. At today's volume a sequential scan is fine (36 conversations, 154 messages).
 */
@Repository
@RequiredArgsConstructor
public class ChatSearchQuery {

    public record MessageRow(UUID messageId, UUID conversationId, String conversationTitle, String role,
                             OffsetDateTime at, String content) {}

    public record TitleRow(UUID conversationId, String title, OffsetDateTime at) {}

    private static final String VISIBLE = """
        from ai_message m
        join ai_conversation c on c.id = m.conversation_id and c.created_by = :user and c.is_deleted = false
        where m.created_by = :user and m.is_deleted = false and m.role in ('user', 'assistant')
        """;

    private static final String SELECT = """
        select m.id as message_id, m.conversation_id, c.title as conversation_title, m.role, m.created_at, m.content
        """;

    private static final RowMapper<MessageRow> MESSAGE = (rs, i) -> new MessageRow(
            rs.getObject("message_id", UUID.class), rs.getObject("conversation_id", UUID.class),
            rs.getString("conversation_title"), rs.getString("role"),
            rs.getObject("created_at", OffsetDateTime.class), rs.getString("content"));

    /**
     * The message text as the snippet sees it: the Markdown marks {@code ChatSearchSnippet.clean} drops
     * ({@code * ` # >}) removed, so {@code **térd**em} is found by {@code térdem}.
     */
    private static final String CLEAN_CONTENT = "regexp_replace(m.content, '[*`#>]', '', 'g')";

    private final NamedParameterJdbcTemplate jdbc;

    /** Newest first. {@code pattern} is already LIKE-escaped with {@code \}. */
    public List<MessageRow> messagesContaining(UUID user, String pattern, int limit) {
        return jdbc.query(SELECT + VISIBLE + "  and lower(unaccent(" + CLEAN_CONTENT + """
                )) like '%' || lower(unaccent(:pattern)) || '%' escape '\\'
                order by m.created_at desc
                limit :limit
                """, new MapSqlParameterSource("user", user).addValue("pattern", pattern).addValue("limit", limit),
                MESSAGE);
    }

    public List<TitleRow> titlesContaining(UUID user, String pattern, int limit) {
        return jdbc.query("""
                select c.id, c.title, coalesce(c.last_message_at, c.created_at) as at
                from ai_conversation c
                where c.created_by = :user and c.is_deleted = false and c.title is not null
                  and lower(unaccent(c.title)) like '%' || lower(unaccent(:pattern)) || '%' escape '\\'
                order by coalesce(c.last_message_at, c.created_at) desc
                limit :limit
                """, new MapSqlParameterSource("user", user).addValue("pattern", pattern).addValue("limit", limit),
                (rs, i) -> new TitleRow(rs.getObject("id", UUID.class), rs.getString("title"),
                        rs.getObject("at", OffsetDateTime.class)));
    }

    /** A meaning hit's landing message, keyed by the memory's source (assistant) message. */
    public record TurnRow(UUID sourceId, MessageRow landing) {}

    /**
     * For each visible assistant message id: the user message right before it in the same conversation (the turn's
     * question) when the message right before it is his, else the assistant message itself (Boop's own opener).
     */
    public List<TurnRow> turnQuestions(UUID user, Collection<UUID> assistantMessageIds) {
        if (assistantMessageIds.isEmpty()) {
            return List.of();
        }
        return jdbc.query("""
                select m.id as source_id, case when q.role = 'user' then q.id else m.id end as message_id,
                       m.conversation_id, c.title as conversation_title,
                       case when q.role = 'user' then q.role else m.role end as role,
                       case when q.role = 'user' then q.created_at else m.created_at end as created_at,
                       case when q.role = 'user' then q.content else m.content end as content
                from ai_message m
                join ai_conversation c on c.id = m.conversation_id and c.created_by = :user and c.is_deleted = false
                left join lateral (
                    select p.id, p.role, p.created_at, p.content from ai_message p
                    where p.conversation_id = m.conversation_id and p.created_by = :user and p.is_deleted = false
                      and p.role in ('user', 'assistant') and p.created_at <= m.created_at and p.id <> m.id
                    order by p.created_at desc limit 1
                ) q on true
                where m.created_by = :user and m.is_deleted = false and m.role = 'assistant' and m.id in (:ids)
                """, new MapSqlParameterSource("user", user).addValue("ids", assistantMessageIds),
                (rs, i) -> new TurnRow(rs.getObject("source_id", UUID.class), MESSAGE.mapRow(rs, i)));
    }
}
