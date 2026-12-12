package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.feature.biometrics.weight.service.WeightLogService;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.chataction.service.LoggedEntries.Entry;
import io.mrkuhne.mezo.feature.fuel.service.IntakeService;
import io.mrkuhne.mezo.feature.goal.engine.service.GoalEngineService;
import io.mrkuhne.mezo.feature.habit.service.HabitService;
import io.mrkuhne.mezo.feature.journal.service.JournalService;
import io.mrkuhne.mezo.feature.meal.service.MealCorrectionService;
import io.mrkuhne.mezo.feature.meal.service.MealCorrectionService.Content;
import io.mrkuhne.mezo.feature.meal.service.MealCorrectionService.Line;
import io.mrkuhne.mezo.feature.meal.service.MealService;
import io.mrkuhne.mezo.feature.meal.service.WaterLogService;
import io.mrkuhne.mezo.feature.train.service.SportService;
import java.time.Instant;
import java.time.LocalDate;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Component;

/** Deletes one logged entry: {@code {target, id, name, date, time?, sub?, warning?}}. The undo brings back the same row. */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class RemoveActionHandler implements ChatActionHandler {

    private static final List<String> TARGETS = List.of(LoggedEntries.MEAL, LoggedEntries.WATER, LoggedEntries.WEIGHT,
        LoggedEntries.JOURNAL, LoggedEntries.SPORT, LoggedEntries.SUPPLEMENT, LoggedEntries.HABIT);

    private final LoggedEntries entries;
    private final MealService meals;
    private final MealCorrectionService corrections;
    private final WaterLogService water;
    private final WeightLogService weights;
    private final GoalEngineService goals;
    private final ObjectProvider<JournalService> journal;
    private final SportService sports;
    private final IntakeService intakes;
    private final ObjectProvider<HabitService> habits;
    private final TickList ticks;

    @Override
    public String type() {
        return "remove";
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        Entry e = entries.find(owner, new ActionPayload(input), TARGETS);
        return ActionPayload.of("target", e.target(), "id", e.id(), "name", e.name(), "date", e.date().toString(),
            "time", e.time(), "sub", e.sub(), "warning", e.photo() ? "A fotó nem hozható vissza." : null);
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        String id = p.requireText("id");
        List<String> lines = null;
        Long doneAt = null;
        switch (p.requireText("target")) {
            case LoggedEntries.MEAL -> {
                lines = corrections.find(owner, UUID.fromString(id)).map(Content::lines).orElse(List.of()).stream()
                    .map(Line::id).map(UUID::toString).toList();
                meals.delete(owner, UUID.fromString(id));
            }
            case LoggedEntries.WATER -> water.deleteWaterLog(owner, UUID.fromString(id));
            case LoggedEntries.WEIGHT -> {
                weights.delete(owner, UUID.fromString(id));
                goals.recomputeActiveGoal(owner);
            }
            case LoggedEntries.JOURNAL -> journal.getObject().delete(owner, UUID.fromString(id));
            case LoggedEntries.SPORT -> sports.deleteSportSession(owner, UUID.fromString(id));
            case LoggedEntries.SUPPLEMENT -> intakes.deleteIntake(owner, UUID.fromString(id));
            case LoggedEntries.HABIT -> {
                LocalDate date = p.date("date", null);
                doneAt = ticks.doneAt(owner, id, date).map(Instant::toEpochMilli).orElse(null);
                habits.getObject().uncheck(owner, id, date);
            }
            default -> throw ChatActionErrors.field("target");
        }
        return ActionPayload.of("id", id, "lines", lines, "doneAt", doneAt);
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        String id = new ActionPayload(undo).requireText("id");
        switch (String.valueOf(payload.get("target"))) {
            case LoggedEntries.MEAL -> corrections.restore(owner, UUID.fromString(id),
                undo.get("lines") instanceof Collection<?> c ? c.stream().map(x -> UUID.fromString(x.toString())).toList() : List.of());
            case LoggedEntries.WATER -> water.restore(owner, UUID.fromString(id));
            case LoggedEntries.WEIGHT -> {
                weights.restore(owner, UUID.fromString(id));
                goals.recomputeActiveGoal(owner);
            }
            case LoggedEntries.JOURNAL -> journal.getObject().restore(owner, UUID.fromString(id));
            case LoggedEntries.SPORT -> sports.restoreSportSession(owner, UUID.fromString(id));
            case LoggedEntries.SUPPLEMENT -> intakes.restoreIntake(owner, UUID.fromString(id));
            default -> habits.getObject().putBack(owner, id, new ActionPayload(payload).date("date", null),
                undo.get("doneAt") instanceof Number n ? Instant.ofEpochMilli(n.longValue()) : null);
        }
    }

    @Override
    public boolean sameThing(Map<String, Object> a, Map<String, Object> b) {
        return Objects.equals(a.get("target"), b.get("target"));
    }

    @Override
    public String line(Map<String, Object> p) {
        return "törlés: " + p.get("name") + (p.get("sub") == null ? "" : ", " + p.get("sub")) + " (" + p.get("date")
            + (p.get("time") == null ? "" : " " + p.get("time")) + ")" + (p.get("warning") == null ? "" : "; " + p.get("warning"));
    }
}
