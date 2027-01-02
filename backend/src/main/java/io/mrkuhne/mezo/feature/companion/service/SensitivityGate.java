package io.mrkuhne.mezo.feature.companion.service;

import org.springframework.ai.chat.model.ToolContext;
import io.mrkuhne.mezo.feature.companion.tools.ToolContexts;
import io.mrkuhne.mezo.feature.companion.entity.DailySummaryEntity;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.repository.SensitivityQuery;
import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Privacy;
import io.mrkuhne.mezo.feature.people.repository.PersonRepository;
import io.mrkuhne.mezo.feature.people.service.PersonNeedles;
import java.util.ArrayList;
import java.util.EnumSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

/**
 * Atlas 4.2 (mezo-r36n9.485.13, switch {@code sensitivity-gate}): which areas are open right now. One answer for the
 * recall, the picture, the dossier, the people block and the tools of a turn. An area he opened stays open for the rest
 * of that conversation, so it is computed from all his messages in it. Off: {@link OpenAreas#ALL} everywhere.
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class SensitivityGate {

    /** A notification that would show something of a closed area says only this. */
    public static final String OPEN_APP = "Nyisd meg az appot a részletekért.";

    /** Stands where a tool left a closed part of a stored text out. */
    public static final String CLOSED_PART = "[érzékeny rész kihagyva — csak akkor kérd le, ha a kérdés erről szól]";

    private static final String QUOTE = ": ";

    /** Kinds of record whose short form quotes somebody: „Döntés: …”, „Naptári elfoglaltság, 90 perc: „…””. */
    private static final Set<FactType> QUOTED = EnumSet.of(FactType.DECISION, FactType.CALENDAR_EVENT);

    private final AtlasMemoryProperties atlas;
    private final SensitivityQuery query;
    private final PersonRepository persons;

    public boolean on() {
        return atlas.sensitivityGate();
    }

    /** What the conversation so far and {@code question} (his message, or a tool's query) open together. */
    public OpenAreas forQuestion(UUID userId, UUID conversationId, String question) {
        if (!on()) {
            return OpenAreas.ALL;
        }
        List<String> said = new ArrayList<>();
        if (question != null) {
            said.add(question);
        }
        if (conversationId != null) {
            try {
                said.addAll(query.said(userId, conversationId));
            } catch (RuntimeException e) {
                // closed on doubt: only what this question itself opens
                log.warn("Atlas sensitivity gate: the conversation could not be read — the question alone decides", e);
            }
        }
        return OpenAreas.of(said, namesSomebody(userId, said));
    }

    /** A read-only tool's call: the conversation and the tool's own query; inside a message Atlas starts, never more. */
    public OpenAreas forTool(ToolContext context, String query) {
        if (ToolContexts.startedByAtlas(context)) {
            return proactive();
        }
        return forQuestion(ToolContexts.userId(context), ToolContexts.conversationId(context), query);
    }

    /**
     * Review 2026-12-27, A3 (mezo-r36n9.485.47): a free-text note that a domain tool reads out with its measurements (a
     * check-in, weight, sleep, workout or sport note, the evening reflection). The same words are a memory item in the
     * recall and are gated there; here the open part stays and {@link #CLOSED_PART} stands for the rest. Everything
     * open (the switch off too): the note itself.
     */
    public static String note(OpenAreas areas, String note) {
        if (note == null || note.isBlank() || areas.all()) {
            return note;
        }
        String part = areas.allowedPart(null, note);
        return note.equals(part) ? note : (part == null ? "" : part + " ") + CLOSED_PART;
    }

    /**
     * The areas for the notes of a tool that reads out his own measurements (sleep, check-ins, weight, training, the
     * day's practice). Health is such a tool's own subject, so a health note stays (an injury belongs next to the pain
     * score); of the rest only what the conversation opened. These tools take no query, so nothing else could open it.
     */
    public OpenAreas forMeasurements(ToolContext context) {
        return measurements(forTool(context, null));
    }

    /** {@code areas} with health open: for a note that stands next to measurements. Everything open stays so. */
    public static OpenAreas measurements(OpenAreas areas) {
        return areas.and(OpenAreas.PROACTIVE);
    }

    /**
     * The facts of the common source as {@code areas} let them be told (mezo-r36n9.585): of the owner's own words the
     * closed part is left out and {@code mark} stands for it („” in a message Atlas starts: it says nothing of it).
     * Words he meant for himself are closed by the label their memory carries too: „Megint nem hívott vissza." shows
     * nothing by itself.
     */
    public List<LifeFact> shown(UUID userId, OpenAreas areas, String mark, List<LifeFact> facts) {
        if (areas.all()) {
            return facts;
        }
        Map<UUID, String> labels = labels(userId, facts);
        return facts.stream().map(fact -> {
            String label = label(fact, labels.get(fact.sourceId()));
            return fact.withWords(headline(areas, mark, label, fact), told(areas, mark, label, fact.note()));
        }).toList();
    }

    private Map<UUID, String> labels(UUID userId, List<LifeFact> facts) {
        Set<UUID> own = facts.stream().filter(SensitivityGate::own).map(LifeFact::sourceId).filter(Objects::nonNull)
                .collect(Collectors.toSet());
        try {
            return query.sourceLabels(userId, own);
        } catch (RuntimeException e) {
            log.warn("Atlas sensitivity gate: the labels of his notes could not be read — their words alone decide", e);
            return Map.of();
        }
    }

    private static boolean own(LifeFact fact) {
        return fact.type().notePrivacy() == Privacy.INTIMATE;
    }

    /** What he wrote of a person is about that person, whoever labelled it or not. */
    private static String label(LifeFact fact, String stored) {
        return fact.type() == FactType.MENTION && (stored == null || Sensitivity.NONE.equals(stored))
                ? Sensitivity.RELATIONSHIP : stored;
    }

    /** A decision and a calendar title are quoted in the short form: closed, the line still says there was one. */
    private static String headline(OpenAreas areas, String mark, String label, LifeFact fact) {
        int words = fact.headline().indexOf(QUOTE);
        if (!QUOTED.contains(fact.type()) || words < 0) {
            return fact.headline();
        }
        String quoted = fact.headline().substring(words + QUOTE.length());
        boolean inMarks = quoted.startsWith("„") && quoted.endsWith("”");
        String told = told(areas, mark, label, inMarks ? quoted.substring(1, quoted.length() - 1) : quoted);
        return fact.headline().substring(0, words)
            + (told.isEmpty() ? "" : QUOTE + (inMarks && !told.equals(mark) ? "„" + told + "”" : told));
    }

    private static String told(OpenAreas areas, String mark, String label, String words) {
        if (words == null || words.isBlank()) {
            return words;
        }
        String part = areas.allowedPart(label, words);
        return words.equals(part) ? words
                : Stream.of(part == null ? "" : part, mark).filter(text -> !text.isEmpty()).collect(Collectors.joining(" "));
    }

    /** The whole prompt of a message Atlas starts, without what such a message never brings up. */
    public String startedByAtlas(String prompt) {
        return proactive().allowedLines(prompt);
    }

    /** A notification's text: {@code neutral} instead when it would show something of a closed area on the lock screen. */
    public String notice(String text, String neutral) {
        return text == null || proactive().allows(null, text) ? text : neutral;
    }

    /** A day's summary in a message Atlas starts, by its stored label too; „” when nothing of it may stand there. */
    public String startedByAtlas(UUID userId, DailySummaryEntity day) {
        if (!on()) {
            return day.getNarrative();
        }
        String label = Sensitivity.NONE;
        try {
            label = query.sourceLabel(userId, "daily_summary", day.getId());
        } catch (RuntimeException e) {
            log.warn("Atlas sensitivity gate: a day's label could not be read — its words alone decide", e);
        }
        String rest = OpenAreas.PROACTIVE.allowedPart(label, day.getNarrative());
        return rest == null ? "" : rest;
    }

    /** One of his own free texts in a message Atlas starts, by its stored label too; „” when nothing may stand there. */
    public String startedByAtlas(UUID userId, String sourceKind, UUID sourceId, String text) {
        if (!on()) {
            return text;
        }
        String label = Sensitivity.NONE;
        try {
            label = query.sourceLabel(userId, sourceKind, sourceId);
        } catch (RuntimeException e) {
            log.warn("Atlas sensitivity gate: a note's label could not be read — its words alone decide", e);
        }
        String rest = OpenAreas.PROACTIVE.allowedPart(label, text);
        return rest == null ? "" : rest;
    }

    /** A message Atlas starts by itself. */
    public OpenAreas proactive() {
        return on() ? OpenAreas.PROACTIVE : OpenAreas.ALL;
    }

    /** What may stand in the part of the prompt that every question shares. */
    public OpenAreas always() {
        return on() ? OpenAreas.NONE : OpenAreas.ALL;
    }

    private boolean namesSomebody(UUID userId, List<String> said) {
        String text = ToolText.fold(String.join("\n", said));
        try {
            return persons.findAllByCreatedByAndDeletedFalseOrderByNameAsc(userId).stream()
                    .flatMap(person -> PersonNeedles.of(person).stream())
                    .anyMatch(needle -> PersonNeedles.containsAtWordStart(text, needle));
        } catch (RuntimeException e) {
            log.warn("Atlas sensitivity gate: the people could not be read — no name opens the area", e);
            return false;
        }
    }
}
