package io.mrkuhne.mezo.feature.companion.llm;

import io.mrkuhne.mezo.feature.companion.CompanionLlm.InlineImage;
import java.util.List;
import java.util.function.Supplier;

/**
 * Boop chat 1b (mezo-r36n9.313): the photos sent with the question of the chat turn running on this thread.
 * Bound for the whole turn, like {@link AnswerMode}, so every answering path (planner, tool loop, smart answer,
 * the streamed twins) sees them without threading a new argument through each signature. The adapter attaches
 * them only to a request whose user message IS the turn's question — a router or check call with its own text
 * never pays for the photos. Earlier turns never re-send bytes; their history carries a short note instead.
 */
public record TurnImages(String question, List<InlineImage> images) {

    public static final TurnImages NONE = new TurnImages(null, List.of());

    private static final ThreadLocal<TurnImages> CURRENT = new ThreadLocal<>();

    public TurnImages {
        images = images == null ? List.of() : List.copyOf(images);
    }

    /** The line put before a question that carries photos: answer from them, never log anything on its own. */
    public static String instruction(int count) {
        return "[A felhasználó " + count + " képet csatolt ehhez a kérdéshez. A képek alapján válaszolj. Semmit ne "
            + "rögzíts és ne állíts rögzítettnek magadtól; ha ételt látsz, legfeljebb ajánld fel, hogy rögzítheti.]\n";
    }

    /** The binding of this thread — {@link #NONE} outside a chat turn with photos. */
    public static TurnImages current() {
        TurnImages bound = CURRENT.get();
        return bound != null ? bound : NONE;
    }

    /** The photos to attach to a request whose user message is {@code userMessage}; empty unless it is the question. */
    public List<InlineImage> imagesFor(String userMessage) {
        return question != null && question.equals(userMessage) ? images : List.of();
    }

    /** Runs {@code body} with this binding on the thread, restoring the previous one (even on failure). */
    public <T> T bind(Supplier<T> body) {
        TurnImages previous = CURRENT.get();
        CURRENT.set(this);
        try {
            return body.get();
        } finally {
            if (previous != null) {
                CURRENT.set(previous);
            } else {
                CURRENT.remove();
            }
        }
    }
}
