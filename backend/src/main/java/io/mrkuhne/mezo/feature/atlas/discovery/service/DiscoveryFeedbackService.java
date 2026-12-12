package io.mrkuhne.mezo.feature.atlas.discovery.service;

import io.mrkuhne.mezo.api.dto.PatternDecisionRequest;
import io.mrkuhne.mezo.feature.atlas.discovery.config.DiscoveryProperties;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEventEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEventPayloadEnvelope;
import io.mrkuhne.mezo.feature.companion.reflection.service.ReflectionReplyService;
import io.mrkuhne.mezo.feature.companion.repository.PatternEventRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.companion.service.PatternEventAppender;
import io.mrkuhne.mezo.feature.companion.service.PatternService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The owner's verdict on a discovery. It is stored as a {@code user_reply} event on the pattern row (channel
 * {@code atlas_discovery}) and routed through the pattern engine's own paths, so its belief update keeps working: a
 * "useful" verdict keeps watching (the reflection chip reply "watch", or the Minták decision "monitor"), a "wrong"
 * verdict rejects (reply "reject", or decision "reject"). "obvious" and "not_now" only hide the discovery.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_DISCOVERY_SWITCH, FeaturesConfiguration.COMPANION_SWITCH},
    havingValue = "true")
public class DiscoveryFeedbackService {

    /** The pattern-event channel of discovery verdicts. */
    public static final String CHANNEL = "atlas_discovery";
    public static final Set<String> VERDICTS = Set.of("useful", "obvious", "wrong", "not_now");

    /** The latest verdict on a row and the notes given with that verdict. */
    public record State(String verdict, Instant at, List<String> notes) {
        public static State none() {
            return new State("none", null, List.of());
        }
    }

    private final PatternRepository patterns;
    private final PatternEventRepository events;
    private final PatternEventAppender appender;
    private final PatternService patternService;
    private final ObjectProvider<ReflectionReplyService> reflectionReplies;
    private final DiscoveryProperties properties;
    private final OwnerToday ownerToday;

    /** The latest verdict (and its notes) the owner gave this discovery; none when he gave none. */
    @Transactional(readOnly = true)
    public State state(UUID owner, UUID patternId) {
        String verdict = null;
        Instant at = null;
        List<String> notes = new ArrayList<>();
        for (PatternEventEntity e : events.findByCreatedByAndPatternIdAndDeletedFalseOrderByOccurredAtAsc(owner, patternId)) {
            PatternEventPayloadEnvelope p = e.getPayload();
            if (!PatternEventEntity.KIND_USER_REPLY.equals(e.getKind()) || p == null || !CHANNEL.equals(p.channel())) {
                continue;
            }
            if (!p.choice().equals(verdict)) {
                notes.clear();
            }
            verdict = p.choice();
            at = e.getOccurredAt();
            if (p.text() != null && !p.text().isBlank()) {
                notes.add(p.text());
            }
        }
        if (verdict == null) {
            return State.none();
        }
        return new State(verdict, at, notes.size() > 3 ? notes.subList(notes.size() - 3, notes.size()) : notes);
    }

    /** Is the discovery hidden by the owner's verdict (obvious, wrong, or "not now" still within its snooze)? */
    public boolean hidden(State state) {
        return switch (state.verdict()) {
            case "obvious", "wrong" -> true;
            case "not_now" -> state.at() != null
                && state.at().plus(properties.snoozeDays(), ChronoUnit.DAYS).isAfter(ownerToday.now());
            default -> false;
        };
    }

    @Transactional
    public void record(UUID owner, UUID patternId, String verdict, String note) {
        if (!VERDICTS.contains(verdict)) {
            throw new SystemRuntimeErrorException(SystemMessage.field("VALIDATION_INVALID_VALUE", "verdict").build(), HttpStatus.BAD_REQUEST);
        }
        PatternEntity row = patterns.findByIdAndCreatedByAndDeletedFalse(patternId, owner).filter(p -> !p.isForgotten())
            .orElseThrow(() -> new SystemRuntimeErrorException(
                SystemMessage.error("ATLAS_DISCOVERY_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
        String cleanNote = note == null || note.isBlank() ? null : note.strip();
        appender.append(owner, row.getId(), PatternEventEntity.KIND_USER_REPLY,
            PatternEventPayloadEnvelope.userReply(CHANNEL, verdict, cleanNote));
        if ("useful".equals(verdict)) {
            route(owner, row, "watch", "monitor");
        } else if ("wrong".equals(verdict)) {
            route(owner, row, "reject", "reject");
        }
    }

    /** Through the engine's own path: the reflection chip reply for the rows that surface owns, the Minták decision for the rest. */
    private void route(UUID owner, PatternEntity row, String replyChoice, String decision) {
        ReflectionReplyService reply = reflectionReplies.getIfAvailable();
        if (row.isReflectionOwned() && reply != null) {
            reply.reply(owner, row.getId(), replyChoice, null);
            return;
        }
        if ("monitor".equals(decision) && !PatternEntity.STATUS_PROPOSED.equals(row.getStatus())) {
            return; // already watched or judged: nothing to move
        }
        patternService.decide(owner, row.getId(), PatternDecisionRequest.builder().decision(decision).build());
    }
}
