package io.mrkuhne.mezo.feature.fuel.service;

import java.util.UUID;

/**
 * Consumer-owned LLM port (ADR 0012): fuel owns the interface, companion provides the adapter,
 * so feature/fuel never imports feature/companion. Used ONLY by the gated "judge my split"
 * slot-plan evaluate endpoint (mezo-7102) — a stateless, auth-gated-only call, nothing persisted.
 */
public interface SlotPlanLlm {
    /** One-shot completion on the cheap chat tier; what the app knows of {@code user} goes along with the message. */
    String complete(UUID user, String systemPrompt, String userMessage);
}
