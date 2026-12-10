package io.mrkuhne.mezo.techcore.logging;

import java.io.IOException;
import java.util.Collections;
import java.util.IdentityHashMap;
import java.util.Set;
import org.springframework.boot.logging.StackTracePrinter;

/**
 * Stack traces in the structured (ECS JSON) log keep what a reader needs: the first few frames of
 * each throwable (where it was raised, even inside a library) and every frame of our own code
 * ({@code io.mrkuhne.mezo}, minus the generated {@code $$SpringCGLIB$$} proxies). Each run of the
 * ~150 filter / proxy / Tomcat frames between them collapses into one {@code ... N framework frames}
 * line, so a typical trace is ~10 lines, not ~200 (mezo-r36n9.359). Causes follow as
 * {@code Caused by:}, at most {@value #MAX_DEPTH} deep. Wired by
 * {@code logging.structured.json.stacktrace.printer} in application.yml.
 */
public class AppFramesStackTracePrinter implements StackTracePrinter {

    static final int LEADING_FRAMES = 5;
    static final int MAX_DEPTH = 5;
    static final int MAX_LENGTH = 8_000;
    private static final String APP_PACKAGE = "io.mrkuhne.mezo.";

    static boolean isAppFrame(StackTraceElement frame) {
        String cls = frame.getClassName();
        return cls.startsWith(APP_PACKAGE) && !cls.contains("$$");
    }

    @Override
    public void printStackTrace(Throwable throwable, Appendable out) throws IOException {
        StringBuilder sb = new StringBuilder();
        Set<Throwable> seen = Collections.newSetFromMap(new IdentityHashMap<>());
        Throwable t = throwable;
        for (int depth = 0; t != null && depth < MAX_DEPTH && seen.add(t); depth++, t = t.getCause()) {
            sb.append(depth == 0 ? "" : "Caused by: ").append(t).append('\n');
            appendFrames(t.getStackTrace(), sb);
        }
        if (sb.length() > MAX_LENGTH) {
            sb.setLength(MAX_LENGTH);
            sb.append("\n... truncated\n");
        }
        out.append(sb);
    }

    private static void appendFrames(StackTraceElement[] frames, StringBuilder sb) {
        int skipped = 0;
        for (int i = 0; i < frames.length; i++) {
            if (i < LEADING_FRAMES || isAppFrame(frames[i])) {
                skipped = flush(skipped, sb);
                sb.append("\tat ").append(frames[i]).append('\n');
            } else {
                skipped++;
            }
        }
        flush(skipped, sb);
    }

    private static int flush(int skipped, StringBuilder sb) {
        if (skipped > 0) {
            sb.append("\t... ").append(skipped).append(" framework frames\n");
        }
        return 0;
    }
}
