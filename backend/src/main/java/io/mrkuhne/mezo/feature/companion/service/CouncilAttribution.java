package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.CharacterPromptSource;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.entity.RecalledMemoriesEnvelope;
import io.mrkuhne.mezo.feature.companion.llm.AnswerMode;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;
import java.util.function.Consumer;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * „Szakértők” under the answer (mezo-r36n9.321, owner decision #222): which of the experts' views ([Karakter]
 * dossier claims) the answer actually built on. Every question carries the dossier; after the answer is committed one
 * cheap call reads the answer against the numbered claims and names the used ones (at most {@link #MAX}). They land
 * on the answer row as {@value #KIND} disclosure items (label = expert, gist = the view), and the app picks them up
 * with its after-answer poll. Fast mode, a blank answer, an empty dossier, a slow or failing call: simply none.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class CouncilAttribution {

    public static final String MARKER = "BOOP_COUNCIL_ATTRIBUTION_V1";
    public static final String KIND = "council_claim";
    public static final int MAX = 3;
    static final long TIME_BOX_MS = 15_000;
    /** More claims than this are not offered (the dossier itself is capped at ~1800 characters). */
    static final int MAX_OFFERED = 20;

    private static final Pattern NUMBER = Pattern.compile("\\d+");

    private static final String PROMPT = MARKER + """

            Egy egészség- és életmód-coach (Boop) épp válaszolt a felhasználónak. Válasz előtt megkapta a
            szakértői számozott megállapításait a felhasználóról. Döntsd el, melyik megállapításra épít a válasz
            TÉNYLEGESEN: a tartalma, a tanácsa vagy az érvelése felhasználja. Ha csak hasonló témáról szól, az nem
            számít. Legfeljebb három sorszámot adj vissza vesszővel elválasztva, a legfontosabbal kezdve, semmi mást.
            Ha egyikre sem épít, írd azt: nincs.
            """;

    /** Its own small pool, daemon threads — never the request thread. */
    private static final ExecutorService POOL = Executors.newFixedThreadPool(2, r -> {
        Thread t = new Thread(r, "council-attribution");
        t.setDaemon(true);
        return t;
    });
    private static final ScheduledExecutorService WATCHDOG = Executors.newSingleThreadScheduledExecutor(r -> {
        Thread t = new Thread(r, "council-attribution-watchdog");
        t.setDaemon(true);
        return t;
    });

    private final CompanionLlm companionLlm;
    private final LlmCallContextHolder callContext;
    private final ObjectProvider<CharacterPromptSource> characterPromptSource;
    private final SensitivityGate gate;

    /** After the current transaction commits (at once outside one), in the background; a non-empty result → store. */
    public void attributeLater(UUID userId, UUID conversationId, AnswerMode mode, String question, String answer,
            Consumer<List<RecalledMemoriesEnvelope.Item>> store) {
        if (mode == AnswerMode.FAST || answer == null || answer.isBlank()) {
            return;
        }
        UUID actor = LlmActorContext.capture();
        Runnable start = () -> {
            Future<?> call = POOL.submit(() -> {
                List<RecalledMemoriesEnvelope.Item> used = LlmActorContext.runAsCaptured(actor,
                        () -> attribute(userId, conversationId, question, answer));
                if (!used.isEmpty() && !Thread.currentThread().isInterrupted()) {
                    store.accept(used);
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

    /** The claims, the call and the parse; any failure is "none". */
    List<RecalledMemoriesEnvelope.Item> attribute(UUID userId, UUID conversationId, String question, String answer) {
        try {
            CharacterPromptSource source = characterPromptSource.getIfAvailable();
            if (source == null) {
                return List.of();
            }
            List<CharacterPromptSource.Claim> claims = source.claims(userId,
                    gate.forQuestion(userId, conversationId, question));
            if (claims.isEmpty()) {
                return List.of();
            }
            if (claims.size() > MAX_OFFERED) {
                claims = claims.subList(0, MAX_OFFERED);
            }
            StringBuilder message = new StringBuilder("Megállapítások:\n");
            for (int i = 0; i < claims.size(); i++) {
                message.append(i + 1).append(". (").append(claims.get(i).expert()).append(") ")
                        .append(claims.get(i).text()).append('\n');
            }
            message.append("\nKérdés: ").append(question).append("\n\nVálasz: ").append(answer);
            String raw = callContext.runWith(LlmCallContext.of(AiFeature.CHAT_ATTRIBUTION, "council_attribution", "conversation", conversationId), () -> companionLlm.complete(PROMPT, message.toString()));
            List<RecalledMemoriesEnvelope.Item> out = new ArrayList<>();
            for (int index : parse(raw, claims.size())) {
                CharacterPromptSource.Claim claim = claims.get(index - 1);
                out.add(new RecalledMemoriesEnvelope.Item(KIND, claim.id(), null, claim.expert(), claim.text(), 0));
            }
            return out;
        } catch (RuntimeException e) {
            log.info("Council attribution skipped for conversation {}: {}", conversationId, e.toString());
            return List.of();
        }
    }

    /** The 1-based claim numbers in the reply, in order, inside {@code 1..offered}, unique, at most {@link #MAX}. */
    static List<Integer> parse(String raw, int offered) {
        Set<Integer> out = new LinkedHashSet<>();
        if (raw == null) {
            return List.of();
        }
        Matcher m = NUMBER.matcher(raw);
        while (m.find() && out.size() < MAX) {
            try {
                int n = Integer.parseInt(m.group());
                if (n >= 1 && n <= offered) {
                    out.add(n);
                }
            } catch (NumberFormatException ignored) {
                // a run of digits too long for an int is not a claim number
            }
        }
        return List.copyOf(out);
    }
}
