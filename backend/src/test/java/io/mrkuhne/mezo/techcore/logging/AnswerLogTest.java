package io.mrkuhne.mezo.techcore.logging;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.catchThrowable;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.json.JsonMapper;

class AnswerLogTest {

    private static final Path SOURCES = Path.of("src/main/java");
    /** Logs the one rejected request value on purpose (its response must not echo it), not an AI answer. */
    private static final String REQUEST_HANDLER = "GlobalExceptionHandler.java";
    private static final Pattern LOG_CALL =
            Pattern.compile("\\blog\\.(?:trace|debug|info|warn|error)\\((.*?)\\);", Pattern.DOTALL);
    private static final Pattern STRING = Pattern.compile("\"(?:[^\"\\\\]|\\\\.)*\"");
    private static final Pattern SAFE = Pattern.compile("(?:AnswerLog\\.\\w+|hypothesisKey)\\([^()]*\\)|\\braw (?:!=|==) null");
    /** A bare AI answer, a cut of it, or a hypothesis title as a log argument. */
    private static final Pattern PERSONAL =
            Pattern.compile("\\b(?:raw|answer)\\b(?!\\.(?:length|lagDays)\\(|\\.\\w*[iI]d\\()|\\btitle\\b");
    private static final Pattern PARSE_FAILURE =
            Pattern.compile("failed to parse|unparseable|unreadable|not parseable", Pattern.CASE_INSENSITIVE);

    record Probe(int value) {}

    @Test
    void testDescribe_shouldCarryNoTextOfTheAnswer_whenParsingFails() {
        String answer = "{\"value\": \"testsuly titok\"}";
        Throwable failure = catchThrowable(() -> JsonMapper.builder().build().readValue(answer, Probe.class));

        assertThat(failure).hasMessageContaining("titok");
        assertThat(AnswerLog.describe(answer, failure))
                .startsWith(answer.length() + " chars, ").contains(" at 1:").doesNotContain("titok");
        assertThat(AnswerLog.describe(null)).isEqualTo("no answer");
        assertThat(AnswerLog.failure(new IllegalStateException("titok"))).isEqualTo("IllegalStateException");
    }

    @Test
    void testSources_shouldNeverLogAnAiAnswer() throws IOException {
        List<String> offenders = new ArrayList<>();
        try (Stream<Path> files = Files.walk(SOURCES)) {
            for (Path file : files.filter(f -> f.toString().endsWith(".java")
                    && !f.endsWith(REQUEST_HANDLER)).toList()) {
                String source = Files.readString(file);
                Matcher call = LOG_CALL.matcher(source);
                while (call.find()) {
                    String arguments = SAFE.matcher(STRING.matcher(call.group(1)).replaceAll("")).replaceAll("");
                    boolean quotesParser = PARSE_FAILURE.matcher(call.group(1)).find()
                            && arguments.contains("getMessage()");
                    if (PERSONAL.matcher(arguments).find() || quotesParser) {
                        offenders.add(file.getFileName() + ":"
                                + source.substring(0, call.start()).lines().count());
                    }
                }
            }
        }
        assertThat(offenders).as("log AnswerLog.describe(...) instead of AI text").isEmpty();
    }
}
