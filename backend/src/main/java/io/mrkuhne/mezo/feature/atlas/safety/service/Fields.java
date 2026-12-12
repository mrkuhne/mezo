package io.mrkuhne.mezo.feature.atlas.safety.service;

import java.time.DateTimeException;
import java.time.LocalDate;
import java.util.Map;

/** Lenient readers for the guard: an odd value is "not there", never an error (the card's own handler judges form). */
final class Fields {

    private Fields() {
    }

    static Double num(Map<String, Object> m, String key) {
        Object v = m.get(key);
        if (v instanceof Number n) {
            return n.doubleValue();
        }
        if (v instanceof String s && !s.isBlank()) {
            try {
                return Double.parseDouble(s.trim().replace(',', '.'));
            } catch (NumberFormatException e) {
                return null;
            }
        }
        return null;
    }

    static String text(Map<String, Object> m, String key) {
        Object v = m.get(key);
        return v instanceof String s && !s.isBlank() ? s.trim() : null;
    }

    static LocalDate date(Map<String, Object> m, String key) {
        String t = text(m, key);
        if (t == null) {
            return null;
        }
        try {
            return LocalDate.parse(t);
        } catch (DateTimeException e) {
            return null;
        }
    }

    static String fmt(double v) {
        return v == Math.rint(v) ? Long.toString((long) v) : String.format(java.util.Locale.ROOT, "%.1f", v);
    }
}
