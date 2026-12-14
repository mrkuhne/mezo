package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * A few questions with tap answers before a plan (mezo-r36n9.449, owner 2026-12-14): Boop never builds a workout
 * before he answered them. {@code {topic, title, date, questions: [{id, text, options: [{id, label}], answer?}]}}.
 * The questions are the server's (a closed list), the model only asks for the card. The tap writes nothing: the
 * answers stay on the card and the phone sends them as his message, so it has no undo.
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class QuestionsActionHandler implements ChatActionHandler {

    static final String TYPE = "questions";
    static final String WORKOUT = "workout";

    private final PlannedWorkouts workouts;
    private final OwnerToday today;

    private record Question(String id, String text, List<String[]> options) {}

    private static final List<Question> WORKOUT_QUESTIONS = List.of(
        new Question("time", "Mennyi időd van?",
            List.of(new String[] {"30", "30 perc"}, new String[] {"45", "45 perc"}, new String[] {"60", "1 óra"},
                new String[] {"75", "75 perc vagy több"})),
        new Question("feel", "Hogy érzed magad?",
            List.of(new String[] {"fresh", "Friss"}, new String[] {"ok", "Átlagos"}, new String[] {"tired", "Fáradt"},
                new String[] {"sore", "Fáj valami"})),
        new Question("effort", "Mennyire nyomnád?",
            List.of(new String[] {"easy", "Könnyedén"}, new String[] {"medium", "Közepesen"},
                new String[] {"hard", "Keményen"})));

    @Override
    public String type() {
        return TYPE;
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        String topic = in.has("topic") ? in.text("topic") : WORKOUT;
        if (!WORKOUT.equals(topic)) {
            throw ChatActionErrors.field("topic");
        }
        List<Question> questions = new ArrayList<>(WORKOUT_QUESTIONS);
        workouts.gym(owner, today.today()).ifPresent(g -> questions.add(new Question("planned",
            "Ma " + (g.label() == null ? "edzés" : CardWordsArticle.the(g.label())) + " van betervezve"
                + (g.time() == null ? "" : " " + PlannedWorkouts.hhmm(g.time()) + "-ra") + ". Ezt helyette csinálnád, vagy mellé?",
            List.of(new String[] {"replace", "Helyette"}, new String[] {"extra", "Mellé"}))));
        Map<String, String> given = answers(input);
        List<Map<String, Object>> out = questions.stream().map(q -> {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("id", q.id());
            m.put("text", q.text());
            m.put("options", q.options().stream().map(o -> (Object) ActionPayload.of("id", o[0], "label", o[1])).toList());
            String a = given.get(q.id());
            if (a != null && q.options().stream().anyMatch(o -> o[0].equals(a))) {
                m.put("answer", a);
            }
            return m;
        }).toList();
        return ActionPayload.of("topic", topic, "title", "Pár kérdés az edzéshez", "date", today.today().toString(),
            "questions", out);
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        for (Map<String, Object> q : new ActionPayload(payload).list("questions")) {
            if (q.get("answer") == null) {
                throw ChatActionErrors.field("answers");
            }
        }
        return null; // nothing written, nothing to take back
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        // never called: execute keeps no undo
    }

    @Override
    public String line(Map<String, Object> payload) {
        List<Map<String, Object>> qs = new ActionPayload(payload).list("questions");
        String answered = qs.stream().filter(q -> q.get("answer") != null).map(q -> q.get("text") + " " + label(q))
            .collect(Collectors.joining("; "));
        return "kérdéskártya az edzéshez" + (answered.isEmpty() ? "" : " (válaszok: " + answered + ")");
    }

    /** „a" or „az" before a name, by its first sound. */
    static final class CardWordsArticle {
        private CardWordsArticle() {}

        static String the(String name) {
            String first = name.isEmpty() ? "" : name.substring(0, 1).toLowerCase(java.util.Locale.ROOT);
            return ("aáeéiíoóöőuúüű".contains(first) && !first.isEmpty() ? "az " : "a ") + name;
        }
    }

    /** The answers of an earlier copy of the card, by question id. */
    private static Map<String, String> answers(Map<String, Object> input) {
        Map<String, String> out = new LinkedHashMap<>();
        if (input.get("questions") instanceof List<?> list) {
            for (Object o : list) {
                if (o instanceof Map<?, ?> m && m.get("id") != null && m.get("answer") != null) {
                    out.put(m.get("id").toString(), m.get("answer").toString());
                }
            }
        }
        return out;
    }

    @SuppressWarnings("unchecked")
    private static String label(Map<String, Object> q) {
        Object options = q.get("options");
        if (options instanceof List<?> list) {
            for (Object o : list) {
                if (o instanceof Map<?, ?> m && Objects.equals(m.get("id"), q.get("answer"))) {
                    return String.valueOf(((Map<String, Object>) m).get("label"));
                }
            }
        }
        return String.valueOf(q.get("answer"));
    }
}
