package io.mrkuhne.mezo.feature.nutrition.service;

import io.mrkuhne.mezo.feature.nutrition.entity.MealBreakdownJson.MacroDetail;
import java.math.BigDecimal;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Which way each macro energy share stands against its target, for the prose prompts: stated here so the model never
 * compares the figures itself (mezo-r36n9.225, shared with the meal coach since mezo-r36n9.573). Hungarian prompt text.
 */
public final class MacroDirection {

    private static final int TOLERANCE = 2;
    private static final Pattern NUMBER = Pattern.compile("\\d+");

    private MacroDirection() {
    }

    /** {@code "fehérje a cél alatt · szénhidrát a célon · zsír a cél felett"}; null when any side is unreadable. */
    public static String of(MacroDetail m) {
        if (m == null) {
            return null;
        }
        String p = direction(m.ratioP(), m.targetP());
        String c = direction(m.ratioC(), m.targetC());
        String f = direction(m.ratioF(), m.targetF());
        return p == null || c == null || f == null ? null : "fehérje " + p + " · szénhidrát " + c + " · zsír " + f;
    }

    /** {@code target} is the display string ("~27%"). */
    private static String direction(BigDecimal ratio, String target) {
        Matcher m = target == null ? null : NUMBER.matcher(target);
        if (ratio == null || m == null || !m.find()) {
            return null;
        }
        int diff = ratio.intValue() - Integer.parseInt(m.group());
        if (Math.abs(diff) <= TOLERANCE) {
            return "a célon";
        }
        return diff < 0 ? "a cél alatt" : "a cél felett";
    }
}
