package io.mrkuhne.mezo.feature.credit.service.apple;

import static org.assertj.core.api.Assertions.assertThat;

import com.apple.itunes.storekit.model.Environment;
import io.mrkuhne.mezo.feature.credit.config.CreditProperties;
import org.junit.jupiter.api.Test;

/** Review finding 2: production verifies against Production first, then Sandbox (App Review buys in Sandbox). */
class LibraryAppleVerifierTest {

    @Test
    void productionTriesProductionThenSandbox() {
        var apple = new CreditProperties.Apple("io.mrkuhne.boop", 123L, "Production", false);
        assertThat(LibraryAppleVerifier.environments(apple)).containsExactly(Environment.PRODUCTION, Environment.SANDBOX);
    }

    @Test
    void productionWithoutAnAppIdCanOnlyCheckSandbox() {
        var apple = new CreditProperties.Apple("io.mrkuhne.boop", null, "Production", false);
        assertThat(LibraryAppleVerifier.environments(apple)).containsExactly(Environment.SANDBOX);
    }

    @Test
    void xcodeOnlyWhenAccepted() {
        assertThat(LibraryAppleVerifier.environments(new CreditProperties.Apple("b", null, "Xcode", false))).isEmpty();
        assertThat(LibraryAppleVerifier.environments(new CreditProperties.Apple("b", null, "Xcode", true)))
                .containsExactly(Environment.XCODE);
        assertThat(LibraryAppleVerifier.environments(new CreditProperties.Apple("b", null, "Sandbox", false)))
                .containsExactly(Environment.SANDBOX);
    }
}
