package io.mrkuhne.mezo.techcore.exception;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import ch.qos.logback.classic.Level;
import ch.qos.logback.classic.Logger;
import ch.qos.logback.classic.spi.ILoggingEvent;
import ch.qos.logback.core.read.ListAppender;
import io.mrkuhne.mezo.techcore.message.UserMessages;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;

/** mezo-r36n9.359: an answered 4xx is one WARN line without a stack trace; a 5xx stays ERROR + stack. */
class GlobalExceptionHandlerLoggingTest {

    private final Logger logger = (Logger) LoggerFactory.getLogger(GlobalExceptionHandler.class);
    private final ListAppender<ILoggingEvent> appender = new ListAppender<>();
    private GlobalExceptionHandler handler;

    @BeforeEach
    void setUp() {
        UserMessages messages = mock(UserMessages.class);
        when(messages.text(anyString(), any(Object[].class))).thenReturn("x");
        handler = new GlobalExceptionHandler(messages);
        appender.start();
        logger.addAppender(appender);
    }

    @AfterEach
    void tearDown() {
        logger.detachAppender(appender);
    }

    @Test
    void testHandle_shouldLogOneWarnLineWithoutStack_whenNotFound() {
        handler.handle(new SystemRuntimeErrorException(
            SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND));

        assertThat(appender.list).singleElement().satisfies(e -> {
            assertThat(e.getLevel()).isEqualTo(Level.WARN);
            assertThat(e.getThrowableProxy()).isNull();
            assertThat(e.getFormattedMessage())
                .startsWith("404 RESOURCE_NOT_FOUND [traceId=")
                .contains("at GlobalExceptionHandlerLoggingTest.testHandle_shouldLogOneWarnLineWithoutStack_whenNotFound:");
        });
    }

    @Test
    void testHandle_shouldLogErrorWithStack_whenServerError() {
        handler.handle(new SystemRuntimeErrorException(
            SystemMessage.error("INTERNAL_ERROR").build(), HttpStatus.INTERNAL_SERVER_ERROR));

        assertThat(appender.list).singleElement().satisfies(e -> {
            assertThat(e.getLevel()).isEqualTo(Level.ERROR);
            assertThat(e.getThrowableProxy()).isNotNull();
        });
    }
}
