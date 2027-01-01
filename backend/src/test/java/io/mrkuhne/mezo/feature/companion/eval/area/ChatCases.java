package io.mrkuhne.mezo.feature.companion.eval.area;

import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.api.dto.StreamError;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.character.entity.CharacterClaimEntity;
import io.mrkuhne.mezo.feature.character.repository.CharacterClaimRepository;
import io.mrkuhne.mezo.feature.companion.eval.AreaCases;
import io.mrkuhne.mezo.feature.companion.eval.EvalCase;
import io.mrkuhne.mezo.feature.companion.eval.ModelCompareItem;
import io.mrkuhne.mezo.feature.companion.llm.AnswerMode;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.service.ChatStreamService;
import io.mrkuhne.mezo.feature.companion.service.ContextSnapshotAssembler;
import io.mrkuhne.mezo.feature.companion.service.FastPathClassifier;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.CharacterReplyPopulator;
import java.time.Duration;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.codec.ServerSentEvent;

/**
 * The chat area of the full measurement (mezo-r36n9.534): one turn through the streaming path the phone uses,
 * {@link ChatStreamService#streamMessage}, not the older blocking call. The output is the assistant message the
 * {@code done} event names, read back from the database, so what is judged is what the user would see after a reload.
 *
 * <p>The turn's other model calls (planning, follow-up questions, attribution) are {@link #stages()}: the runner turns
 * each into an item of its own from the same run.
 *
 * <p>Case input: {@code {"message": "...", "mustMention": ["a|b", ...]}}; {@code mustMention} is optional, each entry
 * a set of alternatives joined by {@code |}. {@code why} records the arithmetic behind the expectation, for checking.
 *
 * <p>Mutation {@code expertClaims}: each string of {@code input.claims} (at most three) becomes an active finding of an
 * expert about the user. The personas have none, so without it the council attribution step never runs.
 *
 * <p>{@link #CLASSIFY} is also a function of its own: the labelled cases call
 * {@link FastPathClassifier#effectiveMode} the way {@code ChatService#modeFor} does (no chosen mode, no attachment);
 * the output is the resolved mode and {@code expected} is that mode's name.
 */
public class ChatCases implements AreaCases {

    public static final String STREAM = "companion_chat/stream";
    public static final String CLASSIFY = "chat_fast_path/classify";

    private final ChatStreamService stream;
    private final AiConversationPopulator conversations;
    private final AiMessageRepository messages;
    private final ContextSnapshotAssembler snapshot;

    private final FastPathClassifier fastPath;
    private final CharacterReplyPopulator character;
    private final CharacterClaimRepository claims;

    public ChatCases(ChatStreamService stream, AiConversationPopulator conversations, AiMessageRepository messages,
                     ContextSnapshotAssembler snapshot, FastPathClassifier fastPath, CharacterReplyPopulator character,
                     CharacterClaimRepository claims) {
        this.fastPath = fastPath;
        this.character = character;
        this.claims = claims;
        this.stream = stream;
        this.conversations = conversations;
        this.messages = messages;
        this.snapshot = snapshot;
    }

    @Override
    public String area() {
        return "chat";
    }

    @Override
    public Set<String> features() {
        return Set.of(STREAM, CLASSIFY);
    }

    @Override
    public Set<String> stages() {
        return Set.of("companion_chat/answer", "companion_chat/conversation_plan", "companion_chat/follow_ups",
            "companion_chat/answer_attribution", "companion_chat/council_attribution", CLASSIFY);
    }

    /** A turn's follow-ups and attribution run on their own pools, each inside a 15 second time box. */
    @Override
    public Duration quiet(EvalCase c) {
        return STREAM.equals(c.feature()) ? Duration.ofSeconds(16) : AreaCases.super.quiet(c);
    }

    @Override
    public void prepare(EvalCase c, UUID user) {
        if ("expertClaims".equals(c.input().get("mutation")) && c.input().get("claims") instanceof List<?> texts) {
            for (Object text : texts) {
                CharacterClaimEntity claim = character.claim(user);
                claim.setText(String.valueOf(text));
                claims.saveAndFlush(claim);
            }
        }
    }

    @Override
    public Boolean right(EvalCase c, Object output) {
        return CLASSIFY.equals(c.feature()) && c.expected() != null ? c.expected().asString().equals(output) : null;
    }

    @Override
    public Object run(EvalCase c, UUID user) {
        String message = String.valueOf(c.input().get("message"));
        if (CLASSIFY.equals(c.feature())) {
            return fastPath.effectiveMode(message, AnswerMode.ADAPTIVE).name();
        }
        UUID conversation = conversations.conversation(user).getId();
        // mode left unset: the classifier and the adaptive path decide, exactly like the phone's turn
        // gear-audited: the message is the eval case's own input; which gear it lands in is part of what is measured.
        List<ServerSentEvent<Object>> events = stream
            .streamMessage(user, conversation, SendMessageRequest.builder().content(message).build())
            .collectList().block(Duration.ofMinutes(6));
        ServerSentEvent<Object> last = events == null || events.isEmpty() ? null : events.getLast();
        if (last == null || !"done".equals(last.event())) {
            String code = last != null && last.data() instanceof StreamError error ? error.getCode()
                : last == null ? "no event" : String.valueOf(last.event());
            throw new IllegalStateException("The stream did not finish: " + code);
        }
        MessageResponse done = (MessageResponse) last.data();
        AiMessageEntity stored = messages.findById(done.getId()).orElseThrow();

        Map<String, Object> check = new LinkedHashMap<>();
        check.put("mode", done.getMode() == null ? null : done.getMode().getValue());
        check.put("smartModel", done.getSmartModel());
        check.put("degraded", done.getDegraded());
        if (c.input().get("mustMention") instanceof List<?> mustMention) {
            check.put("mustMention", mustMention);
            check.put("hits", mustMention.stream().filter(m -> mentions(stored.getContent(), String.valueOf(m))).count());
            check.put("total", mustMention.size());
        }
        return new Result(stored.getContent(), check, ModelCompareItem.lookupsOf(stored),
            snapshot.render(AiFeature.CHAT, user, c.asOf(), OpenAreas.ALL));
    }

    /** One hit among the {@code |}-joined alternatives is enough; case and non-breaking spaces are ignored. */
    static boolean mentions(String answer, String spec) {
        if (answer == null) {
            return false;
        }
        String text = normalise(answer);
        return Arrays.stream(spec.split("\\|")).anyMatch(alternative -> text.contains(normalise(alternative)));
    }

    private static String normalise(String s) {
        return s.toLowerCase(Locale.ROOT).replace('\u00a0', ' ').replace('\u202f', ' ');
    }
}
