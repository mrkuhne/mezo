package io.mrkuhne.mezo.feature.atlas.vision.parse;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.text.Normalizer;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import org.springframework.http.HttpStatus;

/**
 * The unit table of the import (kg / lb / st, cm / in / m, kcal / kJ, g / oz, ml / l / fl oz, bpm, %, hours / minutes,
 * steps). Pure code: a unit it does not know is empty, never guessed. Every unit stores its factor to the dimension's
 * base unit (kg, cm, kcal, ml, bpm, %, hour, step), so any pair of one dimension converts through it.
 */
public final class UnitTable {

    /** One known unit. */
    public record Unit(String canonical, Dimension dimension, double toBase) {
    }

    private static final Map<String, Unit> BY_ALIAS = new HashMap<>();

    static {
        add(Dimension.MASS, "kg", 1.0, "kg", "kgs", "kilo", "kilogram", "kilograms", "kilogramm", "kilók");
        add(Dimension.MASS, "g", 0.001, "g", "gram", "grams", "gramm");
        add(Dimension.MASS, "lb", 0.45359237, "lb", "lbs", "pound", "pounds", "font");
        add(Dimension.MASS, "st", 6.35029318, "st", "stone", "stones");
        add(Dimension.MASS, "oz", 0.028349523125, "oz", "ounce", "ounces", "uncia");
        add(Dimension.LENGTH, "cm", 1.0, "cm", "centimeter", "centimetre", "centiméter");
        add(Dimension.LENGTH, "mm", 0.1, "mm", "milliméter", "millimeter");
        add(Dimension.LENGTH, "m", 100.0, "m", "meter", "metre", "méter");
        add(Dimension.LENGTH, "in", 2.54, "in", "inch", "inches", "\"", "hüvelyk");
        add(Dimension.ENERGY, "kcal", 1.0, "kcal", "kalória", "kaloria", "calories", "kalorie");
        add(Dimension.ENERGY, "kJ", 1.0 / 4.184, "kj", "kilojoule", "kilojoul");
        add(Dimension.VOLUME, "ml", 1.0, "ml", "milliliter", "millilitre", "milliliter");
        add(Dimension.VOLUME, "l", 1000.0, "l", "liter", "litre", "liter");
        add(Dimension.VOLUME, "dl", 100.0, "dl", "deciliter");
        add(Dimension.VOLUME, "cl", 10.0, "cl", "centiliter");
        add(Dimension.VOLUME, "fl oz", 29.5735295625, "fl oz", "floz", "fl.oz", "fluid ounce", "fluid ounces");
        add(Dimension.RATE, "bpm", 1.0, "bpm", "/min", "1/min", "beats/min", "ütés/perc", "ut/perc");
        add(Dimension.PERCENT, "%", 1.0, "%", "percent", "százalék", "szazalek", "pct");
        add(Dimension.TIME, "hours", 1.0, "h", "hr", "hrs", "hour", "hours", "óra", "ora", "ó");
        add(Dimension.TIME, "minutes", 1.0 / 60.0, "min", "mins", "minute", "minutes", "perc", "p");
        add(Dimension.COUNT, "steps", 1.0, "steps", "step", "lépés", "lepes");
    }

    private UnitTable() {
    }

    private static void add(Dimension dimension, String canonical, double toBase, String... aliases) {
        Unit unit = new Unit(canonical, dimension, toBase);
        BY_ALIAS.put(key(canonical), unit);
        for (String alias : aliases) {
            BY_ALIAS.put(key(alias), unit);
        }
    }

    private static String key(String text) {
        String folded = Normalizer.normalize(text, Normalizer.Form.NFD).replaceAll("\\p{M}+", "");
        String trimmed = folded.strip().toLowerCase(Locale.ROOT);
        while (trimmed.endsWith(".") && trimmed.length() > 1) {
            trimmed = trimmed.substring(0, trimmed.length() - 1);
        }
        return trimmed.replaceAll("\\s+", " ");
    }

    /** The known unit behind a written one ("KG", "lbs.", "fl oz"), or empty. */
    public static Optional<Unit> find(String written) {
        if (written == null || written.isBlank()) {
            return Optional.empty();
        }
        Unit hit = BY_ALIAS.get(key(written));
        if (hit == null) {
            // kilograms written with a case that matters ("kJ" vs "kj") is folded; kcal/kJ stay distinct by name
            hit = BY_ALIAS.get(key(written.replace(" ", " ")));
        }
        return Optional.ofNullable(hit);
    }

    /** Converts into {@code target}, rounded half-up to {@code scale} decimals; empty when the dimensions differ. */
    public static Optional<Double> convert(double value, Unit from, Unit target, int scale) {
        if (from.dimension() != target.dimension()) {
            return Optional.empty();
        }
        double converted = value * from.toBase() / target.toBase();
        if (!Double.isFinite(converted)) {
            return Optional.empty();
        }
        return Optional.of(BigDecimal.valueOf(converted).setScale(scale, RoundingMode.HALF_UP).doubleValue());
    }

    /** The canonical unit by name ("kg", "bpm"), for the metric catalogue. */
    public static Unit canonical(String canonical) {
        return find(canonical).orElseThrow(() -> new SystemRuntimeErrorException(
            SystemMessage.error("INTERNAL_ERROR").build(), HttpStatus.INTERNAL_SERVER_ERROR));
    }
}
