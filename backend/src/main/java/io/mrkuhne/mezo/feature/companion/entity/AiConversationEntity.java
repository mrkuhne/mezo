package io.mrkuhne.mezo.feature.companion.entity;

import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.validation.constraints.Size;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;

import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

@Getter
@Setter
@Entity
@Table(name = "ai_conversation")
@SQLDelete(sql = "update ai_conversation set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class AiConversationEntity extends OwnedEntity {

    public static final String CHANNEL_WEB = "web";
    public static final String CHANNEL_BOOP = "boop";

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    /** Null until the first user message; then that message truncated to mezo.companion.chat.title-max-chars. */
    @Size(max = 120)
    @Column(length = 120)
    private String title;

    @Column(name = "last_message_at")
    private Instant lastMessageAt;

    /** mezo-p2tr — anchored conversations: 'week' | 'day' (pattern-validated on the contract); null = plain conversation. */
    @Column(name = "context_kind", length = 10)
    private String contextKind;

    /** ISO week-Monday for {@code contextKind='week'}; any date inside that week for {@code 'day'}. */
    @Column(name = "context_date")
    private LocalDate contextDate;

    /** Reflexió S3 (mezo-eq85.3): the hypothesis this thread is ABOUT — every user turn in it is
     *  recorded as a {@code user_reply} event on that pattern. Loose ref (ON DELETE SET NULL):
     *  purging the pattern orphans the anchor, it never takes the conversation. */
    @Column(name = "seed_pattern_id", columnDefinition = "uuid")
    private UUID seedPatternId;

    /** Boop B3 (mezo-r36n9.13, spec §7.6): where the conversation was started — {@value #CHANNEL_WEB}
     *  (default) or {@value #CHANNEL_BOOP}. A Boop conversation carries the pushed "Ma" day block every
     *  turn and replays only today's turns. */
    @Column(name = "channel", length = 8, nullable = false)
    private String channel = CHANNEL_WEB;

    /** mezo-r36n9.18: a Boop daily conversation (one per day, not deletable); false for threads and web. */
    @Column(name = "daily", nullable = false)
    private boolean daily;

    /** mezo-r36n9.18: a Boop conversation the user started with a title — keeps its whole history. */
    public boolean isBoopThread() {
        return isBoop() && !daily;
    }

    public boolean isBoop() {
        return CHANNEL_BOOP.equals(channel);
    }
}
