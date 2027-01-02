package io.mrkuhne.mezo.feature.lifelog.service;

import io.mrkuhne.mezo.feature.lifelog.context.ContextProfile;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFinding;
import io.mrkuhne.mezo.feature.lifelog.port.FindingReader;
import io.mrkuhne.mezo.techcore.text.HuText;
import io.mrkuhne.mezo.techcore.text.SafeTruncate;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Predicate;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

/**
 * Where the AI features learn of each other (mezo-r36n9.585, spec §5.3): what Atlas concluded and what he has already
 * read, each line with its source, its period and how sure it is. A finding is never evidence and never makes a text
 * old: it is told next to the facts, and no fingerprint covers it.
 */
@Slf4j
@Service
public class FindingShelf {

    /** The prompts point at this block by name. */
    public static final String SAID_HEADER = "MÁR OLVASTA AZ APPBAN";

    private static final String FOUND_HEADER = "AMIT ATLAS EDDIG MEGÁLLAPÍTOTT (következtetés, nem tény: a mérés, a "
        + "napló és amit ő mond, mindig erősebb; a bizonyosságát ne nagyítsd fel)";
    /** One kind may not crowd out the rest. */
    private static final int LINES_PER_KIND = 5;
    /** What he has read is short and only keeps a text from repeating it. */
    private static final int SAID_LINES_PER_KIND = 10;
    private static final int FOUND_MAX_CHARS = 300;
    private static final int SAID_MAX_CHARS = 600;

    private final Map<FindingType, FindingReader> readers;

    public FindingShelf(List<FindingReader> readers) {
        this.readers = Readers.byType(readers, FindingReader::type);
    }

    public String render(UUID user, ContextProfile profile, LocalDate anchorDay) {
        return render(user, profile, anchorDay, text -> true);
    }

    /**
     * Both blocks, or "" when there is nothing to tell.
     *
     * @param open whether a sentence may come up here at all (a sensitive one may be closed)
     */
    public String render(UUID user, ContextProfile profile, LocalDate anchorDay, Predicate<String> open) {
        List<LifeFinding> shown = readers.entrySet().stream().filter(reader -> profile.shows(reader.getKey()))
            .flatMap(reader -> read(reader.getValue(), user, anchorDay).stream()
                .filter(finding -> !finding.personal() || profile.showsPeople())
                .filter(finding -> open.test(finding.headline()))
                .limit(reader.getKey().said() ? SAID_LINES_PER_KIND : LINES_PER_KIND))
            .toList();
        List<String> blocks = new ArrayList<>();
        block(blocks, FOUND_HEADER, shown.stream().filter(finding -> !finding.type().said()), anchorDay);
        block(blocks, SAID_HEADER + " — magadtól ne mondd el újra",
            shown.stream().filter(finding -> finding.type().said()), anchorDay);
        return String.join("\n", blocks);
    }

    private static List<LifeFinding> read(FindingReader reader, UUID user, LocalDate anchorDay) {
        try {
            return reader.read(user, anchorDay.minusDays(reader.type().daysBack()), anchorDay);
        } catch (RuntimeException e) {
            log.warn("Reading findings {} failed; the text is written without them", reader.type(), e);
            return List.of();
        }
    }

    private static void block(List<String> blocks, String header, Stream<LifeFinding> findings, LocalDate today) {
        String lines = findings.map(finding -> line(finding, today)).collect(Collectors.joining("\n"));
        if (!lines.isEmpty()) {
            blocks.add("[" + header + "]\n" + lines + "\n");
        }
    }

    private static String line(LifeFinding finding, LocalDate today) {
        String about = Stream.of(finding.source(), period(finding.from(), finding.to(), today),
            finding.certainty().label()).filter(part -> !part.isEmpty()).collect(Collectors.joining(" · "));
        return "- " + finding.type().label() + " (" + about + "): " + SafeTruncate.truncate(
            finding.headline().strip().replaceAll("\\s+", " "), finding.type().said() ? SAID_MAX_CHARS : FOUND_MAX_CHARS);
    }

    private static String period(LocalDate from, LocalDate to, LocalDate today) {
        if (to == null) {
            return day(from, today) + (from.isBefore(today.minusDays(1)) ? " óta" : "");
        }
        return from.equals(to) ? day(from, today) : date(from, today) + " – " + date(to, today);
    }

    private static String day(LocalDate day, LocalDate today) {
        return day.equals(today) ? "ma" : day.equals(today.minusDays(1)) ? "tegnap" : date(day, today);
    }

    private static String date(LocalDate day, LocalDate today) {
        return (day.getYear() == today.getYear() ? "" : day.getYear() + ". ") + HuText.day(day);
    }
}
