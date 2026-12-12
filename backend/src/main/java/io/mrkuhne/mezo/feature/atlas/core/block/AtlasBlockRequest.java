package io.mrkuhne.mezo.feature.atlas.core.block;

import java.time.LocalDate;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.OptionalInt;
import java.util.UUID;

/**
 * What a model (or a caller) asks to be shown: a block {@code kind} plus loose parameters. The typed reads are
 * lenient: a missing or unreadable value yields empty, never an exception.
 */
public record AtlasBlockRequest(String kind, Map<String, Object> params) {

    public AtlasBlockRequest {
        params = params == null ? Map.of() : params;
    }

    public Optional<String> text(String key) {
        Object v = params.get(key);
        if (v instanceof String s) {
            return s.isBlank() ? Optional.empty() : Optional.of(s.strip());
        }
        if (v instanceof Number || v instanceof Boolean) {
            return Optional.of(String.valueOf(v));
        }
        return Optional.empty();
    }

    public OptionalInt integer(String key) {
        Object v = params.get(key);
        try {
            if (v instanceof Integer i) {
                return OptionalInt.of(i);
            }
            if (v instanceof Number n) {
                double d = n.doubleValue();
                return d == Math.rint(d) && Math.abs(d) <= Integer.MAX_VALUE ? OptionalInt.of((int) d) : OptionalInt.empty();
            }
            if (v instanceof String s && !s.isBlank()) {
                return OptionalInt.of(Integer.parseInt(s.strip()));
            }
        } catch (NumberFormatException e) {
            return OptionalInt.empty();
        }
        return OptionalInt.empty();
    }

    public Optional<LocalDate> date(String key) {
        Object v = params.get(key);
        if (v instanceof LocalDate d) {
            return Optional.of(d);
        }
        if (v instanceof String s && !s.isBlank()) {
            try {
                return Optional.of(LocalDate.parse(s.strip()));
            } catch (DateTimeParseException e) {
                return Optional.empty();
            }
        }
        return Optional.empty();
    }

    public Optional<UUID> uuid(String key) {
        Object v = params.get(key);
        if (v instanceof UUID u) {
            return Optional.of(u);
        }
        if (v instanceof String s && !s.isBlank()) {
            try {
                return Optional.of(UUID.fromString(s.strip()));
            } catch (IllegalArgumentException e) {
                return Optional.empty();
            }
        }
        return Optional.empty();
    }

    /** A list of non-blank strings; a single string counts as a list of one; anything else is empty. */
    public List<String> texts(String key) {
        Object v = params.get(key);
        if (v instanceof String s) {
            return s.isBlank() ? List.of() : List.of(s.strip());
        }
        if (v instanceof Collection<?> items) {
            List<String> out = new ArrayList<>();
            for (Object item : items) {
                if (item instanceof String s && !s.isBlank()) {
                    out.add(s.strip());
                }
            }
            return out;
        }
        return List.of();
    }

    public boolean flag(String key) {
        Object v = params.get(key);
        return v instanceof Boolean b ? b : v instanceof String s && "true".equalsIgnoreCase(s.strip());
    }
}
