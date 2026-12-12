package io.mrkuhne.mezo.feature.atlas.view.metric;

import io.mrkuhne.mezo.api.dto.AtlasValue;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.Locale;

/** Writes numbers the way the owner reads them (decimal comma in Hungarian, point in English). Pure. */
public final class ViewFormat {

    public static final String DASH = "–";

    private ViewFormat() {
    }

    public static boolean en(String language) {
        return "en".equals(language);
    }

    public static String pick(String language, String hu, String en) {
        return en(language) ? en : hu;
    }

    /** A plain number: whole when whole or from 100 up, else one decimal. */
    public static String number(double v, String language) {
        double abs = Math.abs(v);
        String s = abs >= 100 || v == Math.rint(v) ? String.valueOf(Math.round(v)) : String.format(Locale.ROOT, "%.1f", v);
        return en(language) ? s : s.replace('.', ',');
    }

    /** A number with a fixed count of decimals. */
    public static String fixed(double v, int decimals, String language) {
        String s = BigDecimal.valueOf(v).setScale(decimals, RoundingMode.HALF_UP).toPlainString();
        return en(language) ? s : s.replace('.', ',');
    }

    public static AtlasValue value(MetricInfo info, Double v, String language) {
        if (v == null || !Double.isFinite(v)) {
            return AtlasValue.builder().formatted(DASH).unit(unitOrNull(info)).build();
        }
        return AtlasValue.builder()
            .value(BigDecimal.valueOf(v).setScale(2, RoundingMode.HALF_UP))
            .unit(unitOrNull(info))
            .formatted(text(info, v, language))
            .build();
    }

    /** The value as text with its unit, in the metric's own form. */
    public static String text(MetricInfo info, double v, String language) {
        return switch (info.form()) {
            case DURATION_HOURS -> duration(v, language);
            case CLOCK -> clock(v);
            case COUNT -> String.valueOf(Math.round(v)) + unitSuffix(info);
            case NUMBER -> number(v, language) + unitSuffix(info);
        };
    }

    /** The value in the metric's form without its unit (for ranges and axes). */
    public static String bare(MetricInfo info, double v, String language) {
        return switch (info.form()) {
            case DURATION_HOURS -> duration(v, language);
            case CLOCK -> clock(v);
            case COUNT -> String.valueOf(Math.round(v));
            case NUMBER -> number(v, language);
        };
    }

    public static String duration(double hours, String language) {
        long total = Math.round(hours * 60);
        long h = total / 60;
        long m = total % 60;
        return en(language) ? h + " h " + m + " min" : h + " ó " + m + " p";
    }

    public static String clock(double hour) {
        long total = Math.round(hour * 60);
        long h = (total / 60) % 24;
        long m = total % 60;
        return String.format(Locale.ROOT, "%02d:%02d", h, m);
    }

    private static String unitSuffix(MetricInfo info) {
        String u = info.unit();
        if (u == null || u.isBlank()) {
            return "";
        }
        return u.startsWith("/") || u.startsWith("%") ? u : " " + u;
    }

    private static String unitOrNull(MetricInfo info) {
        return info.unit() == null || info.unit().isBlank() ? null : info.unit();
    }
}
