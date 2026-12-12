package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.IntakeRequest;
import io.mrkuhne.mezo.api.dto.IntakeResponse;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.fuel.service.IntakeService;
import io.mrkuhne.mezo.feature.habit.service.HabitService;
import io.mrkuhne.mezo.feature.season.service.ShoppingListService;
import java.time.Duration;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Component;

/**
 * Ticking off what he did, took or bought: {@code {date, rows: [{kind, id, name, sub?, slotKey?, dose?, done?, off?}]}}.
 * One sentence is one card; a row he switched off ({@code off}) or had ticked already ({@code done}) is left alone. The
 * names come in as he said them ({@code names}, {@code slot}); {@link TickList} knows what there is to tick.
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class TickActionHandler implements ChatActionHandler {

    static final String HABIT = "habit";
    static final String SUPPLEMENT = "supplement";
    static final String SHOPPING = "shopping";
    private static final int MAX_ROWS = 20;

    private final TickList list;
    private final ObjectProvider<HabitService> habits;
    private final IntakeService intakes;
    private final ShoppingListService shopping;
    private final OwnerToday today;

    @Override
    public String type() {
        return "tick";
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        LocalDate date = ActionDays.recent(in.date("date", today.today()), today.today());
        List<TickList.Item> all = list.of(owner, date);
        List<String> missing = new ArrayList<>();
        List<Map<String, Object>> rows = in.has("rows") ? again(in.list("rows"), all) : asked(in, all, date, missing);
        if (rows.size() > MAX_ROWS) {
            throw ChatActionErrors.field("names");
        }
        if (rows.stream().allMatch(r -> Boolean.TRUE.equals(r.get("done")))) {
            throw ChatActionErrors.stale("CHAT_ACTION_ALREADY_TICKED");
        }
        if (rows.stream().noneMatch(TickActionHandler::open)) {
            throw ChatActionErrors.field("rows");
        }
        return ActionPayload.of("date", date.toString(), "rows", rows,
            "missing", missing.isEmpty() ? null : missing);
    }

    private List<Map<String, Object>> asked(ActionPayload in, List<TickList.Item> all, LocalDate date,
            List<String> missing) {
        Map<String, TickList.Item> found = new LinkedHashMap<>();
        String slot = in.text("slot");
        if (slot != null) {
            if (StackSlots.zone(slot) == null) {
                throw ChatActionErrors.field("slot");
            }
            all.stream().filter(i -> slot.equals(i.slotKey())).forEach(i -> found.put(i.key(), i));
        }
        for (String name : names(in)) {
            one(name, all, date).ifPresentOrElse(i -> found.putIfAbsent(i.key(), i), () -> missing.add(name));
        }
        if (found.isEmpty()) {
            throw slot == null && missing.isEmpty() ? ChatActionErrors.field("names") : EntryChoice.none(names(all));
        }
        return found.values().stream().map(i -> row(i, false)).toList();
    }

    private static List<String> names(ActionPayload in) {
        return in.raw().get("names") instanceof Collection<?> c
            ? c.stream().filter(Objects::nonNull).map(Object::toString).filter(s -> !s.isBlank()).toList() : List.of();
    }

    private static List<String> names(List<TickList.Item> all) {
        return all.stream().filter(i -> !i.done()).map(TickList.Item::name).toList();
    }

    /** The same thing at several dayparts is one thing he named: the open one nearest to now is meant. */
    private Optional<TickList.Item> one(String name, List<TickList.Item> all, LocalDate date) {
        List<TickList.Item> hits = EntryWords.find(name, all, TickList.Item::name);
        if (hits.isEmpty()) {
            return Optional.empty();
        }
        if (hits.stream().map(i -> i.kind() + i.id()).distinct().count() > 1) {
            List<TickList.Item> open = hits.stream().filter(i -> !i.done()).toList();
            if (open.stream().map(i -> i.kind() + i.id()).distinct().count() != 1) {
                if (open.isEmpty() || !open.stream().allMatch(i -> SHOPPING.equals(i.kind()) && i.name().equalsIgnoreCase(open.getFirst().name()))) {
                    throw EntryChoice.several(hits.stream().map(i -> i.name() + (i.sub() == null ? "" : " (" + i.sub() + ")")).toList());
                }
                return Optional.of(open.getFirst()); // the same thing on this and next week's list: this week's comes first
            }
            hits = open;
        }
        LocalTime now = date.equals(today.today()) ? LocalTime.ofInstant(today.now(), today.zone()) : LocalTime.MIDNIGHT;
        return hits.stream().min(java.util.Comparator.comparing(TickList.Item::done)
            .thenComparing(i -> Duration.between(StackSlots.hour(i.slotKey()), now).abs()));
    }

    /** The card's own rows at the tap: each must still exist, and what was ticked elsewhere meanwhile is done. */
    private static List<Map<String, Object>> again(List<Map<String, Object>> rows, List<TickList.Item> all) {
        Map<String, TickList.Item> byKey = all.stream().collect(Collectors.toMap(TickList.Item::key, i -> i, (a, b) -> a));
        List<Map<String, Object>> out = new ArrayList<>();
        for (Map<String, Object> r : rows) {
            TickList.Item now = byKey.get(TickList.key(r));
            if (now != null && out.stream().noneMatch(o -> TickList.key(o).equals(now.key()))) {
                out.add(row(now, Boolean.TRUE.equals(r.get("off"))));
            }
        }
        if (out.isEmpty()) {
            throw EntryChoice.none(List.of());
        }
        return out;
    }

    private static Map<String, Object> row(TickList.Item i, boolean off) {
        return ActionPayload.of("kind", i.kind(), "id", i.id(), "name", i.name(), "sub", i.sub(), "slotKey", i.slotKey(),
            "dose", i.dose(), "done", i.done() ? Boolean.TRUE : null, "off", off && !i.done() ? Boolean.TRUE : null);
    }

    private static boolean open(Map<String, Object> row) {
        return !Boolean.TRUE.equals(row.get("done")) && !Boolean.TRUE.equals(row.get("off"));
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        LocalDate date = p.date("date", null);
        List<Map<String, Object>> done = new ArrayList<>();
        for (Map<String, Object> r : p.list("rows")) {
            if (!open(r)) {
                continue;
            }
            String id = String.valueOf(r.get("id"));
            switch (String.valueOf(r.get("kind"))) {
                case HABIT -> {
                    OffsetDateTime at = habits.getObject().check(owner, id, date).getHabit().getDoneAt();
                    done.add(ActionPayload.of("kind", HABIT, "id", id, "at", at == null ? null : at.toInstant().toEpochMilli()));
                }
                case SUPPLEMENT -> {
                    String slot = new ActionPayload(r).text("slotKey");
                    IntakeResponse taken = intakes.logIntake(owner, new IntakeRequest().pantryItemId(UUID.fromString(id))
                        .slotKey(slot).dose(new ActionPayload(r).text("dose")).takenAt(moment(date, slot))
                        .clientRef(UUID.nameUUIDFromBytes((ref + id + slot).getBytes(java.nio.charset.StandardCharsets.UTF_8))));
                    done.add(ActionPayload.of("kind", SUPPLEMENT, "id", taken.getId().toString()));
                }
                default -> {
                    shopping.check(owner, UUID.fromString(id), true);
                    done.add(ActionPayload.of("kind", SHOPPING, "id", id));
                }
            }
        }
        return ActionPayload.of("date", date.toString(), "rows", done);
    }

    /** Today it is now; on an earlier day the daypart's usual hour. */
    private OffsetDateTime moment(LocalDate date, String slot) {
        return (date.equals(today.today()) ? today.now().atZone(today.zone())
            : date.atTime(StackSlots.hour(slot)).atZone(today.zone())).toOffsetDateTime();
    }

    /** Row by row. One already unticked elsewhere is taken back as it is; one ticked again since is his, and stays. */
    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        ActionPayload u = new ActionPayload(undo);
        LocalDate date = u.date("date", null);
        for (Map<String, Object> r : u.list("rows")) {
            String id = String.valueOf(r.get("id"));
            switch (String.valueOf(r.get("kind"))) {
                case HABIT -> {
                    if (list.doneAt(owner, id, date).filter(at -> Objects.equals(at.toEpochMilli(), number(r.get("at")))).isPresent()) {
                        habits.getObject().takeBack(owner, id, date);
                    }
                }
                case SUPPLEMENT -> {
                    if (intakes.listForDay(owner, date).getIntakes().stream().anyMatch(i -> i.getId().toString().equals(id))) {
                        intakes.deleteIntake(owner, UUID.fromString(id));
                    }
                }
                default -> {
                    if (list.bought(owner, UUID.fromString(id))) {
                        shopping.check(owner, UUID.fromString(id), false);
                    }
                }
            }
        }
    }

    private static Long number(Object v) {
        return v instanceof Number n ? n.longValue() : null;
    }

    /** A correction names the same day's things again, so the open card of that day is the one meant. */
    @Override
    public boolean sameThing(Map<String, Object> a, Map<String, Object> b) {
        return Objects.equals(a.get("date"), b.get("date"));
    }

    @Override
    public String line(Map<String, Object> payload) {
        return "pipálás (" + payload.get("date") + "): " + new ActionPayload(payload).list("rows").stream()
            .filter(r -> !Boolean.TRUE.equals(r.get("off")))
            .map(r -> r.get("name") + (Boolean.TRUE.equals(r.get("done")) ? " (már kész volt)" : ""))
            .collect(Collectors.joining(", "))
            + (payload.get("missing") == null ? "" : "; NINCS a listáin, ezért kimaradt: " + payload.get("missing"));
    }
}
