package io.mrkuhne.mezo.feature.atlas.vision.parse;

import java.text.Normalizer;
import java.time.DateTimeException;
import java.time.LocalDate;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Tolerant date reading: ISO, {@code yyyy.MM.dd.}, {@code dd.MM.yyyy}, {@code dd/MM/yyyy} and {@code MM/dd/yyyy}
 * (the slash form is read day-first when both orders are possible and flagged ambiguous), month names in Hungarian and
 * English. A date that does not exist is empty.
 */
public final class ImportDates {

    /** A read date; {@code ambiguous} is true when day and month could be swapped. */
    public record Parsed(LocalDate date, boolean ambiguous) {
    }

    private static final Pattern ISO = Pattern.compile("(?<!\\d)(\\d{4})-(\\d{1,2})-(\\d{1,2})(?!\\d)");
    private static final Pattern HU = Pattern.compile("(?<!\\d)(\\d{4})\\.\\s*(\\d{1,2})\\.\\s*(\\d{1,2})\\.?(?!\\d)");
    private static final Pattern YMD_SLASH = Pattern.compile("(?<!\\d)(\\d{4})/(\\d{1,2})/(\\d{1,2})(?!\\d)");
    private static final Pattern DMY_DOT = Pattern.compile("(?<!\\d)(\\d{1,2})[.-](\\d{1,2})[.-](\\d{4})(?!\\d)");
    private static final Pattern SLASH = Pattern.compile("(?<!\\d)(\\d{1,2})/(\\d{1,2})/(\\d{4})(?!\\d)");
    private static final Pattern YEAR_MONTHNAME_DAY = Pattern.compile("(?<!\\d)(\\d{4})\\.?\\s*(\\p{L}{3,})\\.?\\s*(\\d{1,2})\\.?(?!\\d)");
    private static final Pattern DAY_MONTHNAME_YEAR = Pattern.compile("(?<!\\d)(\\d{1,2})\\.?\\s*(\\p{L}{3,})\\.?,?\\s*(\\d{4})(?!\\d)");
    private static final Pattern MONTHNAME_DAY_YEAR = Pattern.compile("(\\p{L}{3,})\\.?\\s+(\\d{1,2})(?:st|nd|rd|th)?,?\\s+(\\d{4})(?!\\d)");

    private static final Map<String, Integer> MONTHS = Map.ofEntries(
        Map.entry("jan", 1), Map.entry("feb", 2), Map.entry("mar", 3), Map.entry("apr", 4), Map.entry("may", 5),
        Map.entry("maj", 5), Map.entry("jun", 6), Map.entry("jul", 7), Map.entry("aug", 8), Map.entry("sep", 9),
        Map.entry("oct", 10), Map.entry("okt", 10), Map.entry("nov", 11), Map.entry("dec", 12));

    private ImportDates() {
    }

    public static Optional<Parsed> parse(String text) {
        if (text == null || text.isBlank()) {
            return Optional.empty();
        }
        String t = text.strip();
        Matcher m = ISO.matcher(t);
        if (m.find()) {
            return date(i(m, 1), i(m, 2), i(m, 3), false);
        }
        m = HU.matcher(t);
        if (m.find()) {
            return date(i(m, 1), i(m, 2), i(m, 3), false);
        }
        m = YMD_SLASH.matcher(t);
        if (m.find()) {
            return date(i(m, 1), i(m, 2), i(m, 3), false);
        }
        m = DMY_DOT.matcher(t);
        if (m.find()) {
            return date(i(m, 3), i(m, 2), i(m, 1), false);
        }
        m = SLASH.matcher(t);
        if (m.find()) {
            int a = i(m, 1);
            int b = i(m, 2);
            if (a > 12) {
                return date(i(m, 3), b, a, false);
            }
            if (b > 12) {
                return date(i(m, 3), a, b, false);
            }
            return date(i(m, 3), b, a, a != b); // day-first, flagged when the swap would be a different day
        }
        m = YEAR_MONTHNAME_DAY.matcher(t);
        if (m.find() && month(m.group(2)) > 0) {
            return date(i(m, 1), month(m.group(2)), i(m, 3), false);
        }
        m = DAY_MONTHNAME_YEAR.matcher(t);
        if (m.find() && month(m.group(2)) > 0) {
            return date(i(m, 3), month(m.group(2)), i(m, 1), false);
        }
        m = MONTHNAME_DAY_YEAR.matcher(t);
        if (m.find() && month(m.group(1)) > 0) {
            return date(i(m, 3), month(m.group(1)), i(m, 2), false);
        }
        return Optional.empty();
    }

    private static int i(Matcher m, int group) {
        return Integer.parseInt(m.group(group));
    }

    private static int month(String name) {
        String folded = Normalizer.normalize(name, Normalizer.Form.NFD).replaceAll("\\p{M}+", "").toLowerCase(Locale.ROOT);
        return MONTHS.getOrDefault(folded.substring(0, 3), 0);
    }

    private static Optional<Parsed> date(int year, int month, int day, boolean ambiguous) {
        try {
            return Optional.of(new Parsed(LocalDate.of(year, month, day), ambiguous));
        } catch (DateTimeException e) {
            return Optional.empty();
        }
    }
}
