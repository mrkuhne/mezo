package io.mrkuhne.mezo.feature.character.service.szakertok;

import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;

/**
 * mezo-r36n9.457: how a number-based weekly prediction reads on the Szakértők screens — the threshold („> 7”), what it
 * counts over the week („óra alvás · heti átlag”), last week's value („múlt héten 6,9”) and when it turns out. Pure.
 */
public final class WeeklyPredictionView {

    /** A pending weekly prediction closes on the Monday after its week. */
    public static final String PENDING_NOTE = "hétfő reggel kiderül";

    /** Its week is over but the data was too thin: the daily check keeps trying until the Monday after next. */
    public static final String WAITING_NOTE = "kevés volt az adat, jövő hétfőn újra megnézem";

    private WeeklyPredictionView() {}

    /** The pending line: „hétfő reggel kiderül” while its week runs, the waiting line once the week is over. */
    public static String pendingNote(LocalDate validTo, LocalDate today) {
        return validTo != null && validTo.isBefore(today) ? WAITING_NOTE : PENDING_NOTE;
    }

    /** „> 7”, „< 6,5” — the comparison and the threshold without trailing zeros. */
    public static String value(String op, BigDecimal target) {
        return (PredictionEntity.OP_LT.equals(op) ? "<" : ">") + " " + SzakertokFeedService.plain(target);
    }

    /** What the threshold counts over the week. */
    public static String metricLabel(String metric) {
        return switch (metric) {
            case PredictionEntity.METRIC_SLEEP_AVG -> "óra alvás · heti átlag";
            case PredictionEntity.METRIC_TRAINING_VOLUME -> "edzés a héten";
            default -> "kg · heti átlag";
        };
    }

    /** „múlt héten 6,9” (whole workouts, one decimal for averages); null without a value. */
    public static String baseline(String metric, BigDecimal value) {
        if (value == null) {
            return null;
        }
        String number = PredictionEntity.METRIC_TRAINING_VOLUME.equals(metric)
                ? value.setScale(0, RoundingMode.HALF_UP).toPlainString()
                : value.setScale(1, RoundingMode.HALF_UP).toPlainString().replace('.', ',');
        return "múlt héten " + number;
    }
}
