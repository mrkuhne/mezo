package io.mrkuhne.mezo.feature.atlas.core.text;

import java.util.ArrayList;
import java.util.List;
import java.util.regex.Pattern;

/**
 * Keeps executable or markup content out of anything a model wrote that a client will render: markup tags, script
 * and data URLs, control characters, code fences and over-long text. Violations are stable codes, never the text.
 */
public final class AtlasTextGuard {

    private static final Pattern TAG = Pattern.compile("<[A-Za-z/!]");
    private static final Pattern SCRIPT_URL = Pattern.compile("(?i)(javascript|vbscript)\\s*:");
    private static final Pattern DATA_URL = Pattern.compile("(?i)\\bdata\\s*:\\s*([a-z]+/[a-z0-9.+-]+|;|,)");
    private static final Pattern FENCE = Pattern.compile("```|~~~");

    private AtlasTextGuard() {
    }

    /** Empty when the text is fine. {@code null} is fine (the caller decides whether a value is required). */
    public static List<String> violations(String text, int maxChars) {
        List<String> found = new ArrayList<>();
        if (text == null) {
            return found;
        }
        if (text.length() > maxChars) {
            found.add("too_long");
        }
        if (TAG.matcher(text).find()) {
            found.add("markup");
        }
        if (SCRIPT_URL.matcher(text).find() || DATA_URL.matcher(text).find()) {
            found.add("script_url");
        }
        if (FENCE.matcher(text).find()) {
            found.add("code_fence");
        }
        if (text.chars().anyMatch(c -> Character.isISOControl(c) && c != '\n' && c != '\t')) {
            found.add("control_char");
        }
        return found;
    }
}
