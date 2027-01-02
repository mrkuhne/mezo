package io.mrkuhne.mezo.feature.lifelog.context;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.lifelog.fact.Privacy;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Optional;
import java.util.OptionalInt;
import java.util.Set;
import java.util.function.Predicate;
import org.springframework.http.HttpStatus;

/**
 * What one AI feature reads (mezo-r36n9.585, spec §5.2). It names the days it needs and what it leaves out, with a
 * written reason; everything else is in by itself, so a kind of data added next year reaches it without an edit here.
 *
 * @param excluded       the kinds left out, each with its reason
 * @param wordless       the kinds told without the owner's own words, each with its reason
 * @param intimateReason why the intimate kinds and notes are left out; null when they are in
 * @param watched        the kinds whose change makes the written text old; null means every kind it shows
 * @param learning       learns from the owner, so the days and words of a learning pause are not for it
 */
public record ContextProfile(String name, Map<Window, Detail> windows, Map<Enum<?>, String> excluded,
                             Map<FactType, String> wordless, String intimateReason, Set<FactType> watched,
                             String watchReason, boolean learning, int budgetChars) {

    private static final int DEFAULT_BUDGET_CHARS = 16_000;

    public ContextProfile {
        windows = Collections.unmodifiableMap(new LinkedHashMap<>(windows));
        excluded = Collections.unmodifiableMap(new LinkedHashMap<>(excluded));
        wordless = Collections.unmodifiableMap(new LinkedHashMap<>(wordless));
        watched = watched == null ? null : Set.copyOf(watched);
    }

    public static ContextProfile of(String name) {
        return new ContextProfile(name, Map.of(), Map.of(), Map.of(), null, null, null, false, DEFAULT_BUDGET_CHARS);
    }

    public ContextProfile window(Window window, Detail detail) {
        Map<Window, Detail> next = new LinkedHashMap<>(windows);
        next.put(window, detail);
        return new ContextProfile(name, next, excluded, wordless, intimateReason, watched, watchReason,
            learning, budgetChars);
    }

    public ContextProfile exclude(FactType type, String reason) {
        return excluding(type, reason);
    }

    public ContextProfile exclude(StandingType type, String reason) {
        return excluding(type, reason);
    }

    public ContextProfile exclude(FindingType type, String reason) {
        return excluding(type, reason);
    }

    /** Only the facts: nothing Atlas concluded or wrote earlier. */
    public ContextProfile withoutFindings(String reason) {
        return leavingOut(type -> true, reason);
    }

    /** The texts he has read are in, what Atlas concluded is not. */
    public ContextProfile withoutFound(String reason) {
        return leavingOut(type -> !type.said(), reason);
    }

    /** What Atlas concluded is in, the texts he has read are not. */
    public ContextProfile withoutSaid(String reason) {
        return leavingOut(FindingType::said, reason);
    }

    /** The kind is told, his own words about it are not: the feature has them from somewhere else. */
    public ContextProfile withoutWords(FactType type, String reason) {
        Map<FactType, String> next = new LinkedHashMap<>(wordless);
        next.put(type, required(reason));
        return new ContextProfile(name, windows, excluded, next, intimateReason, watched, watchReason,
            learning, budgetChars);
    }

    /** Only the days: the feature says itself, as of another day, what holds for longer. */
    public ContextProfile withoutStanding(String reason) {
        ContextProfile days = this;
        for (StandingType type : StandingType.values()) {
            days = days.exclude(type, reason);
        }
        return days;
    }

    public ContextProfile withoutIntimate(String reason) {
        return new ContextProfile(name, windows, excluded, wordless, required(reason), watched, watchReason,
            learning, budgetChars);
    }

    /** Shows everything, but only a change of these makes the text old. */
    public ContextProfile watchOnly(Set<FactType> types, String reason) {
        return new ContextProfile(name, windows, excluded, wordless, intimateReason, types, required(reason),
            learning, budgetChars);
    }

    public ContextProfile learns() {
        return new ContextProfile(name, windows, excluded, wordless, intimateReason, watched, watchReason,
            true, budgetChars);
    }

    public ContextProfile budgetChars(int chars) {
        return new ContextProfile(name, windows, excluded, wordless, intimateReason, watched, watchReason,
            learning, chars);
    }

    public boolean shows(FactType type) {
        return type.privacy() != Privacy.PRIVATE && !excluded.containsKey(type)
            && (intimateReason == null || type.privacy() != Privacy.INTIMATE);
    }

    public boolean shows(StandingType type) {
        return !excluded.containsKey(type);
    }

    public boolean shows(FindingType type) {
        return !excluded.containsKey(type) && (intimateReason == null || type.privacy() != Privacy.INTIMATE);
    }

    /** Whether something Atlas concluded about another person may be told here. */
    public boolean showsPeople() {
        return shows(FactType.MENTION) && intimateReason == null;
    }

    public boolean showsNoteOf(FactType type) {
        return !wordless.containsKey(type) && (intimateReason == null || type.notePrivacy() != Privacy.INTIMATE);
    }

    public boolean watches(FactType type) {
        return shows(type) && (watched == null || watched.contains(type));
    }

    /** Whether a day without a line may still have entries this feature was not given. */
    public boolean leavesFactsOut() {
        return intimateReason != null || excluded.keySet().stream().anyMatch(FactType.class::isInstance);
    }

    /** The detail a day gets, the most of its windows; empty for a day no window covers. */
    public Optional<Detail> detailAt(int offset) {
        return windows.entrySet().stream().filter(w -> w.getKey().covers(offset)).map(Map.Entry::getValue)
            .max(Enum::compareTo);
    }

    public OptionalInt firstDay() {
        return windows.keySet().stream().mapToInt(Window::from).min();
    }

    public OptionalInt lastDay() {
        return windows.keySet().stream().mapToInt(Window::to).max();
    }

    private ContextProfile leavingOut(Predicate<FindingType> which, String reason) {
        ContextProfile rest = this;
        for (FindingType type : FindingType.values()) {
            rest = which.test(type) ? rest.exclude(type, reason) : rest;
        }
        return rest;
    }

    private ContextProfile excluding(Enum<?> type, String reason) {
        Map<Enum<?>, String> next = new LinkedHashMap<>(excluded);
        next.put(type, required(reason));
        return new ContextProfile(name, windows, next, wordless, intimateReason, watched, watchReason,
            learning, budgetChars);
    }

    private static String required(String reason) {
        if (reason == null || reason.isBlank()) {
            throw new SystemRuntimeErrorException(SystemMessage.error("LIFELOG_REASON_MISSING").build(),
                HttpStatus.INTERNAL_SERVER_ERROR);
        }
        return reason.strip();
    }
}
