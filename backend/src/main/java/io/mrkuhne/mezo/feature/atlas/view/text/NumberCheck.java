package io.mrkuhne.mezo.feature.atlas.view.text;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Finds the numbers in a model-written text that no data block of the view backs. Formatting is tolerated: {@code 7,2}
 * equals {@code 7.2}, thousands separators (space, comma, point) are understood, a rounded number matches when it is
 * the digest's number rounded to the same decimals. Pure.
 */
public final class NumberCheck {

    private static final Pattern NUMBER = Pattern.compile(
        "\\d{1,3}(?:[\\u00a0\\u202f ]\\d{3})+(?:[.,]\\d+)?|\\d+(?:[.,]\\d+)*");

    /** One reading of a token: its value and how many decimals it was written with. */
    private record Reading(BigDecimal value, int decimals) {
    }

    private NumberCheck() {
    }

    /** The numbers (as written) that appear in {@code text} but in none of the digests. */
    public static List<String> unsourced(String text, Collection<String> digests) {
        if (text == null || text.isBlank()) {
            return List.of();
        }
        List<Reading> known = new ArrayList<>();
        for (String digest : digests) {
            for (String token : tokens(digest)) {
                known.addAll(readings(token));
            }
        }
        Set<String> missing = new LinkedHashSet<>();
        for (String token : tokens(text)) {
            boolean sourced = readings(token).stream().anyMatch(r -> known.stream().anyMatch(k -> matches(r, k)));
            if (!sourced) {
                missing.add(token);
            }
        }
        return List.copyOf(missing);
    }

    private static boolean matches(Reading written, Reading known) {
        return known.value().setScale(written.decimals(), RoundingMode.HALF_UP)
            .compareTo(written.value().setScale(written.decimals(), RoundingMode.HALF_UP)) == 0;
    }

    private static List<String> tokens(String text) {
        List<String> out = new ArrayList<>();
        if (text == null) {
            return out;
        }
        Matcher m = NUMBER.matcher(text);
        while (m.find()) {
            out.add(m.group());
        }
        return out;
    }

    private static List<Reading> readings(String raw) {
        String token = raw.replaceAll("[\\u00a0\\u202f ]", "");
        List<Reading> out = new ArrayList<>();
        int dots = count(token, '.');
        int commas = count(token, ',');
        if (dots + commas == 0) {
            out.add(new Reading(new BigDecimal(token), 0));
        } else if (dots > 0 && commas > 0) {
            char decimal = token.lastIndexOf('.') > token.lastIndexOf(',') ? '.' : ',';
            char group = decimal == '.' ? ',' : '.';
            add(out, token.replace(String.valueOf(group), "").replace(decimal, '.'));
        } else {
            char sep = dots > 0 ? '.' : ',';
            int n = Math.max(dots, commas);
            if (n > 1) {
                add(out, token.replace(String.valueOf(sep), ""));
            } else {
                add(out, token.replace(sep, '.'));
                String after = token.substring(token.indexOf(sep) + 1);
                if (after.length() == 3) {
                    add(out, token.replace(String.valueOf(sep), ""));
                }
            }
        }
        return out;
    }

    private static void add(List<Reading> out, String plain) {
        try {
            BigDecimal value = new BigDecimal(plain);
            out.add(new Reading(value, Math.max(0, value.scale())));
        } catch (NumberFormatException ignored) {
            // an odd token such as "1.2.3": no reading, so it counts as unsourced
        }
    }

    private static int count(String s, char c) {
        return (int) s.chars().filter(x -> x == c).count();
    }
}
