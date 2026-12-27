package io.mrkuhne.mezo.feature.companion.eval;

import java.math.BigDecimal;
import java.util.Arrays;

/**
 * The shares of the 70 USD Claude budget (mezo-r36n9.534). A run names its share with {@code -Dmezo.eval.phase};
 * there is no default, so the reserve is only ever spent by someone who wrote its name.
 */
public enum EvalPhase {
    SMOKE(3), MEASURE(15), REMEASURE(9), TUNE(25), CONFIRM(14), RESERVE(4);

    private final BigDecimal shareUsd;

    EvalPhase(int shareUsd) {
        this.shareUsd = BigDecimal.valueOf(shareUsd);
    }

    public BigDecimal shareUsd() {
        return shareUsd;
    }

    public static EvalPhase fromProperty() {
        String raw = System.getProperty("mezo.eval.phase");
        if (raw == null || raw.isBlank()) {
            throw new IllegalStateException("Name the budget share: -Dmezo.eval.phase=" + Arrays.toString(values()));
        }
        return valueOf(raw.trim());
    }
}
