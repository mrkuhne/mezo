package io.mrkuhne.mezo.feature.credit.service.apple;

import com.apple.itunes.storekit.model.Environment;
import com.apple.itunes.storekit.model.JWSTransactionDecodedPayload;
import com.apple.itunes.storekit.model.ResponseBodyV2DecodedPayload;
import com.apple.itunes.storekit.verification.SignedDataVerifier;
import com.apple.itunes.storekit.verification.VerificationException;
import io.mrkuhne.mezo.feature.credit.config.CreditProperties;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Component;

/**
 * The App Store Server Library's {@link SignedDataVerifier}: the JWS chain up to Apple Root CA - G3 (bundled public
 * certificate), the bundle id, the app id and the environment. {@code environment=Production} verifies against
 * Production first and falls back to Sandbox (Apple's recommended pattern: App Review buys with sandbox accounts against
 * the production server; sandbox builds come only from the owner's own team). {@code Sandbox} checks Sandbox only;
 * {@code Xcode} (a local StoreKit configuration, signed by Xcode) only with {@code acceptXcode} — dev profile.
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class LibraryAppleVerifier implements AppleVerifier {

    private static final String ROOT = "apple/AppleRootCA-G3.cer";

    private final CreditProperties properties;
    private volatile List<SignedDataVerifier> verifiers;

    /** Which environments to try, in order (review finding 2). Production needs the app's Apple id. */
    static List<Environment> environments(CreditProperties.Apple apple) {
        Environment configured = Environment.fromValue(apple.environment());
        if (configured == Environment.XCODE) {
            return apple.acceptXcode() ? List.of(Environment.XCODE) : List.of();
        }
        if (configured == Environment.PRODUCTION) {
            return apple.appAppleId() == null ? List.of(Environment.SANDBOX)
                    : List.of(Environment.PRODUCTION, Environment.SANDBOX);
        }
        return List.of(Environment.SANDBOX);
    }

    @Override
    public AppleTransaction transaction(String signedTransaction) {
        for (SignedDataVerifier v : verifiers()) {
            try {
                return map(v.verifyAndDecodeTransaction(signedTransaction));
            } catch (VerificationException | RuntimeException e) {
                log.debug("apple transaction did not verify in one environment: {}", e.toString());
            }
        }
        log.info("apple transaction did not verify");
        throw new AppleVerificationException();
    }

    @Override
    public AppleNotification notification(String signedPayload) {
        for (SignedDataVerifier v : verifiers()) {
            try {
                ResponseBodyV2DecodedPayload n = v.verifyAndDecodeNotification(signedPayload);
                AppleTransaction tx = null;
                String renewal = null;
                if (n.getData() != null) {
                    if (n.getData().getSignedTransactionInfo() != null) {
                        tx = map(v.verifyAndDecodeTransaction(n.getData().getSignedTransactionInfo()));
                    }
                    if (n.getData().getSignedRenewalInfo() != null) {
                        renewal = v.verifyAndDecodeRenewalInfo(n.getData().getSignedRenewalInfo()).getAutoRenewProductId();
                    }
                }
                return new AppleNotification(n.getNotificationType() == null ? null : n.getNotificationType().getValue(),
                        n.getSubtype() == null ? null : n.getSubtype().getValue(), tx, renewal);
            } catch (VerificationException | RuntimeException e) {
                log.debug("apple notification did not verify in one environment: {}", e.toString());
            }
        }
        log.info("apple notification did not verify");
        throw new AppleVerificationException();
    }

    private static AppleTransaction map(JWSTransactionDecodedPayload t) {
        return new AppleTransaction(t.getTransactionId(), t.getOriginalTransactionId(), t.getProductId(),
                t.getAppAccountToken(),
                t.getExpiresDate() == null ? null : Instant.ofEpochMilli(t.getExpiresDate()),
                t.getRevocationDate() == null ? null : Instant.ofEpochMilli(t.getRevocationDate()));
    }

    private List<SignedDataVerifier> verifiers() {
        List<SignedDataVerifier> v = verifiers;
        if (v != null) {
            return v;
        }
        CreditProperties.Apple apple = properties.apple();
        if (apple == null || apple.bundleId() == null || apple.bundleId().isBlank()) {
            log.warn("mezo.credit.apple is not configured; purchases cannot be verified");
            throw new AppleVerificationException();
        }
        byte[] root;
        try (InputStream in = new ClassPathResource(ROOT).getInputStream()) {
            root = in.readAllBytes();
        } catch (IOException e) {
            log.error("Apple root certificate missing", e);
            throw new AppleVerificationException();
        }
        List<SignedDataVerifier> built = new ArrayList<>();
        for (Environment env : environments(apple)) {
            built.add(new SignedDataVerifier(Set.of(new ByteArrayInputStream(root)), apple.bundleId(),
                    env == Environment.PRODUCTION ? apple.appAppleId() : null, env, env == Environment.PRODUCTION));
        }
        if (built.isEmpty()) {
            log.warn("no App Store environment is accepted here (Xcode without accept-xcode)");
            throw new AppleVerificationException();
        }
        verifiers = List.copyOf(built);
        return verifiers;
    }
}
