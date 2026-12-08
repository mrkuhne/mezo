package io.mrkuhne.mezo.feature.pantry.service;

import io.mrkuhne.mezo.feature.pantry.entity.PantryCatalogEntity;
import java.math.BigDecimal;
import java.text.Normalizer;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.regex.Pattern;

/**
 * Strict, deterministic name -> CATALOG-row lookup shared by the AI meal draft and the
 * Receptműhely (S4: the index is the whole live catalog, so a food any user defined is
 * matchable; the caller turns the hit into the user's own shelf row via
 * PantryCatalogService.ensureItem). It is the net UNDER the LLM's own catalog matching: when the
 * model recognizes a food but leaves {@code pantryItemId} null, the caller asks this index before
 * falling through to an estimate line.
 *
 * <p>Deliberately unforgiving — a wrong match silently writes wrong macros into the log, while a
 * miss only costs convenience. Hence: normalized FULL-name equality (no substring, no similarity
 * score), an ambiguous key resolves to nothing, and the amount unit must agree with the row's
 * serving unit. Pure and Spring-free so the rules are unit-testable without a context.
 */
public final class PantryNameIndex {

    private static final Pattern DIACRITICS = Pattern.compile("\\p{M}+");
    private static final Pattern NON_ALPHANUMERIC = Pattern.compile("[^\\p{IsAlphabetic}\\p{IsDigit}]+");
    /** A trailing packaging size on the RAW name: "Zabpehely 500 g", "Kefir 1,5 l". */
    private static final Pattern PACK_SIZE =
            Pattern.compile("[\\s,;\\-]+\\d+(?:[.,]\\d+)?\\s*(?:g|dkg|kg|ml|cl|dl|l|db)\\s*$",
                    Pattern.CASE_INSENSITIVE);
    private static final Map<String, String> UNIT_SYNONYMS = Map.of(
            "gramm", "g", "gr", "g", "milliliter", "ml", "darab", "db", "piece", "db");
    // DIVERGES ON PURPOSE from the other two null-serving-unit sites, which both default to
    // "unit": MealAiDraftService.pantryItem (its `per`/unit fallback) and MealService (its
    // buildItem pantry arm). Mandated by the approved design spec and pinned by
    // PantryNameIndexTest#testMatch_shouldTreatNullServingUnitAsGrams; unreachable in practice
    // since the pantry contract requires a non-null serving unit. Ruled to stand as-is - do not
    // "fix" this into agreement with the other two without revisiting the spec.
    private static final String DEFAULT_SERVING_UNIT = "g";

    /** Keys that survived the ambiguity check; a key claimed by two different rows is dropped. */
    private final Map<String, PantryCatalogEntity> byKey;

    private PantryNameIndex(Map<String, PantryCatalogEntity> byKey) {
        this.byKey = byKey;
    }

    public static PantryNameIndex of(List<PantryCatalogEntity> rows) {
        Map<String, PantryCatalogEntity> byKey = new HashMap<>();
        Set<String> ambiguous = new HashSet<>();
        for (PantryCatalogEntity item : rows) {
            // Only kind="food" rows reach the composer's `usePantry().ingredients` list
            // (PantryService.getPantry splits food into ingredients, everything else into
            // stash) - matching a supplement/stim/med row here would return a source=pantry
            // line the frontend can't resolve, desyncing the displayed totals (0 kcal, falls
            // back to a missing ingredient) from what MealService actually snapshots on save.
            if (!"food".equals(item.getKind())) {
                continue;
            }
            for (String key : keysOf(item)) {
                PantryCatalogEntity previous = byKey.putIfAbsent(key, item);
                if (previous != null && !Objects.equals(previous.getId(), item.getId())) {
                    ambiguous.add(key);
                }
            }
        }
        ambiguous.forEach(byKey::remove);
        return new PantryNameIndex(Map.copyOf(byKey));
    }

    /** The row whose name (or brand+name, or pack-size-stripped name) equals {@code name}. */
    public Optional<PantryCatalogEntity> match(String name, String unit) {
        String key = normalize(name);
        if (key.isEmpty()) {
            return Optional.empty();
        }
        PantryCatalogEntity hit = byKey.get(key);
        if (hit == null || !unitsAgree(unit, hit.getServingUnit())) {
            return Optional.empty();
        }
        return Optional.of(hit);
    }

    /**
     * Name-only lookup (recipe import review): same normalised full-name key and ambiguity rule as
     * {@link #match}, but the unit is NOT part of the decision — the caller reports a unit mismatch
     * itself (see {@link #unitAgrees}) instead of treating it as "no match".
     */
    public Optional<PantryCatalogEntity> matchByName(String name) {
        String key = normalize(name);
        return key.isEmpty() ? Optional.empty() : Optional.ofNullable(byKey.get(key));
    }

    /** {@link #normalize} after a trailing pack size ("Zabpehely 500 g") is stripped — the key a said name is remembered under. */
    public static String normalizeWithoutPackSize(String raw) {
        return raw == null ? "" : normalize(PACK_SIZE.matcher(raw).replaceFirst(""));
    }

    /** True when the draft's unit spells the row's serving unit (blank draft unit never agrees). */
    public static boolean unitAgrees(String draftUnit, String servingUnit) {
        return unitsAgree(draftUnit, servingUnit);
    }

    private static Set<String> keysOf(PantryCatalogEntity item) {
        String name = item.getName() == null ? "" : item.getName();
        String brand = item.getBrand() == null ? "" : item.getBrand().trim();
        String stripped = PACK_SIZE.matcher(name).replaceFirst("");
        Set<String> keys = new LinkedHashSet<>();
        keys.add(normalize(name));
        keys.add(normalize(stripped));
        if (!brand.isEmpty()) {
            keys.add(normalize(brand + " " + name));
            keys.add(normalize(brand + " " + stripped));
        }
        keys.remove("");
        return keys;
    }

    /** Accent-free, punctuation-free, single-spaced lowercase — applied to BOTH sides.
     *  Package-visible: {@link PantryMatcher} and {@link PantryUnits} fold with the SAME rules. */
    static String normalize(String raw) {
        if (raw == null) {
            return "";
        }
        String decomposed = Normalizer.normalize(raw, Normalizer.Form.NFD);
        String bare = DIACRITICS.matcher(decomposed).replaceAll("");
        return NON_ALPHANUMERIC.matcher(bare).replaceAll(" ").trim().toLowerCase(Locale.ROOT);
    }

    /** The draft's unit must be the row's serving unit; a blank draft unit never matches. */
    private static boolean unitsAgree(String draftUnit, String servingUnit) {
        String draft = canonicalUnit(draftUnit);
        if (draft.isEmpty()) {
            return false;
        }
        String serving = canonicalUnit(servingUnit);
        return draft.equals(serving.isEmpty() ? DEFAULT_SERVING_UNIT : serving);
    }

    static String canonicalUnit(String raw) {
        String normalized = normalize(raw);
        return UNIT_SYNONYMS.getOrDefault(normalized, normalized);
    }

    /** Canonical equality of two unit spellings ("gramm" == "g"); blank on either side never agrees. */
    public static boolean sameUnit(String a, String b) {
        String ca = canonicalUnit(a);
        return !ca.isEmpty() && ca.equals(canonicalUnit(b));
    }

    /** "150 g", "1,5 db", "100g" — a number glued to a unit word. */
    private static final Pattern QUANTIFIED_UNIT =
            Pattern.compile("^\\s*(\\d+(?:[.,]\\d+)?)\\s*(\\p{L}+)\\s*$");

    /**
     * True when {@code draftUnit} spells out the row's WHOLE serving ("100 g", "100g" against a
     * 100 g row) — the mezo-6ezjv failure shape: gpt-5.6-luna reads the catalog's serving column
     * as a unit and answers amount in servings of that size. The caller then multiplies the
     * amount by the serving size instead of mislabeling a serving count as grams.
     */
    public static boolean isServingExpression(String draftUnit, BigDecimal servingAmount, String servingUnit) {
        if (draftUnit == null || servingAmount == null) {
            return false;
        }
        var m = QUANTIFIED_UNIT.matcher(draftUnit);
        if (!m.matches()) {
            return false;
        }
        return new BigDecimal(m.group(1).replace(',', '.')).compareTo(servingAmount) == 0
                && sameUnit(m.group(2), servingUnit);
    }
}
