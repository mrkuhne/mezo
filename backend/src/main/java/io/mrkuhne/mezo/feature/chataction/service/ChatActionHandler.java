package io.mrkuhne.mezo.feature.chataction.service;

import java.time.Duration;
import java.util.Map;
import java.util.UUID;

/**
 * One card type. Every method works through the domain's own service, never its tables. An invalid or incomplete
 * payload is a {@code 400}; a payload that no longer fits the world (the session is done, the day has passed) is a
 * {@code 404/409/422}, which turns the card into an expired one.
 */
public interface ChatActionHandler {

    String type();

    /**
     * Checks {@code input} (the model's draft, or the card as the owner edited it) and returns the full payload the
     * card shows: identifiers resolved, defaults filled, display names added. Writes nothing.
     */
    Map<String, Object> prepare(UUID owner, Map<String, Object> input);

    /**
     * Writes the prepared payload through the domain service, inside the caller's transaction, and returns what
     * {@link #undo} needs. {@code ref} is the card's id: the idempotency key where the service takes one.
     */
    Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload);

    /**
     * Takes {@link #execute} back, inside the caller's transaction. An item changed elsewhere since is never
     * overwritten: {@link ChatActionErrors#changed()}. One already gone counts as taken back.
     */
    void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo);

    /** The card in a few Hungarian words, for the prompt's block. */
    String line(Map<String, Object> payload);

    /**
     * What an untapped earlier card of this type must match to be replaced by {@code payload} (one weight a day, one
     * move of a session); null = cards of this type add up (a second glass of water), only a correction replaces.
     */
    default String slot(Map<String, Object> payload) {
        return null;
    }

    /** How long an untapped card lives; null = until the end of the owner's day. */
    default Duration validFor() {
        return null;
    }

    /**
     * A plan (mezo-r36n9.414): on a correction {@link #prepare} also gets the open card's payload under
     * {@link PlanDraft#PREVIOUS}, keeps what was not mentioned and names what moved under {@link PlanDraft#CHANGED}.
     */
    default boolean keepsPrevious() {
        return false;
    }

    /** For cards that add up: is {@code b} the one a correction {@code a} most likely means? */
    default boolean sameThing(Map<String, Object> a, Map<String, Object> b) {
        return false;
    }
}
