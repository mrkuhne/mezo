package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.memory.service.MemoryFence;
import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.config.ConversationProperties;
import io.mrkuhne.mezo.feature.companion.config.PersonalRecordProperties;
import io.mrkuhne.mezo.feature.companion.repository.PersonalRecordQuery;
import io.mrkuhne.mezo.feature.companion.repository.PersonalRecordSource;
import io.mrkuhne.mezo.feature.companion.repository.SensitivityQuery;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import tools.jackson.databind.ObjectMapper;

/** Bounded transport over complete source records; every omitted byte has an explicit continuation. */
@Service
@RequiredArgsConstructor
public class PersonalRecordService {
    /** Where the stored texts are his own words or what Atlas made of them; the other domains hold measurements. */
    private static final java.util.Set<String> MEMORY_DOMAINS = java.util.Set.of("companion", "people", "journal",
            "character", "proactive", "intention", "ritual", "lifegoal");
    /**
     * Review 2026-12-27, A3: the free-text fields of a measurement source — his own sentences next to the numbers (a
     * check-in's, a workout's, a set's, a sport session's note; an activity's text). Only these are looked at there: a
     * title or a name („Családi pizza”) is no secret.
     */
    private static final java.util.Set<String> NOTE_FIELDS = java.util.Set.of("note", "notes", "closing_note", "text");
    static final String CLOSED_PART = SensitivityGate.CLOSED_PART;
    private static final java.util.Set<String> BOOKKEEPING_FIELDS = java.util.Set.of("created_at", "updated_at",
            "saved_at", "computed_at", "done_at", "exercise_id", "catalog_id");

    private final PersonalRecordQuery records;
    private final PersonalRecordProperties properties;
    private final CompanionProperties companion;
    private final ConversationProperties conversation;
    private final ObjectMapper json;
    private final SensitivityQuery sensitivity;
    private final CurrentFactRule currentFactRule;
    private final MemoryFence memoryFence;
    /** Atlas 1.4 (tool-parity): the tool applies the prompt's visibility (the current rule only with current-rule on). */
    private final io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties atlas;

    public String sources(String domain, Integer offsetValue) {
        int offset = offsetValue == null ? 0 : offsetValue;
        if (offset < 0) return error("Az offset nem lehet negatív.");
        var all = PersonalRecordSource.ALL;
        List<?> values;
        String key;
        if (domain == null || domain.isBlank()) {
            key = "domains";
            values = all.stream().map(PersonalRecordSource::domain).distinct().toList();
        } else {
            // mezo-r36n9.573: water sits with the meals, but it is looked for under nutrition too
            var selected = all.stream().filter(s -> domain.equals("all") || s.domain().equals(domain)
                    || (domain.equals("nutrition") && s.name().equals("water_log"))).toList();
            if (selected.isEmpty()) return error("Ismeretlen domain; kérd le paraméter nélkül a domaineket.");
            key = "sources";
            values = domain.equals("all") ? selected.stream().map(PersonalRecordSource::name).toList()
                    : selected.stream().map(s -> Map.of("source", s.name(), "dateField", s.dateColumn(),
                            "parentSource", s.parentSource(), "parentField", s.parentColumn())).toList();
        }
        int start = Math.min(offset, values.size());
        int count = values.size() - start;
        while (true) {
            var page = new LinkedHashMap<String, Object>();
            page.put(key, values.subList(start, start + count));
            page.put("offset", offset);
            page.put("nextOffset", start + count < values.size() ? start + count : null);
            page.put("total", values.size());
            String rendered = json.writeValueAsString(page);
            if (rendered.length() <= budget()) return rendered;
            if (count > 1) count--;
            else return error("A katalóguselem nem fér az eredménykeretbe.");
        }
    }

    public String read(UUID user, String sourceName, String idText, String parentText, String fromText,
            String toText, String query, Integer offsetValue, Integer contentOffsetValue, OpenAreas areas) {
        return read(user, sourceName, idText, parentText, fromText, toText, query, offsetValue, contentOffsetValue,
                areas, false);
    }

    /** {@code compact}: whole rows without bookkeeping fields, as many as fit (mezo-r36n9.573). */
    public String read(UUID user, String sourceName, String idText, String parentText, String fromText,
            String toText, String query, Integer offsetValue, Integer contentOffsetValue, OpenAreas areas,
            boolean compact) {
        var source = PersonalRecordSource.named(sourceName);
        if (source == null) return error("Ismeretlen forrás. list_personal_sources adja az engedélyezett neveket.");
        int offset = offsetValue == null ? 0 : offsetValue;
        int contentOffset = contentOffsetValue == null ? 0 : contentOffsetValue;
        if (offset < 0 || contentOffset < 0) return error("Az offset és contentOffset nem lehet negatív.");
        if (query != null && query.length() > properties.queryMaxChars()) return error("Túl hosszú keresőszöveg.");
        UUID id;
        UUID parent;
        LocalDate from;
        LocalDate to;
        try {
            id = blank(idText) ? null : UUID.fromString(idText);
            parent = blank(parentText) ? null : UUID.fromString(parentText);
            from = blank(fromText) ? null : LocalDate.parse(fromText);
            to = blank(toText) ? null : LocalDate.parse(toText);
        } catch (IllegalArgumentException | java.time.format.DateTimeParseException e) {
            return error("Érvénytelen UUID vagy ISO dátum (YYYY-MM-DD).");
        }
        if (from != null && to != null && from.isAfter(to)) return error("A kezdődátum nem lehet későbbi a végdátumnál.");
        if (parent != null && source.parentColumn().isEmpty()) return error("Ehhez a forráshoz nincs parentId szűrő.");
        if ((from != null || to != null) && source.dateColumn().isEmpty()) return error("Ehhez a katalógushoz nincs dátumszűrő.");
        if (contentOffset > 0 && id == null) return error("Szövegfolytatáshoz ugyanazt a rekord id-t add meg.");
        int budget = budget();
        int pageSize = id != null ? 1
                : compact ? properties.compactPageSize()
                        : Math.min(properties.pageSize(), Math.max(1, (budget - 300) / 300));
        boolean parity = atlas.toolParity();
        List<PersonalRecordQuery.Row> rows = records.read(user, source, id, parent, from, to, query, offset, pageSize + 1,
                currentFactRule.asOfIfOn().orElse(null), parity); // Atlas 1.2 + 1.4 (parity follows current-rule)
        if (!areas.all() && MEMORY_DOMAINS.contains(source.domain())) {
            Map<UUID, SensitivityQuery.Label> labels = labels(user, source.name(), rows);
            rows = rows.stream().map(row -> new PersonalRecordQuery.Row(row.id(),
                    allowed(row.content(), labels.getOrDefault(row.id(), SensitivityQuery.Label.NONE), areas),
                    row.day())).toList();
        } else if (!areas.all()) {
            // a measurement source: only its notes, and health is the row's own subject (review 2026-12-27, A3)
            OpenAreas notes = SensitivityGate.measurements(areas);
            rows = rows.stream().map(row -> new PersonalRecordQuery.Row(row.id(), notesAllowed(row.content(), notes),
                    row.day())).toList();
        }
        int count = Math.min(pageSize, rows.size());
        if (count > 0 && contentOffset > rows.getFirst().content().length()) return error("A contentOffset a rekord vége után van.");
        if (compact && id == null) {
            for (int fits = count; fits > 0; fits--) {
                String rendered = json.writeValueAsString(compactPage(source, rows, fits, offset));
                if (rendered.length() <= budget) return rendered;
            }
            count = Math.min(count, 1); // one row larger than the budget: the sliced form below continues it
        }
        int overhead = midDayNote(rows, count, offset).map(note -> note.length() + 270).orElse(250);
        int sliceSize = Math.max(1, (budget - overhead - count * 100) / Math.max(1, count * 2));
        while (true) {
            var output = page(sourceName, rows, count, offset, contentOffset, sliceSize);
            String rendered = json.writeValueAsString(output);
            if (rendered.length() <= budget) return rendered;
            if (count > 1) count--;
            else if (sliceSize > 1) sliceSize /= 2;
            else return error("A beállított eredménykeret túl kicsi a forrásolvasáshoz.");
        }
    }

    private Map<String, Object> page(String source, List<PersonalRecordQuery.Row> rows, int count,
            int offset, int start, int sliceSize) {
        var parts = new ArrayList<Map<String, Object>>();
        for (var row : rows.subList(0, count)) {
            String text = row.content();
            int end = Math.min(text.length(), start + sliceSize);
            if (end < text.length() && end > start && Character.isHighSurrogate(text.charAt(end - 1))) {
                end = end - 1 == start ? end + 1 : end - 1;
            }
            var part = new LinkedHashMap<String, Object>();
            part.put("id", row.id());
            part.put("contentOffset", start);
            part.put("nextContentOffset", end < text.length() ? end : null);
            part.put("content", text.substring(start, end));
            parts.add(part);
        }
        var page = new LinkedHashMap<String, Object>();
        page.put("source", source);
        page.put("offset", offset);
        page.put("nextOffset", rows.size() > count ? offset + count : null);
        page.put("hasMore", rows.size() > count);
        midDayNote(rows, count, offset).ifPresent(note -> page.put("note", note));
        page.put("records", parts);
        page.put("continuation", "nextOffset: lista; nextContentOffset: id + contentOffset, offset=0; content: JSON-részlet.");
        return page;
    }

    private Map<String, Object> compactPage(PersonalRecordSource source, List<PersonalRecordQuery.Row> rows,
            int count, int offset) {
        boolean parent = PersonalRecordSource.ALL.stream().anyMatch(s -> s.parentSource().equals(source.name()));
        var records = new ArrayList<Map<String, Object>>();
        for (var row : rows.subList(0, count)) {
            var record = new LinkedHashMap<String, Object>();
            if (source.dateColumn().contains(".") && row.day() != null) record.put("date", row.day());
            ((Map<?, ?>) json.readValue(row.content(), Object.class)).forEach((name, value) -> {
                String field = String.valueOf(name);
                boolean bookkeeping = BOOKKEEPING_FIELDS.contains(field) && !field.equals(source.dateColumn())
                        || field.equals("id") && !parent;
                if (value != null && !bookkeeping) record.put(field, value);
            });
            records.add(record);
        }
        var page = new LinkedHashMap<String, Object>();
        page.put("source", source.name());
        page.put("offset", offset);
        page.put("nextOffset", rows.size() > count ? offset + count : null);
        page.put("hasMore", rows.size() > count);
        midDayNote(rows, count, offset).ifPresent(note -> page.put("note", note));
        page.put("records", records);
        return page;
    }

    /** Said when the page stops inside a day, so a missing row of that day is not read as a missing event. */
    private java.util.Optional<String> midDayNote(List<PersonalRecordQuery.Row> rows, int count, int offset) {
        if (count == 0 || rows.size() <= count) return java.util.Optional.empty();
        String day = rows.get(count - 1).day();
        if (day == null || !day.equals(rows.get(count).day())) return java.util.Optional.empty();
        return java.util.Optional.of("A lap a " + day + ". nap közepén ér véget: ennek a napnak további sorai is "
                + "vannak (offset=" + (offset + count) + ").");
    }

    /**
     * Atlas 4.2 (sensitivity-gate): the record with the sentences of a closed area taken out of its texts, saying so —
     * the row itself stays, so it is never reported as missing. The stored label of a fact or a memory counts too; it
     * is no field of the record, so it is looked up.
     */
    private String allowed(String content, SensitivityQuery.Label stored, OpenAreas areas) {
        Object record = json.readValue(content, Object.class);
        // a health label on what Atlas itself measured is no illness (as in OpenAreas#allowsObservation)
        String label = OpenAreas.ownObservation(stored.source()) && Sensitivity.HEALTH.equals(stored.sensitivity())
                ? null : stored.sensitivity();
        Object rest = allowed(record, label, areas);
        return record.equals(rest) ? content : json.writeValueAsString(rest);
    }

    /** A measurement row with the closed part of its note fields left out; untouched (byte for byte) when nothing is. */
    private String notesAllowed(String content, OpenAreas areas) {
        if (!(json.readValue(content, Object.class) instanceof Map<?, ?> fields)) {
            return content;
        }
        var kept = new LinkedHashMap<Object, Object>(fields);
        boolean changed = false;
        for (var field : fields.entrySet()) {
            if (field.getValue() instanceof String text && NOTE_FIELDS.contains(String.valueOf(field.getKey()))) {
                String rest = SensitivityGate.note(areas, text);
                changed |= !text.equals(rest);
                kept.put(field.getKey(), rest);
            }
        }
        return changed ? json.writeValueAsString(kept) : content;
    }

    private Map<UUID, SensitivityQuery.Label> labels(UUID user, String source, List<PersonalRecordQuery.Row> rows) {
        List<UUID> ids = rows.stream().map(PersonalRecordQuery.Row::id).toList();
        return switch (source) {
            case "knowledge_fact" -> sensitivity.factLabels(user, ids);
            case "memory_item" -> sensitivity.itemLabels(user, ids);
            default -> Map.of();
        };
    }

    private static Object allowed(Object value, String label, OpenAreas areas) {
        return switch (value) {
            case Map<?, ?> fields -> {
                var kept = new LinkedHashMap<Object, Object>();
                fields.forEach((name, field) -> kept.put(name, allowed(field, label, areas)));
                yield kept;
            }
            case List<?> parts -> parts.stream().map(part -> allowed(part, label, areas)).toList();
            case String text when text.strip().contains(" ") -> {
                String part = areas.allowedPart(label, text);
                yield text.equals(part) ? text : (part == null ? "" : part + " ") + CLOSED_PART;
            }
            case null, default -> value;
        };
    }

    private int budget() {
        return memoryFence.room(
                Math.min(conversation.resultMaxChars(), companion.turn().answerer().outcomeMaxCharsPerResult()));
    }

    private boolean blank(String text) { return text == null || text.isBlank(); }
    private String error(String text) { return json.writeValueAsString(Map.of("error", text)); }
}
