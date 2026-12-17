package io.mrkuhne.mezo.techcore.logging;

import tools.jackson.core.JacksonException;

/**
 * What a log line may say about an AI answer (mezo-r36n9.491): its size and where parsing broke, never its text.
 * Answers carry the user's health, meals and thoughts, and a parser's own message quotes the value it choked on,
 * so neither the answer nor {@code getMessage()} (nor the exception itself) belongs in the log.
 */
public final class AnswerLog {

    private AnswerLog() {}

    /** e.g. {@code 812 chars}. */
    public static String describe(String answer) {
        return answer == null ? "no answer" : answer.length() + " chars";
    }

    /** e.g. {@code 812 chars, MismatchedInputException at 1:43}. */
    public static String describe(String answer, Throwable failure) {
        return describe(answer) + ", " + failure(failure);
    }

    /** The failure's type and, for a JSON failure, its line:column, without its message. */
    public static String failure(Throwable failure) {
        if (failure == null) {
            return "unknown failure";
        }
        String type = failure.getClass().getSimpleName();
        if (failure instanceof JacksonException json && json.getLocation() != null) {
            return type + " at " + json.getLocation().getLineNr() + ":" + json.getLocation().getColumnNr();
        }
        return type;
    }
}
