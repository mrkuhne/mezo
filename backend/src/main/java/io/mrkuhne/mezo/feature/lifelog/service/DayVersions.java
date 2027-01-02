package io.mrkuhne.mezo.feature.lifelog.service;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.entity.WrittenText;
import io.mrkuhne.mezo.feature.lifelog.port.RewritableText;
import io.mrkuhne.mezo.feature.lifelog.repository.AiOutputStateRepository;
import io.mrkuhne.mezo.feature.lifelog.repository.FactChangeRepository;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Map;
import java.util.SortedMap;
import java.util.TreeMap;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/**
 * One version per day and kind, so the phone can tell which open page is behind (mezo-r36n9.585). It moves when
 * something of the day is logged, edited or deleted, and when a text about the day is written again.
 */
@Service
public class DayVersions {

    static final int MAX_RANGE_DAYS = 62;
    private static final int LONGEST_PERIOD = 31;
    /** The kind of every text Atlas wrote about a day; the others are fact types and {@code standing.} ones. */
    private static final String TEXT = "TEXT";

    private final FactChangeRepository changes;
    private final AiOutputStateRepository written;
    private final Map<AiFeature, RewritableText> texts;

    DayVersions(FactChangeRepository changes, AiOutputStateRepository written, List<RewritableText> texts) {
        this.changes = changes;
        this.written = written;
        this.texts = texts.stream().collect(Collectors.toMap(RewritableText::feature, Function.identity()));
    }

    public SortedMap<LocalDate, SortedMap<String, String>> versions(UUID user, LocalDate from, LocalDate to) {
        if (to.isBefore(from) || ChronoUnit.DAYS.between(from, to) >= MAX_RANGE_DAYS) {
            throw new SystemRuntimeErrorException(
                SystemMessage.field("VALIDATION_INVALID_VALUE", "to").build(), HttpStatus.BAD_REQUEST);
        }
        SortedMap<LocalDate, SortedMap<String, String>> versions = new TreeMap<>();
        for (FactChangeRepository.ChangedDay change : changes.changedDays(user, from, to)) {
            versions.computeIfAbsent(change.getDay(), day -> new TreeMap<>())
                .put(change.getKind(), change.getChangedAt() + "/" + change.getChanges());
        }
        for (WrittenText text : written.writtenTexts(user, texts.keySet(), from.minusDays(LONGEST_PERIOD), to)) {
            LocalDate last = texts.get(text.feature()).lastDay(text.periodStart());
            text.periodStart().datesUntil(last.plusDays(1))
                .filter(day -> !day.isBefore(from) && !day.isAfter(to))
                .forEach(day -> versions.computeIfAbsent(day, d -> new TreeMap<>())
                    .merge(TEXT, text.feature() + "@" + text.writtenAt(), (a, b) -> a + "|" + b));
        }
        return versions;
    }
}
