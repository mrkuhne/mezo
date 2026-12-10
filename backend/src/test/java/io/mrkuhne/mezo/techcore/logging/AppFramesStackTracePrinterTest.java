package io.mrkuhne.mezo.techcore.logging;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class AppFramesStackTracePrinterTest {

    private static StackTraceElement frame(String cls) {
        return new StackTraceElement(cls, "m", "F.java", 1);
    }

    @Test
    void testPrint_shouldKeepLeadingAndAppFramesOnly_whenTraceIsDeep() {
        RuntimeException ex = new RuntimeException("boom");
        StackTraceElement[] trace = new StackTraceElement[60];
        trace[0] = frame("java.util.Optional");
        trace[1] = frame("io.mrkuhne.mezo.feature.season.service.SeasonOverviewService");
        trace[2] = frame("io.mrkuhne.mezo.feature.season.service.SeasonOverviewService$$SpringCGLIB$$0");
        for (int i = 3; i < 59; i++) {
            trace[i] = frame("org.springframework.security.web.Filter" + i);
        }
        trace[59] = frame("io.mrkuhne.mezo.feature.season.controller.SeasonController");
        ex.setStackTrace(trace);

        String out = new AppFramesStackTracePrinter().printStackTraceToString(ex);

        assertThat(out).contains("RuntimeException: boom", "Optional", "SeasonController", "Filter3", "Filter4")
            .doesNotContain("Filter5", "Filter58");
        assertThat(out.lines().count()).isLessThan(12);
    }

    @Test
    void testIsAppFrame_shouldRejectGeneratedProxies() {
        assertThat(AppFramesStackTracePrinter.isAppFrame(frame("io.mrkuhne.mezo.X"))).isTrue();
        assertThat(AppFramesStackTracePrinter.isAppFrame(frame("io.mrkuhne.mezo.X$$SpringCGLIB$$0"))).isFalse();
        assertThat(AppFramesStackTracePrinter.isAppFrame(frame("org.springframework.X"))).isFalse();
    }
}
