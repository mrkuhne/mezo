package io.mrkuhne.mezo.feature.companion.eval;

import java.math.BigDecimal;
import java.util.Arrays;

/**
 * The shares of the 70 USD Claude budget (mezo-r36n9.534). A run names its share with {@code -Dmezo.eval.phase};
 * there is no default, so the reserve is only ever spent by someone who wrote its name.
 */
public enum EvalPhase {
    SMOKE("1.4"), MEASURE("15"), REMEASURE("8.1"), TUNE("24.6"), CONFIRM("20.9"), RESERVE("0");

    private final BigDecimal shareUsd;

    EvalPhase(String shareUsd) {
        this.shareUsd = new BigDecimal(shareUsd);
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
