package io.mrkuhne.mezo.feature.appnotification.service;

import io.mrkuhne.mezo.feature.appnotification.entity.AppNotificationEntity;
import io.mrkuhne.mezo.feature.appnotification.repository.AppNotificationRepository;
import java.util.Collection;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.function.UnaryOperator;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * "Elfelejtem" for the outbox (mezo-r36n9.485.33): the stored messages quote what they announce ({@code „…” — …}), so a
 * forgotten sentence has to leave them too. ALWAYS on, unlike {@link AppNotificationService}: a switched-off feed still
 * has its old rows, and a forget must reach them. Hard delete — a soft-deleted row would keep the sentence.
 */
@Component
@RequiredArgsConstructor
public class AppNotificationForgetter {

    /** The outbox column width: a body of (about) this length was cut, so its quotation may have no end. */
    private static final int BODY_MAX = 300;
    /** A cut quotation shorter than this says too little to tell whose sentence it was. */
    private static final int MIN_CUT_QUOTE = 12;
    private static final char OPEN = '„';
    private static final char CLOSE = '”';

    private final AppNotificationRepository repository;

    /** Removes the owner's messages about any of {@code refIds}. Joins the caller's transaction. */
    @Transactional
    public void forgetRefs(UUID owner, Collection<UUID> refIds) {
        if (!refIds.isEmpty()) {
            repository.hardDeleteByRefIds(owner, Set.copyOf(refIds));
        }
    }

    /**
     * Removes the owner's messages that quote a text whose key under {@code keyOf} is {@code key} — the caller's own
     * "same text" rule, so the messages and the vetoes agree on it.
     */
    @Transactional
    public void forgetQuoted(UUID owner, String key, UnaryOperator<String> keyOf) {
        List<UUID> ids = repository.findQuoting(owner).stream()
                .filter(n -> quotes(n.getBody(), key, keyOf))
                .map(AppNotificationEntity::getId).toList();
        if (!ids.isEmpty()) {
            repository.hardDeleteByIds(owner, ids);
        }
    }

    static boolean quotes(String body, String key, UnaryOperator<String> keyOf) {
        for (int open = body.indexOf(OPEN); open >= 0; open = body.indexOf(OPEN, open + 1)) {
            // every possible end: the quoted text may hold a quotation of its own
            for (int close = body.indexOf(CLOSE, open); close >= 0; close = body.indexOf(CLOSE, close + 1)) {
                if (key.equals(keyOf.apply(body.substring(open + 1, close)))) {
                    return true;
                }
            }
            String rest = keyOf.apply(body.substring(open + 1));
            if (body.length() >= BODY_MAX - 1 && rest.length() >= MIN_CUT_QUOTE && key.startsWith(rest)) {
                return true;
            }
        }
        return false;
    }
}
