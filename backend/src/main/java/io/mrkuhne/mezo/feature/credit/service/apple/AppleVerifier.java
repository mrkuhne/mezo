package io.mrkuhne.mezo.feature.credit.service.apple;

import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.Instant;
import java.util.UUID;

/**
 * mezo-r36n9.458 Task 10: turns App Store JWS into trusted facts, or refuses. The real one checks the chain up to
 * Apple's root ({@link LibraryAppleVerifier}); tests inject a fake.
 */
public interface AppleVerifier {

    /** @throws AppleVerificationException when the JWS does not verify */
    AppleTransaction transaction(String signedTransaction);

    /** @throws AppleVerificationException when the payload does not verify */
    AppleNotification notification(String signedPayload);

    /** One verified transaction. {@code expiresAt} only for subscriptions; {@code revokedAt} after a refund. */
    record AppleTransaction(String transactionId, String originalTransactionId, String productId,
                            UUID appAccountToken, Instant expiresAt, Instant revokedAt) {
    }

    /** One verified notification: its type and subtype, the transaction it carries, the next renewal's product. */
    record AppleNotification(String type, String subtype, AppleTransaction transaction, String autoRenewProductId) {
    }

    /** Anything that is not a verifiable App Store JWS (HTTP 400, nothing changed). */
    class AppleVerificationException extends SystemRuntimeErrorException {
        public AppleVerificationException() {
            super(SystemMessage.error("CREDIT_APPLE_UNVERIFIED").build());
        }
    }
}
