package io.mrkuhne.mezo.support;

import static org.assertj.core.api.Assertions.assertThat;

import ch.qos.logback.classic.Logger;
import ch.qos.logback.classic.spi.ILoggingEvent;
import ch.qos.logback.classic.spi.StackTraceElementProxy;
import ch.qos.logback.core.AppenderBase;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import java.util.Arrays;
import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;
import org.slf4j.LoggerFactory;

/**
 * G3 (mezo-r36n9.585): fails any integration test during which a model or an embedding was called without a label.
 * It listens to the error line {@link LlmCallContextHolder#forCall} writes, so production has no hook for it. A test
 * that calls a model itself binds {@code CallLabels.direct()}.
 */
final class UnnamedAiCalls extends AppenderBase<ILoggingEvent> {

    private static final UnnamedAiCalls INSTANCE = new UnnamedAiCalls();

    private final List<String> seen = new CopyOnWriteArrayList<>();

    static void listen() {
        Logger logger = (Logger) LoggerFactory.getLogger(LlmCallContextHolder.class);
        if (logger.getAppender("unnamed-ai-calls") == null) { // Spring's logging setup drops foreign appenders
            INSTANCE.setName("unnamed-ai-calls");
            INSTANCE.setContext(logger.getLoggerContext());
            INSTANCE.start();
            logger.addAppender(INSTANCE);
        }
        INSTANCE.seen.clear();
    }

    static void assertNone() {
        List<String> calls = List.copyOf(INSTANCE.seen);
        INSTANCE.seen.clear();
        assertThat(calls).as("AI calls without a label: give the feature a constant in AiFeature and bind it")
            .isEmpty();
    }

    @Override
    protected void append(ILoggingEvent event) {
        if (event.getThrowableProxy() == null) {
            return;
        }
        String from = Arrays.stream(event.getThrowableProxy().getStackTraceElementProxyArray())
            .map(StackTraceElementProxy::getSTEAsString).filter(line -> line.contains("io.mrkuhne.mezo"))
            .filter(line -> !line.contains("LlmCallContextHolder") && !line.contains("$$")).limit(6)
            .reduce("", (a, b) -> a + "\n    " + b);
        seen.add(event.getFormattedMessage() + from);
    }
}
