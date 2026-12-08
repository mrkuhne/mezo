package io.mrkuhne.mezo.feature.meal.service;

import io.mrkuhne.mezo.feature.meal.service.MealRecognition.AmountSource;
import io.mrkuhne.mezo.feature.meal.service.MealRecognition.RecognizedItem;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.Comparator;
import java.util.List;

/**
 * Where a draft line's amount starts (mezo-r36n9.303): what he SAID wins; else the median of what he logged of
 * that item before (his usual); else the model's estimate from the photo. Pure. The caller passes the past amounts
 * already in the unit of the line it will draft (the item's serving basis) and converts an estimate into that
 * unit itself ({@code toBasisAmount}), so {@code unit} here is always the item's own.
 */
public final class MealAmountPrior {

    /** His usual needs at least this many past logs. */
    static final int MIN_LOGS_FOR_USUAL = 3;

    public enum AmountBasis { STATED, USUAL, ESTIMATED }

    public record ResolvedAmount(BigDecimal amount, String unit, AmountBasis basis) {
    }

    private MealAmountPrior() {
    }

    public static ResolvedAmount resolve(RecognizedItem item, List<BigDecimal> pastAmountsInItemUnit) {
        if (item.amountSource() == AmountSource.STATED && item.amount() != null) {
            return new ResolvedAmount(item.amount(), item.unit(), AmountBasis.STATED);
        }
        if (pastAmountsInItemUnit != null && pastAmountsInItemUnit.size() >= MIN_LOGS_FOR_USUAL) {
            return new ResolvedAmount(median(pastAmountsInItemUnit), item.unit(), AmountBasis.USUAL);
        }
        return new ResolvedAmount(item.amount(), item.unit(), AmountBasis.ESTIMATED);
    }

    static BigDecimal median(List<BigDecimal> values) {
        List<BigDecimal> sorted = values.stream().sorted(Comparator.naturalOrder()).toList();
        int n = sorted.size();
        if (n % 2 == 1) {
            return sorted.get(n / 2);
        }
        return sorted.get(n / 2 - 1).add(sorted.get(n / 2)).divide(BigDecimal.valueOf(2), 1, RoundingMode.HALF_UP);
    }
}
