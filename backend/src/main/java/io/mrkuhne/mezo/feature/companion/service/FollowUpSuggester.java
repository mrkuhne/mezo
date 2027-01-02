package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.llm.AnswerMode;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import io.mrkuhne.mezo.techcore.text.DigitGuard;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.regex.Pattern;
import java.util.UUID;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;
import java.util.function.Consumer;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * Up to three (two on Claude) suggested next questions after an answer (mezo-r36n9.18), in the user's own voice — what the chat
 * shows stacked above the composer. One cheap call that runs AFTER the answer is committed, in the background
 * ({@link #suggestLater}): the answer never waits for it (live, a 2 s in-turn box never fit a 2–10 s call). It is
 * stopped after {@link #TIME_BOX_MS}; a slow or failing call (or the preference off, or fast mode) just means none.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class FollowUpSuggester {

    public static final String MARKER = "BOOP_FOLLOW_UPS_V1";
    public static final int MAX = 3;
    public static final int MAX_CHARS = 80;
    static final int CLAUDE_MAX = 2;
    static final int CLAUDE_MAX_CHARS = 60;
    static final long TIME_BOX_MS = 15_000;

    private static final String PROMPT = MARKER + """

            Egy egészség- és életmód-coach (Boop) épp válaszolt a felhasználónak. Írj legfeljebb három rövid
            kérdést, amit a felhasználó KÖVETKEZŐNEK kérdezhetne Boopot, az ő hangján, egyes szám első személyben,
            magyarul, egyenként legfeljebb 60 karakter. Soronként egy kérdés, semmi más: se számozás, se idézőjel,
            se magyarázat. Ne ismételd meg az eredeti kérdést. Ha nincs értelmes folytatás, ne írj semmit.
            """;
    /** As tuned on Claude (mezo-r36n9.573): two, and only when the answer leaves something open. */
    private static final String CLAUDE_PROMPT = MARKER + """

            Egy egészség- és életmód-coach (Boop) épp válaszolt a felhasználónak. Ha a válasz hagy nyitott
            dolgot, írj legfeljebb két rövid kérdést, amit a felhasználó KÖVETKEZŐNEK kérdezhetne Boopot, az ő
            hangján, egyes szám első személyben, magyarul, egyenként legfeljebb 60 karakter. Soronként egy
            kérdés, semmi más: se számozás, se idézőjel, se magyarázat. Ne ismételd meg az eredeti kérdést.
            Ha nincs nyitott dolog, ne írj semmit.
            """;

    /** Words that presume a problem or a time the turn never named (mezo-r36n9.573). */
    private static final List<String> LOADED =
            List.of("javít", "kevés", "rossz", "lassú", "hétvég", "hétköznap");
    /** Boop's voice asking the user — a chip is the user's own question. */
    private static final Pattern COACH_VOICE = Pattern.compile(
            "(?<!\\p{L})(aludtál|érzed|érzel|szeretnéd|szeretnél|akarod|akarsz|voltál|ettél|edzettél)(?!\\p{L})");

    private final CompanionLlm companionLlm;
    private final LlmCallContextHolder callContext;
    private final CompanionPreferencesService preferences;
    private final CompanionProperties properties;

    /** Its own small pool (not the common ForkJoinPool): at most four suggestion calls at once, daemon threads. */
    private static final ExecutorService POOL = Executors.newFixedThreadPool(4, r -> {
        Thread t = new Thread(r, "follow-ups");
        t.setDaemon(true);
        return t;
    });
    /** Stops a call that outlives {@link #TIME_BOX_MS} (it would keep costing after nobody waits for it). */
    private static final ScheduledExecutorService WATCHDOG = Executors.newSingleThreadScheduledExecutor(r -> {
        Thread t = new Thread(r, "follow-ups-watchdog");
        t.setDaemon(true);
        return t;
    });

    /**
     * Suggests in the background once the current transaction commits (at once outside one) and hands a non-empty
     * result to {@code store}. Skipped for fast mode, a blank answer or the preference off.
     */
    public void suggestLater(UUID userId, UUID conversationId, AnswerMode mode, String question, String answer,
            Consumer<List<String>> store) {
        if (skip(userId, mode, answer)) {
            return;
        }
        UUID actor = LlmActorContext.capture();
        Runnable start = () -> {
            Future<?> call = POOL.submit(() -> {
                List<String> found = LlmActorContext.runAsCaptured(actor,
                        () -> generate(conversationId, question, answer));
                if (!found.isEmpty() && !Thread.currentThread().isInterrupted()) {
                    store.accept(found);
                }
            });
            WATCHDOG.schedule(() -> call.cancel(true), TIME_BOX_MS, TimeUnit.MILLISECONDS);
        };
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    start.run();
                }
            });
        } else {
            start.run();
        }
    }

    private boolean skip(UUID userId, AnswerMode mode, String answer) {
        return mode == AnswerMode.FAST || answer == null || answer.isBlank()
                || !Boolean.TRUE.equals(safePreference(userId));
    }

    /** The call itself; any failure is "none". */
    private List<String> generate(UUID conversationId, String question, String answer) {
        String userMessage = "Kérdés: " + question + "\n\nVálasz: " + withoutClosingQuestion(answer);
        boolean claude = properties.llm().claudeAnswers();
        try {
            return parse(callContext.runWith(LlmCallContext.of(AiFeature.CHAT_FOLLOW_UPS, "follow_ups", "conversation",
                    conversationId), () -> companionLlm.complete(claude ? CLAUDE_PROMPT : PROMPT, userMessage)),
                    question, answer, claude ? CLAUDE_MAX : MAX, claude ? CLAUDE_MAX_CHARS : MAX_CHARS);
        } catch (RuntimeException e) {
            log.info("Follow-up suggestions skipped for conversation {}: {}", conversationId, e.toString());
            return List.of();
        }
    }

    /** Synchronous variant (no time box): the same call, for callers that can wait. */
    public List<String> suggest(UUID userId, UUID conversationId, AnswerMode mode, String question, String answer) {
        return skip(userId, mode, answer) ? List.of() : generate(conversationId, question, answer);
    }

    private Boolean safePreference(UUID userId) {
        try {
            return preferences.get(userId).getFollowUps();
        } catch (RuntimeException e) {
            return false;
        }
    }

    /**
     * One question per line; numbering, bullets and quotes stripped; too long, empty or repeated lines dropped, and
     * those that bring a number or a presumption the turn never had, or speak in Boop's voice.
     */
    static List<String> parse(String raw, String question, String answer, int max, int maxChars) {
        String turn = (question == null ? "" : question) + "\n" + (answer == null ? "" : answer);
        List<String> out = new ArrayList<>();
        if (raw == null) {
            return out;
        }
        for (String line : raw.split("\\R")) {
            String q = line.strip().replaceFirst("^(\\d+[.)]|[-*•])\\s*", "").replaceAll("^[\"„“']+|[\"”']+$", "").strip();
            if (q.isEmpty() || q.length() > maxChars || q.equalsIgnoreCase(question == null ? "" : question.strip())
                    || out.contains(q) || presumes(q, turn)) {
                continue;
            }
            out.add(q);
            if (out.size() == max) {
                break;
            }
        }
        return List.copyOf(out);
    }

    private static final Pattern CLOSING_QUESTION = Pattern.compile("(?:^|(?<=[.!?…:\\n]))\\s*[^.!?…\\n]*\\?\\s*$");

    /** The answer without the question Boop closes on: the model kept handing it back to Boop (mezo-r36n9.573). */
    static String withoutClosingQuestion(String answer) {
        if (answer == null) {
            return null;
        }
        String rest = CLOSING_QUESTION.matcher(answer).replaceFirst("").strip();
        return rest.isEmpty() ? answer : rest;
    }

    private static boolean presumes(String chip, String turn) {
        String lower = chip.toLowerCase(Locale.ROOT);
        String said = turn.toLowerCase(Locale.ROOT);
        return !DigitGuard.onlyKnownDigits(chip, turn) || COACH_VOICE.matcher(lower).find()
                || LOADED.stream().anyMatch(word -> lower.contains(word) && !said.contains(word));
    }
}
