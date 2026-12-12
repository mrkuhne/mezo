package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.JournalEntryResponse;
import io.mrkuhne.mezo.api.dto.LogWeightRequest;
import io.mrkuhne.mezo.api.dto.MealProvenance;
import io.mrkuhne.mezo.api.dto.MealRequest;
import io.mrkuhne.mezo.api.dto.SportSessionCreateRequest;
import io.mrkuhne.mezo.api.dto.SportSessionResponse;
import io.mrkuhne.mezo.api.dto.UpdateJournalEntryRequest;
import io.mrkuhne.mezo.feature.biometrics.weight.entity.WeightLogEntity;
import io.mrkuhne.mezo.feature.biometrics.weight.service.WeightLogService;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.chataction.service.LoggedEntries.Entry;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.goal.engine.service.GoalEngineService;
import io.mrkuhne.mezo.feature.journal.service.JournalService;
import io.mrkuhne.mezo.feature.meal.service.MealCorrectionService;
import io.mrkuhne.mezo.feature.meal.service.MealCorrectionService.Content;
import io.mrkuhne.mezo.feature.meal.service.MealCorrectionService.Line;
import io.mrkuhne.mezo.feature.meal.service.MealService;
import io.mrkuhne.mezo.feature.train.service.SportService;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Component;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;

/**
 * Corrects one logged entry: {@code {target, id, name, date, rows: [{label, from, to}], effect?, change}}. {@code change}
 * holds what he asked for (and a re-estimated meal's lines, so the tap needs no estimate); everything he did not mention
 * stays. The undo writes the old content back.
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class FixActionHandler implements ChatActionHandler {

    private static final List<String> TARGETS = List.of(LoggedEntries.MEAL, LoggedEntries.WEIGHT, LoggedEntries.JOURNAL,
        LoggedEntries.SPORT);
    private static final List<String> CHANGES = List.of("item", "amount", "unit", "newText", "slot", "time", "newDate",
        "weightKg", "text", "durationMin", "rpe", "sport", "items");
    private static final List<String> SLOTS = List.of("breakfast", "lunch", "dinner", "snack");
    private static final int MAX_TEXT = 4000;
    private static final TypeReference<LinkedHashMap<String, Object>> MAP = new TypeReference<>() {
    };

    private final LoggedEntries entries;
    private final MealActionHandler mealCard;
    private final MealService meals;
    private final MealCorrectionService corrections;
    private final WeightLogService weights;
    private final GoalEngineService goals;
    private final ObjectProvider<JournalService> journal;
    private final SportService sports;
    private final OwnerToday today;
    private final ObjectMapper objectMapper;

    @Override
    public String type() {
        return "fix";
    }

    @Override
    @SuppressWarnings("unchecked")
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        Entry e = entries.find(owner, in, TARGETS);
        Map<String, Object> change = new LinkedHashMap<>();
        Map<String, Object> from = input.get("change") instanceof Map<?, ?> m ? (Map<String, Object>) m : input;
        CHANGES.stream().filter(k -> from.get(k) != null).forEach(k -> change.put(k, from.get(k)));
        ActionPayload c = new ActionPayload(change);
        List<Map<String, Object>> rows = new ArrayList<>();
        String effect = null;
        switch (e.target()) {
            case LoggedEntries.MEAL -> {
                Content now = (Content) e.value();
                if (c.has("newText") && !c.has("items")) {
                    change.put("items", mealCard.lines(owner, c.text("newText")));
                }
                Content wanted = meal(now, c);
                rows.addAll(mealRows(now, wanted, c));
                effect = c.has("items") || !now.lines().equals(wanted.lines())
                    ? "kb. " + Math.round(now.kcal()) + " → " + Math.round(kcal(wanted, c)) + " kcal" : null;
            }
            case LoggedEntries.WEIGHT -> {
                BigDecimal old = ((WeightLogEntity) e.value()).getWeightKg();
                row(rows, "Súly", CardWords.number(old) + " kg", CardWords.number(kg(c)) + " kg");
            }
            case LoggedEntries.JOURNAL -> {
                JournalEntryResponse old = (JournalEntryResponse) e.value();
                row(rows, "Szöveg", old.getText(), text(c, old.getText()));
                row(rows, "Nap", CardWords.day(e.date()), CardWords.day(day(c, e.date())));
            }
            default -> {
                SportSessionResponse old = (SportSessionResponse) e.value();
                SportSessionCreateRequest to = sport(old, c);
                row(rows, "Sport", SportNames.of(old.getSport()), SportNames.of(to.getSport()));
                row(rows, "Nap", CardWords.day(old.getDate()), CardWords.day(to.getDate()));
                row(rows, "Idő", old.getTime(), to.getTime());
                row(rows, "Hossz", old.getDuration() == null ? null : old.getDuration() + " perc", to.getDuration() + " perc");
                row(rows, "Nehézség", tenth(old.getRpe()), tenth(to.getRpe()));
                effect = to.getKcalOverride() != null || old.getKcal() == null ? null
                    : sports.estimateKcal(owner, to.getSport(), to.getDate(), to.getDuration(), to.getRpe())
                        .filter(k -> !k.equals(old.getKcal())).map(k -> "kb. " + old.getKcal() + " → " + k + " kcal").orElse(null);
            }
        }
        if (rows.isEmpty()) {
            throw ChatActionErrors.stale("CHAT_ACTION_NOTHING_CHANGES");
        }
        return ActionPayload.of("target", e.target(), "id", e.id(), "name", e.name(), "date", e.date().toString(),
            "rows", rows, "effect", effect, "change", change);
    }

    private static void row(List<Map<String, Object>> rows, String label, String from, String to) {
        if (!Objects.equals(from, to)) {
            rows.add(CardWords.change(label, from, to));
        }
    }

    private static String tenth(BigDecimal v) {
        return v == null ? null : CardWords.number(v) + "/10";
    }

    private static BigDecimal kg(ActionPayload c) {
        return c.requireDecimal("weightKg", "30", "300").setScale(2, RoundingMode.HALF_UP);
    }

    private static String text(ActionPayload c, String old) {
        String text = c.has("text") ? c.text("text") : old;
        if (text.length() > MAX_TEXT) {
            throw ChatActionErrors.field("text");
        }
        return text;
    }

    private LocalDate day(ActionPayload c, LocalDate old) {
        return c.has("newDate") ? ActionDays.recent(c.date("newDate", null), today.today()) : old;
    }

    // --- meal ---

    /** The meal with the asked detail changed. A wholly re-told meal ({@code items}) keeps no line of the old one. */
    private Content meal(Content now, ActionPayload c) {
        String slot = c.has("slot") ? c.text("slot") : now.slot();
        if (c.has("slot") && !SLOTS.contains(slot)) {
            throw ChatActionErrors.field("slot");
        }
        LocalDate date = day(c, now.date());
        Instant at = now.at();
        if (c.has("time") || c.has("newDate")) {
            LocalTime time = c.has("time") ? c.time("time") : LocalTime.ofInstant(now.at(), today.zone());
            at = date.atTime(time).atZone(today.zone()).toInstant();
            if (at.isAfter(today.now().plus(5, ChronoUnit.MINUTES))) {
                throw ChatActionErrors.field("time");
            }
        }
        List<Line> lines = c.has("items") || !c.has("item") ? now.lines() : amended(now.lines(), c);
        return new Content(now.id(), slot, now.title(), date, at, now.photo(), lines);
    }

    private static List<Line> amended(List<Line> lines, ActionPayload c) {
        List<Line> hits = EntryWords.find(c.text("item"), lines, Line::name);
        if (hits.size() != 1) {
            throw hits.isEmpty() ? EntryChoice.none(lines.stream().map(FixActionHandler::said).toList())
                : EntryChoice.several(hits.stream().map(FixActionHandler::said).toList());
        }
        Line hit = hits.getFirst();
        BigDecimal amount = c.requireDecimal("amount", "0", "5000");
        if (amount.signum() > 0 && c.has("unit") && !c.text("unit").equalsIgnoreCase(hit.unit())) {
            throw EntryChoice.otherUnit(said(hit));
        }
        if (amount.signum() == 0 && lines.size() == 1) {
            throw ChatActionErrors.field("amount"); // an empty meal is a deletion, and that has its own card
        }
        return lines.stream().filter(l -> l != hit || amount.signum() > 0).map(l -> l != hit ? l
            : new Line(l.id(), l.name(), amount, l.unit(), l.kcal() * amount.doubleValue() / l.amount().doubleValue())).toList();
    }

    private static String said(Line l) {
        return l.name() + " " + CardWords.number(l.amount()) + " " + l.unit();
    }

    private List<Map<String, Object>> mealRows(Content now, Content wanted, ActionPayload c) {
        List<Map<String, Object>> rows = new ArrayList<>();
        if (c.has("items")) {
            row(rows, "Ételek", now.lines().stream().map(FixActionHandler::said).collect(Collectors.joining(", ")),
                c.list("items").stream().map(i -> i.get("name") + " " + CardWords.number(new ActionPayload(i).decimal("amount"))
                    + " " + i.get("unit")).collect(Collectors.joining(", ")));
        } else {
            Map<UUID, Line> kept = wanted.lines().stream().collect(Collectors.toMap(Line::id, l -> l));
            for (Line l : now.lines()) {
                Line to = kept.get(l.id());
                row(rows, l.name(), CardWords.number(l.amount()) + " " + l.unit(),
                    to == null ? "kikerül" : CardWords.number(to.amount()) + " " + to.unit());
            }
        }
        row(rows, "Étkezés", CardWords.MEAL.get(now.slot()), CardWords.MEAL.get(wanted.slot()));
        row(rows, "Nap", CardWords.day(now.date()), CardWords.day(wanted.date()));
        row(rows, "Idő", entries.clock(now.at()), entries.clock(wanted.at()));
        return rows;
    }

    private static double kcal(Content wanted, ActionPayload c) {
        return c.has("items") ? c.list("items").stream().mapToDouble(MealActionHandler::kcal).sum() : wanted.kcal();
    }

    // --- sport ---

    /** Every field again with the asked ones changed: the sheet's own rule. His own measured calories stay. */
    private SportSessionCreateRequest sport(SportSessionResponse old, ActionPayload c) {
        Integer minutes = c.integer("durationMin", 1, 600);
        if (minutes == null && old.getDuration() == null) {
            throw ChatActionErrors.field("durationMin");
        }
        LocalTime time = c.time("time");
        return SportSessionCreateRequest.builder().sport(c.has("sport") ? SportNames.require(c) : old.getSport())
            .date(day(c, old.getDate())).time(time == null ? old.getTime() : time.truncatedTo(ChronoUnit.MINUTES).toString())
            .duration(minutes == null ? old.getDuration() : minutes)
            .rpe(c.has("rpe") ? c.requireDecimal("rpe", "1", "10") : old.getRpe())
            .setsPlayed(old.getSetsPlayed()).rounds(old.getRounds()).shoulderStrain(old.getShoulderStrain()).notes(old.getNotes())
            .kcalOverride(Boolean.FALSE.equals(old.getKcalIsEstimate()) ? old.getKcal() : null).build();
    }

    // --- write and take back ---

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        ActionPayload c = new ActionPayload(objectMapper.convertValue(payload.get("change"), MAP));
        Entry e = entries.find(owner, p, TARGETS);
        UUID id = UUID.fromString(e.id());
        switch (e.target()) {
            case LoggedEntries.MEAL -> {
                Content old = (Content) e.value();
                Content wanted = meal(old, c);
                if (c.has("items")) {
                    meals.update(owner, id, MealRequest.builder().slot(wanted.slot()).title(null)
                        .loggedAt(wanted.at().atZone(today.zone()).toOffsetDateTime()).items(mealCard.requests(owner, c.list("items")))
                        .provenance(MealProvenance.builder().origin("ai-text").rawText(c.text("newText")).build()).build());
                } else {
                    corrections.apply(owner, wanted);
                }
                return ActionPayload.of("id", e.id(), "before", objectMapper.convertValue(old, MAP));
            }
            case LoggedEntries.WEIGHT -> {
                WeightLogEntity old = (WeightLogEntity) e.value();
                weights.delete(owner, id);
                UUID now = weights.log(owner, LogWeightRequest.builder().date(old.getDate()).weightKg(kg(c)).note(old.getNote())
                    .build()).getId(); // recomputes the goal
                return ActionPayload.of("id", now.toString(), "oldId", e.id());
            }
            case LoggedEntries.JOURNAL -> {
                JournalEntryResponse old = (JournalEntryResponse) e.value();
                var saved = journal.getObject().update(owner, id, new UpdateJournalEntryRequest().text(text(c, old.getText()))
                    .occurredOn(day(c, old.getOccurredOn())));
                return ActionPayload.of("id", e.id(), "text", old.getText(), "day", old.getOccurredOn().toString(),
                    "state", saved.getText());
            }
            default -> {
                SportSessionResponse old = (SportSessionResponse) e.value();
                var saved = sports.updateSportSession(owner, id, sport(old, c));
                Map<String, Object> before = objectMapper.convertValue(old, MAP);
                before.values().removeIf(Objects::isNull);
                return ActionPayload.of("id", e.id(), "before", before, "state", SportActionHandler.fingerprint(saved));
            }
        }
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        ActionPayload u = new ActionPayload(undo);
        UUID id = u.requireUuid("id");
        switch (String.valueOf(payload.get("target"))) {
            case LoggedEntries.MEAL -> {
                Content before = objectMapper.convertValue(undo.get("before"), Content.class);
                Content now = corrections.find(owner, id).orElseThrow(ChatActionErrors::changed); // deleted since
                if (!mealAsWritten(before, now, new ActionPayload(objectMapper.convertValue(payload.get("change"), MAP)))) {
                    throw ChatActionErrors.changed();
                }
                corrections.putBack(owner, before);
            }
            case LoggedEntries.WEIGHT -> {
                if (!weights.exists(owner, id)) {
                    throw ChatActionErrors.changed();
                }
                weights.delete(owner, id);
                weights.restore(owner, u.requireUuid("oldId"));
                goals.recomputeActiveGoal(owner);
            }
            case LoggedEntries.JOURNAL -> {
                if (!journal.getObject().findText(owner, id).filter(t -> t.equals(undo.get("state"))).isPresent()) {
                    throw ChatActionErrors.changed();
                }
                journal.getObject().update(owner, id, new UpdateJournalEntryRequest().text(u.requireText("text"))
                    .occurredOn(u.date("day", null)));
            }
            default -> {
                SportSessionResponse now = sports.find(owner, id).orElseThrow(ChatActionErrors::changed);
                if (!SportActionHandler.fingerprint(now).equals(undo.get("state"))) {
                    throw ChatActionErrors.changed();
                }
                sports.updateSportSession(owner, id, sport(objectMapper.convertValue(undo.get("before"),
                    SportSessionResponse.class), new ActionPayload(Map.of())));
            }
        }
    }

    /** Is the meal still what this card made of it? Read from the correction itself, so nothing extra is stored. */
    private boolean mealAsWritten(Content before, Content now, ActionPayload c) {
        Content wanted = meal(before, c);
        List<String> lines = c.has("items")
            ? c.list("items").stream().map(i -> print(new ActionPayload(i).decimal("amount"), i.get("unit"))).toList()
            : wanted.lines().stream().map(l -> print(l.amount(), l.unit())).toList();
        return now.slot().equals(wanted.slot()) && now.date().equals(wanted.date())
            && now.at().truncatedTo(ChronoUnit.MINUTES).equals(wanted.at().truncatedTo(ChronoUnit.MINUTES))
            && now.lines().stream().map(l -> print(l.amount(), l.unit())).toList().equals(lines);
    }

    private static String print(BigDecimal amount, Object unit) {
        return amount.setScale(2, RoundingMode.HALF_UP) + String.valueOf(unit);
    }

    @Override
    public boolean sameThing(Map<String, Object> a, Map<String, Object> b) {
        return Objects.equals(a.get("target"), b.get("target"));
    }

    @Override
    public String line(Map<String, Object> p) {
        return "javítás: " + p.get("name") + " (" + p.get("date") + "): " + CardWords.changes(p)
            + (p.get("effect") == null ? "" : "; " + p.get("effect"));
    }
}
