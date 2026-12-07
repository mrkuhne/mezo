package io.mrkuhne.mezo.feature.meal.service.kaja;

import java.io.BufferedReader;
import java.io.FileNotFoundException;
import java.io.IOException;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.UncheckedIOException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.stream.Collectors;
import org.springframework.stereotype.Component;

/**
 * The bundled food composition table (mezo-r36n9.288.8 step 2): a curated subset of USDA FoodData Central SR Legacy
 * (CC0, public domain) with Hungarian aliases and Kaja tags, per 100 g — {@code seed/food-composition.csv}.
 * Read-only reference data, held in memory; a meal line is matched by name and its grams scale the values.
 */
@Component
public class FoodComposition {

    public static final List<String> MICRO_KEYS = List.of("potassium", "magnesium", "calcium", "iron", "zinc", "vitc",
        "vitd", "b12", "folate");
    private static final Locale HU = Locale.forLanguageTag("hu");
    private static final String SEED = "/seed/food-composition.csv";

    /** One food: per-100 g micros (a missing value is absent, never zero) and its tags. */
    public record Food(String fdcId, String nameEn, List<String> aliases, Set<String> tags, Map<String, Double> per100) {
    }

    private record Alias(String[] words, int length, Food food) {
    }

    private final List<Alias> aliases;

    public FoodComposition() {
        List<Alias> out = new ArrayList<>();
        for (Food f : read()) {
            for (String a : f.aliases()) {
                String[] w = words(a);
                if (w.length > 0) {
                    out.add(new Alias(w, a.length(), f));
                }
            }
        }
        this.aliases = List.copyOf(out);
    }

    public static FoodComposition load() {
        return new FoodComposition();
    }

    /**
     * The food a line name names: every alias word must appear in order, the earlier words exactly and the last one
     * as a word start (Hungarian suffixes: „csirkemellel”); the longest alias wins. Empty when nothing matches.
     */
    public Optional<Food> match(String name) {
        if (name == null || name.isBlank()) {
            return Optional.empty();
        }
        String[] tokens = words(name);
        Alias best = null;
        for (Alias a : aliases) {
            if ((best == null || a.length() > best.length()) && contains(tokens, a.words())) {
                best = a;
            }
        }
        return Optional.ofNullable(best).map(Alias::food);
    }

    private static boolean contains(String[] tokens, String[] alias) {
        for (int i = 0; i + alias.length <= tokens.length; i++) {
            boolean ok = true;
            for (int j = 0; j < alias.length && ok; j++) {
                String t = tokens[i + j];
                ok = j == alias.length - 1 ? t.startsWith(alias[j]) : t.equals(alias[j]);
            }
            if (ok) {
                return true;
            }
        }
        return false;
    }

    private static String[] words(String s) {
        return Arrays.stream(s.toLowerCase(HU).split("[^\\p{L}\\p{N}%]+")).filter(w -> !w.isEmpty())
            .toArray(String[]::new);
    }

    private static List<Food> read() {
        try (InputStream in = FoodComposition.class.getResourceAsStream(SEED)) {
            if (in == null) {
                throw new UncheckedIOException(new FileNotFoundException(SEED));
            }
            BufferedReader r = new BufferedReader(new InputStreamReader(in, StandardCharsets.UTF_8));
            List<String> header = csv(r.readLine());
            List<Food> foods = new ArrayList<>();
            for (String line = r.readLine(); line != null; line = r.readLine()) {
                if (line.isBlank()) {
                    continue;
                }
                List<String> c = csv(line);
                Map<String, Double> per100 = new LinkedHashMap<>();
                for (String k : MICRO_KEYS) {
                    String v = c.get(header.indexOf(k));
                    if (!v.isBlank()) {
                        per100.put(k, Double.parseDouble(v));
                    }
                }
                List<String> al = Arrays.stream(c.get(2).split(";")).map(String::trim).filter(s -> !s.isEmpty()).toList();
                Set<String> tags = Arrays.stream(c.get(3).split(",")).map(String::trim).filter(s -> !s.isEmpty())
                    .collect(Collectors.toUnmodifiableSet());
                foods.add(new Food(c.get(0), c.get(1), al, tags, Map.copyOf(per100)));
            }
            return foods;
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    /** RFC-4180-ish split: quoted fields may hold commas and doubled quotes. */
    private static List<String> csv(String line) {
        List<String> out = new ArrayList<>();
        StringBuilder cur = new StringBuilder();
        boolean quoted = false;
        for (int i = 0; i < line.length(); i++) {
            char ch = line.charAt(i);
            if (quoted) {
                if (ch == '"' && i + 1 < line.length() && line.charAt(i + 1) == '"') {
                    cur.append('"');
                    i++;
                } else if (ch == '"') {
                    quoted = false;
                } else {
                    cur.append(ch);
                }
            } else if (ch == '"') {
                quoted = true;
            } else if (ch == ',') {
                out.add(cur.toString());
                cur.setLength(0);
            } else {
                cur.append(ch);
            }
        }
        out.add(cur.toString());
        return out;
    }
}
