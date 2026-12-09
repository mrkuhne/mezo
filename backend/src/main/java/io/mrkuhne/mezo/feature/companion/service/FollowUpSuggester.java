package io.mrkuhne.mezo.feature.companion.service;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.llm.AnswerMode;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

/**
 * Up to three suggested next questions after an answer (mezo-r36n9.18), in the user's own voice — what the chat
 * shows stacked above the composer. One cheap call, time-boxed: a slow or failing call (or the switch being off, or
 * fast mode) just means none, never a failed or delayed turn beyond {@link #TIME_BOX_MS}.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class FollowUpSuggester {

    public static final String MARKER = "BOOP_FOLLOW_UPS_V1";
    public static final int MAX = 3;
    public static final int MAX_CHARS = 80;
    static final long TIME_BOX_MS = 2000;

    private static final String PROMPT = MARKER + """

            Egy egészség- és életmód-coach (Boop) épp válaszolt a felhasználónak. Írj legfeljebb három rövid
            kérdést, amit a felhasználó KÖVETKEZŐNEK kérdezhetne Boopot, az ő hangján, egyes szám első személyben,
            magyarul, egyenként legfeljebb 60 karakter. Soronként egy kérdés, semmi más: se számozás, se idézőjel,
            se magyarázat. Ne ismételd meg az eredeti kérdést. Ha nincs értelmes folytatás, ne írj semmit.
            """;

    private final CompanionLlm companionLlm;
    private final LlmCallContextHolder callContext;
    private final CompanionPreferencesService preferences;

    /** Its own small pool (not the common ForkJoinPool): at most four suggestion calls at once, daemon threads. */
    private static final ExecutorService POOL = Executors.newFixedThreadPool(4, r -> {
        Thread t = new Thread(r, "follow-ups");
        t.setDaemon(true);
        return t;
    });

    public List<String> suggest(UUID userId, UUID conversationId, AnswerMode mode, String question, String answer) {
        if (mode == AnswerMode.FAST || answer == null || answer.isBlank()
                || !Boolean.TRUE.equals(safePreference(userId))) {
            return List.of();
        }
        UUID actor = LlmActorContext.capture();
        String userMessage = "Kérdés: " + question + "\n\nVálasz: " + answer;
        Future<String> call = POOL.submit(() -> LlmActorContext.runAsCaptured(actor,
                () -> callContext.runWith(new LlmCallContext("companion_chat", "follow_ups",
                        "conversation", conversationId), () -> companionLlm.complete(PROMPT, userMessage))));
        try {
            return parse(call.get(TIME_BOX_MS, TimeUnit.MILLISECONDS), question);
        } catch (InterruptedException e) {
            call.cancel(true);
            Thread.currentThread().interrupt();
            return List.of();
        } catch (Exception e) {
            // a slow call is stopped, not left running (and costing) after the answer went out
            call.cancel(true);
            log.info("Follow-up suggestions skipped for conversation {}: {}", conversationId, e.toString());
            return List.of();
        }
    }

    private Boolean safePreference(UUID userId) {
        try {
            return preferences.get(userId).getFollowUps();
        } catch (RuntimeException e) {
            return false;
        }
    }

    /** One question per line; numbering, bullets and quotes stripped; too long, empty or repeated lines dropped. */
    static List<String> parse(String raw, String question) {
        List<String> out = new ArrayList<>();
        if (raw == null) {
            return out;
        }
        for (String line : raw.split("\\R")) {
            String q = line.strip().replaceFirst("^(\\d+[.)]|[-*•])\\s*", "").replaceAll("^[\"„“']+|[\"”']+$", "").strip();
            if (q.isEmpty() || q.length() > MAX_CHARS || q.equalsIgnoreCase(question == null ? "" : question.strip())
                    || out.contains(q)) {
                continue;
            }
            out.add(q);
            if (out.size() == MAX) {
                break;
            }
        }
        return List.copyOf(out);
    }
}
