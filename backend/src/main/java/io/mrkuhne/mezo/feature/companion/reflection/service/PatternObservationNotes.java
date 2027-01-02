package io.mrkuhne.mezo.feature.companion.reflection.service;

import io.mrkuhne.mezo.api.dto.PatternObservationExample;
import io.mrkuhne.mezo.api.dto.PatternObservationLine;
import io.mrkuhne.mezo.feature.companion.entity.PatternEvidenceEnvelope;
import io.mrkuhne.mezo.feature.companion.reflection.service.ObservationContextService.SourceRecord;
import io.mrkuhne.mezo.feature.habit.entity.HabitDayEntity;
import io.mrkuhne.mezo.feature.habit.entity.HabitDefEntity;
import io.mrkuhne.mezo.feature.habit.repository.HabitDefRepository;
import io.mrkuhne.mezo.feature.train.service.SportKindNames;
import java.time.LocalDate;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * mezo-r36n9.599: the dated entries a pattern was read from, in plain words. The row stores only
 * references ({@code sleep_log:<uuid>}); each one is re-read as this user's own record. A reference
 * that no longer resolves, or a record with nothing readable in it, is left out, never shown raw.
 */
@Component
@RequiredArgsConstructor
class PatternObservationNotes {

    private static final int MAX_DAYS = 5;
    private static final int MAX_LINES = 4;
    private static final int QUOTE_CHARS = 120;
    private static final Set<String> CHECK_IN_ORDER = new LinkedHashSet<>(List.of("energy", "stress", "mood", "body",
            "mental", "rested", "motivation", "hunger", "craving", "digestion", "connection", "day_rating", "soreness"));
    private static final Map<String, String> CHECK_IN_WORDS = Map.ofEntries(Map.entry("energy", "energia"),
            Map.entry("stress", "stressz"), Map.entry("mood", "hangulat"), Map.entry("body", "testérzet"),
            Map.entry("mental", "fejben"), Map.entry("rested", "kipihentség"), Map.entry("motivation", "motiváció"),
            Map.entry("hunger", "éhség"), Map.entry("craving", "sóvárgás"), Map.entry("digestion", "emésztés"),
            Map.entry("connection", "kapcsolódás"), Map.entry("day_rating", "a nap mérlege"),
            Map.entry("soreness", "izomláz"));
    /** The words of the app's own questions after an exercise. */
    private static final List<String> JOINT_PAIN = List.of("nincs", "enyhe", "erős");
    private static final List<String> WORKLOAD = List.of("kevés volt", "pont jó", "sok volt");

    /** Stored units in Hungarian; an amount in a unit not listed here is left off. */
    private static final Map<String, String> UNITS = Map.of("g", "g", "ml", "ml", "db", "db", "szelet", "szelet",
            "adag", "adag", "serving", "adag", "tál", "tál", "bowl", "tál", "egg", "tojás");

    private final ObservationContextService records;
    private final HabitDefRepository habitDefs;

    /** Newest day first; one card a day, however many entries it had. */
    List<PatternObservationExample> of(UUID userId, PatternEvidenceEnvelope evidence) {
        var byDay = new TreeMap<LocalDate, Set<PatternObservationLine>>(Comparator.reverseOrder());
        for (String reference : evidence == null || evidence.items() == null ? List.<String>of() : evidence.items()) {
            records.cited(userId, reference, evidence.labels().get(reference)).ifPresent(fact -> {
                LocalDate date = date(fact.day());
                if (date != null) {
                    byDay.computeIfAbsent(date, d -> new LinkedHashSet<>()).add(PatternObservationLine.builder()
                            .icon("text").text(fact.kind() + ": " + shorten(fact.words())).build());
                }
            });
            records.fetch(userId, reference).ifPresent(record -> {
                LocalDate date = date(record.date());
                if (date == null) {
                    return;
                }
                List<PatternObservationLine> lines = lines(userId, record);
                if (!lines.isEmpty()) {
                    byDay.computeIfAbsent(date, d -> new LinkedHashSet<>()).addAll(lines);
                }
            });
        }
        return byDay.entrySet().stream().limit(MAX_DAYS)
                .map(e -> PatternObservationExample.builder().date(e.getKey())
                        .lines(e.getValue().stream().limit(MAX_LINES).toList()).build())
                .toList();
    }

    private List<PatternObservationLine> lines(UUID userId, SourceRecord record) {
        Map<String, String> f = record.fields();
        var out = new ArrayList<PatternObservationLine>();
        switch (record.source()) {
            case "check_in" -> add(out, "mind", checkIn(f));
            case "sleep_log" -> {
                Double hours = number(f.get("duration_h"));
                Double awake = number(f.get("awake_min"));
                add(out, "sleep", hours == null ? null : "Alvás: " + PatternObservationWords.duration(hours));
                add(out, "sleep", awake == null || awake <= 0 ? null
                        : "Ébren az ágyban: " + PatternObservationWords.plain(awake, 0) + " perc");
            }
            case "weight_log" -> {
                Double kg = number(f.get("weight_kg"));
                add(out, "weight", kg == null ? null : "Testsúly: " + PatternObservationWords.plain(kg, 1) + " kg");
            }
            case "water_log" -> {
                Double ml = number(f.get("amount_ml"));
                add(out, "water", ml == null ? null : "Víz: " + PatternObservationWords.plain(ml, 0) + " ml");
            }
            case "meal" -> add(out, "food", text(f.get("title")));
            case "meal_item" -> add(out, "food", mealItem(f));
            case "workout_session" -> {
                String name = "skipped".equals(f.get("status")) ? "Kihagyott edzés" : "Edzés";
                add(out, "training", text(f.get("type")) == null ? name : name + ": " + text(f.get("type")));
            }
            case "sport_session" -> {
                Double minutes = number(f.get("duration_min"));
                add(out, "training", PatternObservationWords.capital(SportKindNames.of(f.get("sport")))
                        + (minutes == null ? "" : ", " + PatternObservationWords.plain(minutes, 0) + " perc"));
            }
            case "run_session_log" -> add(out, "training", "Futás");
            case "exercise" -> add(out, "training", text(f.get("name")));
            case "exercise_set" -> add(out, "training", set(userId, f));
            case "exercise_feedback" -> add(out, "training", feedback(userId, f));
            case "habit_day" -> add(out, "habit", habit(userId, f));
            default -> { /* a journal, gratitude or chat entry speaks through its quote below */ }
        }
        if (text(record.quote()) != null) {
            add(out, "text", "„" + shorten(record.quote().strip().replaceAll("\\s+", " ")) + "”");
        }
        return out;
    }

    private static String checkIn(Map<String, String> f) {
        List<String> parts = CHECK_IN_ORDER.stream().filter(k -> number(f.get(k)) != null).limit(3)
                .map(k -> CHECK_IN_WORDS.get(k) + " " + PatternObservationWords.plain(number(f.get(k)), 0) + "/10").toList();
        return parts.isEmpty() ? null : PatternObservationWords.capital(String.join(", ", parts));
    }

    private static String mealItem(Map<String, String> f) {
        String name = text(f.get("snapshot_name"));
        Double amount = number(f.get("amount"));
        String unit = f.get("unit") == null ? null : UNITS.get(f.get("unit").strip().toLowerCase(Locale.ROOT));
        return name == null || amount == null || unit == null ? name
                : name + ", " + PatternObservationWords.plain(amount, 1) + " " + unit;
    }

    private String set(UUID userId, Map<String, String> f) {
        String name = exerciseName(userId, f);
        Double reps = number(f.get("reps"));
        if (name == null || reps == null || "true".equals(f.get("skipped"))) {
            return null;
        }
        Double kg = number(f.get("weight_kg"));
        return name + ": " + (kg == null || kg == 0 ? "" : PatternObservationWords.plain(kg, 2) + " kg × ")
                + PatternObservationWords.plain(reps, 0) + (kg == null || kg == 0 ? " ismétlés" : "");
    }

    private String feedback(UUID userId, Map<String, String> f) {
        String name = exerciseName(userId, f);
        String workload = word(WORKLOAD, f.get("workload"));
        String pain = word(JOINT_PAIN, f.get("joint_pain"));
        if (name == null || workload == null) {
            return null;
        }
        return name + ": " + workload + (pain == null || pain.equals(JOINT_PAIN.getFirst()) ? "" : ", " + pain + " ízületi fájdalom");
    }

    private String exerciseName(UUID userId, Map<String, String> f) {
        return records.fetch(userId, "exercise:" + f.get("exercise_id")).map(r -> text(r.fields().get("name"))).orElse(null);
    }

    private String habit(UUID userId, Map<String, String> f) {
        String title = f.get("habit_key") == null ? null
                : habitDefs.findByCreatedByAndHabitKeyAndDeletedFalse(userId, f.get("habit_key"))
                        .map(HabitDefEntity::getTitle).orElse(null);
        String state = HabitDayEntity.STATUS_DONE.equals(f.get("status")) ? "kész"
                : HabitDayEntity.STATUS_MISSED.equals(f.get("status")) ? "kimaradt" : null;
        return text(title) == null || state == null ? null : title.strip() + ": " + state;
    }

    private static String word(List<String> words, String raw) {
        Double n = number(raw);
        return n == null || n < 1 || n > words.size() ? null : words.get(n.intValue() - 1);
    }

    private static void add(List<PatternObservationLine> out, String icon, String text) {
        if (text != null) {
            out.add(PatternObservationLine.builder().icon(icon).text(text).build());
        }
    }

    private static String shorten(String s) {
        if (s.length() <= QUOTE_CHARS) {
            return s;
        }
        int cut = s.lastIndexOf(' ', QUOTE_CHARS);
        return s.substring(0, cut > 0 ? cut : s.offsetByCodePoints(0, QUOTE_CHARS / 2)) + "…";
    }

    private static String text(String s) {
        return s == null || s.isBlank() ? null : s.strip();
    }

    private static Double number(String s) {
        try {
            return s == null || s.isBlank() ? null : Double.valueOf(s.strip());
        } catch (NumberFormatException e) {
            return null;
        }
    }

    private static LocalDate date(String iso) {
        try {
            return iso == null ? null : LocalDate.parse(iso);
        } catch (DateTimeParseException e) {
            return null;
        }
    }
}
