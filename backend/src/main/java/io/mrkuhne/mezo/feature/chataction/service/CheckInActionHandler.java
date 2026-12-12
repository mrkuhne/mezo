package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.SaveCheckInRequest;
import io.mrkuhne.mezo.feature.biometrics.checkin.config.CheckInPlanProperties;
import io.mrkuhne.mezo.feature.biometrics.checkin.service.CheckInService;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeSet;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * Check-in: {@code {date, slotTime, answers: {energy: 7, …}, note?, pain?}}. The answers given in the chat join the
 * moment's slot: what was answered there before and not mentioned now stays.
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class CheckInActionHandler implements ChatActionHandler {

    /** The 1–10 items a chat can answer, with the word the prompt uses for them. */
    static final Map<String, String> ITEMS = items();

    private final CheckInService checkIns;
    private final CheckInSlotState slots;
    private final CheckInPlanProperties plan;
    private final OwnerToday today;

    private static Map<String, String> items() {
        Map<String, String> m = new LinkedHashMap<>();
        m.put("energy", "energia");
        m.put("mood", "hangulat");
        m.put("stress", "stressz");
        m.put("body", "test");
        m.put("mental", "fej");
        m.put("motivation", "motiváció");
        m.put("hunger", "éhség");
        m.put("craving", "sóvárgás");
        m.put("rested", "kipihentség");
        m.put("soreness", "izomláz");
        m.put("digestion", "emésztés");
        m.put("connection", "kapcsolódás");
        return java.util.Collections.unmodifiableMap(m);
    }

    @Override
    public String type() {
        return "checkin";
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        LocalDate date = ActionDays.recent(in.date("date", today.today()), today.today());
        ActionPayload given = input.get("answers") instanceof Map<?, ?> nested ? new ActionPayload(strings(nested)) : in;
        Map<String, Object> answers = new LinkedHashMap<>();
        ITEMS.keySet().forEach(item -> {
            Integer v = given.integer(item, 1, 10);
            if (v != null) {
                answers.put(item, v);
            }
        });
        String note = in.text("note");
        if (answers.isEmpty() && note == null) {
            throw ChatActionErrors.field("energy");
        }
        return ActionPayload.of("date", date.toString(), "slotTime", slotTime(in, date), "answers", answers,
            "note", note);
    }

    private static Map<String, Object> strings(Map<?, ?> m) {
        Map<String, Object> out = new LinkedHashMap<>();
        m.forEach((k, v) -> out.put(String.valueOf(k), v));
        return out;
    }

    /** One of the day's fixed moments: the asked one, else the last that has come (the first before dawn). */
    private String slotTime(ActionPayload in, LocalDate date) {
        Set<String> times = new TreeSet<>(plan.slots().keySet());
        String asked = in.text("slotTime");
        if (asked != null) {
            if (!times.contains(asked)) {
                throw ChatActionErrors.field("slotTime");
            }
            return asked;
        }
        LocalTime now = date.isBefore(today.today()) ? LocalTime.MAX : LocalTime.ofInstant(today.now(), today.zone());
        return times.stream().filter(t -> !LocalTime.parse(t).isAfter(now)).reduce((a, b) -> b)
            .orElseGet(() -> times.iterator().next());
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        LocalDate date = p.date("date", null);
        String slot = p.requireText("slotTime");
        Map<String, Object> previous = slots.capture(owner, date, slot);
        Map<String, Object> merged = new LinkedHashMap<>(previous == null ? Map.of() : previous);
        @SuppressWarnings("unchecked")
        Map<String, Object> answers = (Map<String, Object>) payload.get("answers");
        merged.putAll(answers);
        merged.put("date", date.toString());
        merged.put("slotTime", slot);
        merged.put("state", "done");
        if (p.has("note")) {
            String before = previous == null ? null : (String) previous.get("note");
            merged.put("note", before == null || before.isBlank() ? p.text("note") : before + "\n" + p.text("note"));
        }
        Set<Object> asked = new LinkedHashSet<>(
            previous != null && previous.get("askedItems") instanceof List<?> l ? l : List.of());
        asked.addAll(answers.keySet());
        merged.put("askedItems", List.copyOf(asked));
        // the column keeps microseconds; a finer stamp would read as changed when the card is taken back
        merged.put("capturedAt", today.now().truncatedTo(java.time.temporal.ChronoUnit.MICROS).atZone(today.zone()).toOffsetDateTime().toString());
        SaveCheckInRequest request = slots.toRequest(merged);
        var saved = checkIns.saveJoining(owner, request);
        return ActionPayload.of("savedAt", saved.getSavedAt().toString(), "previous", previous);
    }

    @Override
    @SuppressWarnings("unchecked")
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        ActionPayload p = new ActionPayload(payload);
        LocalDate date = p.date("date", null);
        String slot = p.requireText("slotTime");
        if (!slots.unchangedSince(owner, date, slot, (String) undo.get("savedAt"))) {
            throw ChatActionErrors.changed();
        }
        slots.restore(owner, date, slot, (Map<String, Object>) undo.get("previous"));
    }

    @Override
    public String line(Map<String, Object> payload) {
        Map<?, ?> answers = (Map<?, ?>) payload.get("answers");
        String values = answers.entrySet().stream().map(e -> ITEMS.get(e.getKey().toString()) + " " + e.getValue() + "/10")
            .collect(Collectors.joining(", "));
        return "kitöltés (" + payload.get("date") + " " + payload.get("slotTime") + "): " + values
            + (payload.get("note") == null ? "" : (values.isEmpty() ? "" : ", ") + "megjegyzéssel");
    }
}
