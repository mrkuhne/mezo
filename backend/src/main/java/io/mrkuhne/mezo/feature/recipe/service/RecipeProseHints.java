package io.mrkuhne.mezo.feature.recipe.service;

import io.mrkuhne.mezo.feature.nutrition.entity.MealBreakdownJson.Dimension;
import io.mrkuhne.mezo.feature.nutrition.entity.MealBreakdownJson.MacroDetail;
import java.math.BigDecimal;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Collectors;

/**
 * What the engine already knows and the prose model used to guess (mezo-r36n9.225): the macro
 * directions, which plant categories are present or missing, the strong and weakest dimensions, and
 * the only ones a tip may target. Prompt text, so it is Hungarian for every account.
 */
final class RecipeProseHints {

    /** At or above this a dimension is fine: a strength, never a tip target. */
    private static final BigDecimal STRONG = new BigDecimal("0.85");
    private static final int TOP = 3;
    private static final int MACRO_TOLERANCE = 2;
    private static final Pattern NUMBER = Pattern.compile("\\d+");
    private static final Pattern PERCENT = Pattern.compile("(\\d+)%");
    private static final Map<String, String> LABELS = Map.of("vegetables", "zöldség", "fruits", "gyümölcs",
        "grains", "gabona", "legumes", "hüvelyes", "nuts_seeds", "olajos mag");

    private RecipeProseHints() {
    }

    static String label(String category) {
        return LABELS.getOrDefault(category, category);
    }

    static String of(List<Dimension> dimensions, List<String> lineCategories, List<String> plantCategories) {
        List<Dimension> live = dimensions.stream()
            .filter(d -> d.weight() != null && d.weight().signum() > 0 && d.score() != null).toList();
        StringBuilder sb = new StringBuilder();
        for (Dimension d : live) {
            if ("macro".equals(d.id()) && d.macro() != null) {
                appendMacro(sb, d.macro());
            }
            if ("plant_diversity".equals(d.id())) {
                sb.append("KATEGÓRIÁK: megvan: ")
                    .append(labels(plantCategories.stream().filter(lineCategories::contains).toList()))
                    .append(" | hiányzik: ")
                    .append(labels(plantCategories.stream().filter(c -> !lineCategories.contains(c)).toList()))
                    .append('\n');
            }
        }
        List<Dimension> strong = live.stream().filter(d -> d.score().compareTo(STRONG) >= 0)
            .sorted(Comparator.comparing((Dimension d) -> d.score().multiply(d.weight())).reversed())
            .limit(TOP).toList();
        List<Dimension> weak = live.stream().filter(d -> d.score().compareTo(STRONG) < 0)
            .sorted(Comparator.comparing((Dimension d) ->
                BigDecimal.ONE.subtract(d.score()).multiply(d.weight())).reversed())
            .limit(TOP).toList();
        sb.append("ERŐS: ").append(join(strong.stream().map(RecipeProseHints::name).toList())).append('\n');
        sb.append("LEGGYENGÉBB: ").append(weak.stream().min(Comparator.comparing(Dimension::score))
            .map(RecipeProseHints::name).orElse("nincs")).append('\n');
        sb.append("JAVÍTANDÓ: ").append(join(weak.stream().map(RecipeProseHints::target).toList())).append('\n');
        return sb.toString();
    }

    private static void appendMacro(StringBuilder sb, MacroDetail m) {
        String p = direction(m.ratioP(), m.targetP());
        String c = direction(m.ratioC(), m.targetC());
        String f = direction(m.ratioF(), m.targetF());
        if (p != null && c != null && f != null) {
            sb.append("IRÁNY macro: fehérje ").append(p).append(" · szénhidrát ").append(c)
                .append(" · zsír ").append(f).append('\n');
        }
    }

    /** {@code target} is the display string ("~27%"); null when either side is unreadable. */
    private static String direction(BigDecimal ratio, String target) {
        Matcher m = target == null ? null : NUMBER.matcher(target);
        if (ratio == null || m == null || !m.find()) {
            return null;
        }
        int diff = ratio.intValue() - Integer.parseInt(m.group());
        if (Math.abs(diff) <= MACRO_TOLERANCE) {
            return "a célon";
        }
        return diff < 0 ? "a cél alatt" : "a cél felett";
    }

    private static String target(Dimension d) {
        if (!"portion".equals(d.id()) || d.detail() == null) {
            return name(d);
        }
        Matcher m = PERCENT.matcher(d.detail());
        if (!m.find()) {
            return name(d);
        }
        return name(d) + " → " + (Integer.parseInt(m.group(1)) < 100 ? "nagyobb" : "kisebb") + " adag";
    }

    private static String name(Dimension d) {
        return d.id() + " (" + d.label() + ")";
    }

    private static String labels(List<String> categories) {
        return join(categories.stream().map(RecipeProseHints::label).toList());
    }

    private static String join(List<String> parts) {
        return parts.isEmpty() ? "nincs" : parts.stream().collect(Collectors.joining(", "));
    }
}
