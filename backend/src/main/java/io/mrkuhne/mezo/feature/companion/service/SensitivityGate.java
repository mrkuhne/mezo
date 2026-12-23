package io.mrkuhne.mezo.feature.companion.service;

import org.springframework.ai.chat.model.ToolContext;
import io.mrkuhne.mezo.feature.companion.tools.ToolContexts;
import io.mrkuhne.mezo.feature.companion.entity.DailySummaryEntity;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.repository.SensitivityQuery;
import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import io.mrkuhne.mezo.feature.people.repository.PersonRepository;
import io.mrkuhne.mezo.feature.people.service.PersonNeedles;
import java.util.ArrayList;
import java.util.List;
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
