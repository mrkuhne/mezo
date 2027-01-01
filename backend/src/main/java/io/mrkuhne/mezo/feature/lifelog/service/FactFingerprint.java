package io.mrkuhne.mezo.feature.lifelog.service;

import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.HexFormat;
import java.util.List;
import java.util.stream.Collectors;

/**
 * A short sign of a set of facts: it changes when something was logged, edited or deleted, and only then. The order of
 * the rows, the moment of saving and what the app works out by itself (a meal's score, a habit the night settles) are not in it.
 */
final class FactFingerprint {

    private static final String FIELD = "\u001f";
    private static final String FACT = "\u001e";

    private FactFingerprint() {
    }

    static String of(List<LifeFact> facts) {
        String signed = facts.stream().filter(fact -> !fact.settled()).map(FactFingerprint::sign).sorted().collect(Collectors.joining(FACT));
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                .digest(signed.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            throw new AssertionError("Every Java runtime has SHA-256", e);
        }
    }

    private static String sign(LifeFact fact) {
        String logged = fact.measures().entrySet().stream().filter(m -> !m.getKey().derived())
            .map(m -> m.getKey().name() + "=" + m.getValue()).collect(Collectors.joining(","));
        return String.join(FIELD, fact.type().name(), String.valueOf(fact.sourceId()), fact.day().toString(),
            String.valueOf(fact.at()), fact.status().name(), fact.headline(), fact.detail(), fact.note(), logged);
    }
}
