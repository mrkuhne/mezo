package io.mrkuhne.mezo.feature.atlas.vision.parse;

import java.util.Optional;
import java.util.OptionalDouble;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** Tolerant number reading: decimal comma, thousands separators (space, dot, comma, apostrophe), a trailing unit. */
public final class ImportNumbers {

    /** A cell split into its number text and what follows it (the unit). */
    public record ValueUnit(String numberText, String unit) {
    }

    private static final Pattern VALUE_UNIT = Pattern.compile(
        "^\\s*([-+]?\\d(?:[\\d .,'’ ]*\\d)?)\\s*(.*?)\\s*$");

    private ImportNumbers() {
    }

    /** "82,4 kg" -> ("82,4", "kg"); empty when the text does not start with a number. */
    public static Optional<ValueUnit> split(String cell) {
        if (cell == null) {
            return Optional.empty();
        }
        Matcher m = VALUE_UNIT.matcher(cell);
        if (!m.matches()) {
            return Optional.empty();
        }
        return Optional.of(new ValueUnit(m.group(1), m.group(2)));
    }

    /** The number behind a written one, or empty when it is not unambiguously a number. */
    public static OptionalDouble parse(String text) {
        if (text == null) {
            return OptionalDouble.empty();
        }
        String t = text.strip().replace(" ", "").replace(" ", "").replace("'", "").replace("’", "");
        if (t.isEmpty() || !t.matches("[-+]?\\d[\\d.,]*")) {
            return OptionalDouble.empty();
        }
        String sign = "";
        if (t.startsWith("-") || t.startsWith("+")) {
            sign = t.substring(0, 1).equals("-") ? "-" : "";
            t = t.substring(1);
        }
        int lastDot = t.lastIndexOf('.');
        int lastComma = t.lastIndexOf(',');
        String normal;
        if (lastDot >= 0 && lastComma >= 0) {
            char decimal = lastDot > lastComma ? '.' : ',';
            char group = decimal == '.' ? ',' : '.';
            normal = t.replace(String.valueOf(group), "").replace(decimal, '.');
        } else if (lastComma >= 0) {
            normal = t.matches("[1-9]\\d{0,2}(,\\d{3})+") ? t.replace(",", "") : (t.indexOf(',') == lastComma ? t.replace(',', '.') : null);
        } else if (lastDot >= 0) {
            normal = t.indexOf('.') == lastDot ? t : (t.matches("[1-9]\\d{0,2}(\\.\\d{3})+") ? t.replace(".", "") : null);
        } else {
            normal = t;
        }
        if (normal == null) {
            return OptionalDouble.empty();
        }
        try {
            double v = Double.parseDouble(sign + normal);
            return Double.isFinite(v) ? OptionalDouble.of(v) : OptionalDouble.empty();
        } catch (NumberFormatException e) {
            return OptionalDouble.empty();
        }
    }
}
