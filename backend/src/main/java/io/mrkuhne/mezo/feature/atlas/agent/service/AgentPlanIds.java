package io.mrkuhne.mezo.feature.atlas.agent.service;

import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.UUID;

/** Name-based (version 5) ids: the idempotency key of a step is a pure function of the card id and the step index. */
public final class AgentPlanIds {

    private AgentPlanIds() {
    }

    public static UUID stepKey(UUID card, int stepIndex) {
        try {
            MessageDigest sha1 = MessageDigest.getInstance("SHA-1");
            sha1.update(ByteBuffer.allocate(16).putLong(card.getMostSignificantBits()).putLong(card.getLeastSignificantBits()).array());
            sha1.update(("step:" + stepIndex).getBytes(StandardCharsets.UTF_8));
            byte[] h = sha1.digest();
            h[6] = (byte) ((h[6] & 0x0f) | 0x50);
            h[8] = (byte) ((h[8] & 0x3f) | 0x80);
            ByteBuffer b = ByteBuffer.wrap(h, 0, 16);
            return new UUID(b.getLong(), b.getLong());
        } catch (NoSuchAlgorithmException e) {
            throw new io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException(
                io.mrkuhne.mezo.techcore.exception.SystemMessage.error("INTERNAL_ERROR").build(),
                org.springframework.http.HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }
}
