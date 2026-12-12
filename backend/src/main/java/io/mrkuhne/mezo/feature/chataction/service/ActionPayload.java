package io.mrkuhne.mezo.feature.chataction.service;

import java.math.BigDecimal;
import java.time.DateTimeException;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * Typed reads of a card's JSON payload. It comes from the model, from the database or from the phone, so a number may
 * be an Integer, a Double or a string; anything unreadable is a {@code 400} naming the field, never a guess.
 */
public record ActionPayload(Map<String, Object> raw) {

    public boolean has(String key) {
        Object v = raw.get(key);
        return v != null && !(v instanceof String s && s.isBlank());
    }

    public String text(String key) {
        return has(key) ? raw.get(key).toString().trim() : null;
    }

    public String requireText(String key) {
        if (!has(key)) {
            throw ChatActionErrors.field(key);
        }
        return text(key);
    }

    public BigDecimal decimal(String key) {
        if (!has(key)) {
            return null;
        }
        try {
            return new BigDecimal(text(key).replace(',', '.'));
        } catch (NumberFormatException e) {
            throw ChatActionErrors.field(key);
        }
    }

    public BigDecimal requireDecimal(String key, String min, String max) {
        BigDecimal v = decimal(key);
        if (v == null || v.compareTo(new BigDecimal(min)) < 0 || v.compareTo(new BigDecimal(max)) > 0) {
            throw ChatActionErrors.field(key);
        }
        return v;
    }

    public Integer integer(String key, int min, int max) {
        BigDecimal v = decimal(key);
        if (v == null) {
            return null;
        }
        int rounded = v.setScale(0, java.math.RoundingMode.HALF_UP).intValue();
        if (rounded < min || rounded > max) {
            throw ChatActionErrors.field(key);
        }
        return rounded;
    }

    public int requireInteger(String key, int min, int max) {
        Integer v = integer(key, min, max);
        if (v == null) {
            throw ChatActionErrors.field(key);
        }
        return v;
    }

    public LocalDate date(String key, LocalDate fallback) {
        if (!has(key)) {
            return fallback;
        }
        try {
            return LocalDate.parse(text(key));
        } catch (DateTimeException e) {
            throw ChatActionErrors.field(key);
        }
    }

    /** {@code HH:mm}, null when absent. */
    public LocalTime time(String key) {
        if (!has(key)) {
            return null;
        }
        try {
            String t = text(key);
            return LocalTime.parse(t.length() == 4 ? "0" + t : t);
        } catch (DateTimeException e) {
            throw ChatActionErrors.field(key);
        }
    }

    public UUID uuid(String key) {
        if (!has(key)) {
            return null;
        }
        try {
            return UUID.fromString(text(key));
        } catch (IllegalArgumentException e) {
            throw ChatActionErrors.field(key);
        }
    }

    public UUID requireUuid(String key) {
        UUID v = uuid(key);
        if (v == null) {
            throw ChatActionErrors.field(key);
        }
        return v;
    }

    @SuppressWarnings("unchecked")
    public List<Map<String, Object>> list(String key) {
        if (!(raw.get(key) instanceof List<?> l)) {
            return List.of();
        }
        for (Object o : l) {
            if (!(o instanceof Map)) {
                throw ChatActionErrors.field(key);
            }
        }
        return (List<Map<String, Object>>) (List<?>) l;
    }

    /** An insertion-ordered map of the non-null pairs. */
    public static Map<String, Object> of(Object... pairs) {
        Map<String, Object> out = new LinkedHashMap<>();
        for (int i = 0; i < pairs.length; i += 2) {
            if (pairs[i + 1] != null) {
                out.put((String) pairs[i], pairs[i + 1]);
            }
        }
        return out;
    }
}
