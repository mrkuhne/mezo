package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.CompanionLlm.InlineImage;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * Boop chat 1b (mezo-r36n9.313): a short description of the photos sent with a question, so later turns can
 * refer to them without the bytes (their history line carries it, {@link ChatPhotoService#withPhotoNote}).
 * One cheap vision call AFTER the question is committed, in the background, stopped after {@link #TIME_BOX_MS};
 * a slow or failing call just leaves the plain "N kép" marker.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class PhotoNoteWriter {

    public static final String MARKER = "BOOP_PHOTO_NOTE_V1";
    public static final int MAX_CHARS = 400;
    static final long TIME_BOX_MS = 30_000;

    private static final String PROMPT = MARKER + """

            A felhasználó képe(ke)t küldött egy coach-nak egy kérdés mellé. Írj róluk egy-két tárgyszerű mondatot
            magyarul, legfeljebb 300 karakterben: mi látható rajtuk (ételnél mi és nagyjából mennyi, gépnél milyen
            gép, képernyőképnél vagy szövegnél a lényege). Csak a leírást írd, semmi mást; ne találgass személyekről.
            """;

    private final CompanionLlm companionLlm;
    private final LlmCallContextHolder callContext;
    private final ChatPhotoService photos;
    private final FollowUpStore store;

    private static final ExecutorService POOL = Executors.newFixedThreadPool(2, r -> {
        Thread t = new Thread(r, "photo-notes");
        t.setDaemon(true);
        return t;
    });
    private static final ScheduledExecutorService WATCHDOG = Executors.newSingleThreadScheduledExecutor(r -> {
        Thread t = new Thread(r, "photo-notes-watchdog");
        t.setDaemon(true);
        return t;
    });

    /** Writes the note onto {@code messageId} once the current transaction commits (at once outside one). */
    public void writeLater(UUID userId, UUID conversationId, UUID messageId, String question, List<UUID> photoIds) {
        if (photoIds == null || photoIds.isEmpty()) {
            return;
        }
        UUID actor = LlmActorContext.capture();
        Runnable start = () -> {
            Future<?> call = POOL.submit(() -> {
                String note = LlmActorContext.runAsCaptured(actor,
                        () -> describe(userId, conversationId, question, photoIds));
                if (note != null && !Thread.currentThread().isInterrupted()) {
                    store.storePhotoNote(messageId, note);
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

    /** The call itself; any failure is "no note". */
    String describe(UUID userId, UUID conversationId, String question, List<UUID> photoIds) {
        try {
            List<InlineImage> images = photos.load(userId, photoIds);
            if (images.isEmpty()) {
                return null;
            }
            String raw = callContext.runWith(LlmCallContext.of(AiFeature.CHAT_ATTACHMENT, "photo_note", "conversation",
                    conversationId), () -> companionLlm.complete(PROMPT, "A kérdés: " + question, images));
            return clean(raw);
        } catch (RuntimeException e) {
            log.info("Photo note skipped for conversation {}: {}", conversationId, e.toString());
            return null;
        }
    }

    static String clean(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        String note = raw.strip().replaceAll("\\s+", " ");
        return note.length() <= MAX_CHARS ? note : note.substring(0, MAX_CHARS - 1) + "…";
    }
}
