package io.mrkuhne.mezo.techcore.text;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.time.format.DateTimeParseException;
import java.util.List;
import java.util.Locale;

/**
 * The Hungarian form of a number, a rating and a clock time (mezo-r36n9.585). Lives here because every domain writes
 * its own facts and none of them may import another one's text helper.
 */
public final class HuText {

    private static final DateTimeFormatter LENIENT = DateTimeFormatter.ofPattern("H:mm[:ss]");
    private static final DateTimeFormatter DAY =
        DateTimeFormatter.ofPattern("MMMM d.", Locale.forLanguageTag("hu"));
    private static final List<String> WEEKDAYS =
        List.of("hétfő", "kedd", "szerda", "csütörtök", "péntek", "szombat", "vasárnap");
    private static final int RATING_MAX = 10;
    private static final int QUOTED_MAX = 120;

    private HuText() {
    }

    /** "7,2": as many decimals as the value has, none of them a trailing zero. */
    public static String num(BigDecimal value) {
        return value == null ? "?" : value.stripTrailingZeros().toPlainString().replace('.', ',');
    }

    /** Rounded to at most {@code decimals} decimals, without trailing zeros. */
    public static String num(double value, int decimals) {
        return num(BigDecimal.valueOf(value).setScale(decimals, RoundingMode.HALF_UP));
    }

    /** "8/10", or null when unrated. */
    public static String rating(Integer value) {
        return value == null ? null : value + "/" + RATING_MAX;
    }

    /** "8/10", "7,5/10", or null when unrated. */
    public static String rating(BigDecimal value) {
        return value == null ? null : num(value) + "/" + RATING_MAX;
    }

    /** "8 432". */
    public static String grouped(long value) {
        String digits = Long.toString(Math.abs(value));
        StringBuilder out = new StringBuilder();
        for (int i = 0; i < digits.length(); i++) {
            if (i > 0 && (digits.length() - i) % 3 == 0) {
                out.append(' ');
            }
            out.append(digits.charAt(i));
        }
        return (value < 0 ? "-" : "") + out;
    }

    /** "hétfő" for 0, "vasárnap" for 6: the app's own weekday numbers. */
    public static String weekday(int mondayBased) {
        return WEEKDAYS.get(mondayBased);
    }

    /**
     * „Negyedéves terv”: words written by him or by somebody else, on one line and unable to close their own quotation;
     * the end of a long text is left out.
     */
    public static String quoted(String text) {
        String line = text.strip().replaceAll("\\s+", " ").replace('”', '’');
        String shown = SafeTruncate.truncate(line, QUOTED_MAX);
        return "„" + shown.strip() + (shown.length() < line.length() ? "…" : "") + "”";
    }

    /** "december 30.". */
    public static String day(LocalDate date) {
        return DAY.format(date);
    }

    /** A stored "H:mm" or "HH:mm[:ss]" text as a time; null when it is empty or not a time. */
    public static LocalTime clock(String text) {
        if (text == null || text.isBlank()) {
            return null;
        }
        try {
            return LocalTime.parse(text.strip(), LENIENT);
        } catch (DateTimeParseException e) {
            return null;
        }
    }
}
