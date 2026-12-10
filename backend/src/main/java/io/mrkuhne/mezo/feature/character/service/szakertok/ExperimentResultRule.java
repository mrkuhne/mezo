package io.mrkuhne.mezo.feature.character.service.szakertok;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.List;

/**
 * The result of a council experiment, decided by code and never by the AI (mezo-r36n9.362): the days he followed it
 * („Igen”) against the days he did not („Nem”), by the measured value of the day after. Only days with a value count.
 * Fewer than {@value #MIN_DAYS_PER_SIDE} on either side is „kevés adat” — never a fake verdict.
 */
public final class ExperimentResultRule {

    public static final int MIN_DAYS_PER_SIDE = 5;
    public static final String BETTER = "better";
    public static final String WORSE = "worse";
    public static final String SAME = "same";
    public static final String INSUFFICIENT = "insufficient";

    /** One answered day: did he follow it, and the measured value of the day after (null = nothing measured). */
    public record Pair(boolean did, BigDecimal value) {}

    public record Result(String verdict, BigDecimal yesMean, BigDecimal noMean, int yesDays, int noDays) {}

    private ExperimentResultRule() {}

    public static Result evaluate(List<Pair> days, String expectedDirection, BigDecimal epsilon) {
        List<BigDecimal> yes = days.stream().filter(p -> p.did() && p.value() != null).map(Pair::value).toList();
        List<BigDecimal> no = days.stream().filter(p -> !p.did() && p.value() != null).map(Pair::value).toList();
        BigDecimal yesMean = mean(yes);
        BigDecimal noMean = mean(no);
        if (yes.size() < MIN_DAYS_PER_SIDE || no.size() < MIN_DAYS_PER_SIDE) {
            return new Result(INSUFFICIENT, yesMean, noMean, yes.size(), no.size());
        }
        BigDecimal diff = yesMean.subtract(noMean);
        String verdict;
        if (diff.abs().compareTo(epsilon) <= 0) {
            verdict = SAME;
        } else {
            boolean up = diff.signum() > 0;
            boolean expectedUp = !"down".equals(expectedDirection);
            verdict = (up == expectedUp) ? BETTER : WORSE;
        }
        return new Result(verdict, yesMean, noMean, yes.size(), no.size());
    }

    private static BigDecimal mean(List<BigDecimal> values) {
        if (values.isEmpty()) {
            return null;
        }
        return values.stream().reduce(BigDecimal.ZERO, BigDecimal::add)
                .divide(BigDecimal.valueOf(values.size()), 2, RoundingMode.HALF_UP);
    }
}
