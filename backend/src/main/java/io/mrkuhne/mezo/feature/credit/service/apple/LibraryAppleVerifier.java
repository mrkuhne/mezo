package io.mrkuhne.mezo.feature.credit.service.apple;

import com.apple.itunes.storekit.model.Environment;
import com.apple.itunes.storekit.model.JWSTransactionDecodedPayload;
import com.apple.itunes.storekit.model.ResponseBodyV2DecodedPayload;
import com.apple.itunes.storekit.verification.SignedDataVerifier;
import com.apple.itunes.storekit.verification.VerificationException;
import io.mrkuhne.mezo.feature.credit.config.CreditProperties;
import java.io.IOException;
import java.io.InputStream;
import java.time.Instant;
import java.util.Set;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Component;

/**
 * The App Store Server Library's {@link SignedDataVerifier}: the JWS chain up to Apple Root CA - G3 (bundled public
 * certificate), the bundle id, the app id and the environment. With {@code acceptXcode} a local StoreKit-configuration
 * transaction (signed by Xcode, not Apple) is accepted too — dev profile only.
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class LibraryAppleVerifier implements AppleVerifier {

    private static final String ROOT = "apple/AppleRootCA-G3.cer";

    private final CreditProperties properties;
    private volatile SignedDataVerifier verifier;

    @Override
    public AppleTransaction transaction(String signedTransaction) {
        try {
            return map(verifier().verifyAndDecodeTransaction(signedTransaction));
        } catch (AppleVerificationException e) {
            throw e;
        } catch (VerificationException | RuntimeException e) {
            log.info("apple transaction did not verify: {}", e.toString());
            throw new AppleVerificationException();
        }
    }

    @Override
    public AppleNotification notification(String signedPayload) {
        try {
            SignedDataVerifier v = verifier();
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
        } catch (AppleVerificationException e) {
            throw e;
        } catch (VerificationException | RuntimeException e) {
            log.info("apple notification did not verify: {}", e.toString());
            throw new AppleVerificationException();
        }
    }

    private static AppleTransaction map(JWSTransactionDecodedPayload t) {
        return new AppleTransaction(t.getTransactionId(), t.getOriginalTransactionId(), t.getProductId(),
                t.getAppAccountToken(),
                t.getExpiresDate() == null ? null : Instant.ofEpochMilli(t.getExpiresDate()),
                t.getRevocationDate() == null ? null : Instant.ofEpochMilli(t.getRevocationDate()));
    }

    private SignedDataVerifier verifier() {
        SignedDataVerifier v = verifier;
        if (v != null) {
            return v;
        }
        CreditProperties.Apple apple = properties.apple();
        if (apple == null || apple.bundleId() == null || apple.bundleId().isBlank()) {
            log.warn("mezo.credit.apple is not configured; purchases cannot be verified");
            throw new AppleVerificationException();
        }
        Environment env = Environment.fromValue(apple.environment());
        if (env == Environment.XCODE && !apple.acceptXcode()) {
            log.warn("Xcode-signed purchases are not accepted here");
            throw new AppleVerificationException();
        }
        try (InputStream root = new ClassPathResource(ROOT).getInputStream()) {
            byte[] bytes = root.readAllBytes();
            v = new SignedDataVerifier(Set.of(new java.io.ByteArrayInputStream(bytes)), apple.bundleId(),
                    apple.appAppleId(), env, env == Environment.PRODUCTION);
        } catch (IOException e) {
            log.error("Apple root certificate missing", e);
            throw new AppleVerificationException();
        }
        verifier = v;
        return v;
    }
}
