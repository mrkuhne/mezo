package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.season.service.MenuPlanner;
import io.mrkuhne.mezo.feature.season.service.MenuService;
import java.time.DayOfWeek;
import java.time.Duration;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * A week of meals from the running Rutin's recipes (mezo-r36n9.414): {@code {weekStart, variant, shoppingCount,
 * days:[{date, meals:[{slot, ordinal, recipeId?, name, kcal, changed?}]}]}}. Planned in memory; the tap saves the week,
 * approves it and makes its shopping list.
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class MenuActionHandler implements ChatActionHandler {

    private final MenuService menu;
    private final OwnerToday today;

    @Override
    public String type() {
        return "menu";
    }

    @Override
    public Duration validFor() {
        return PlanDraft.VALID_FOR;
    }

    @Override
    public boolean keepsPrevious() {
        return true;
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        ActionPayload previous = new ActionPayload(PlanDraft.previous(input));
        LocalDate next = today.today().with(TemporalAdjusters.next(DayOfWeek.MONDAY));
        LocalDate monday = in.date("weekStart", previous.date("weekStart", next))
            .with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        if (monday.isBefore(next.minusWeeks(1)) || monday.isAfter(next.plusWeeks(3))) {
            throw ChatActionErrors.field("weekStart");
        }
        switch (menu.plannable(owner, monday)) {
            case NO_SEASON -> throw ChatActionErrors.stale("CHAT_ACTION_NEEDS_RUTIN");
            case NO_RECIPES -> throw ChatActionErrors.stale("CHAT_ACTION_NEEDS_RECIPES");
            case APPROVED -> throw ChatActionErrors.stale("MENU_NOT_PROPOSED");
            case YES -> { }
        }
        if (in.has("days")) { // the card itself, at the tap: the save fits it to the week of now
            Map<String, Object> card = new LinkedHashMap<>(input);
            card.remove(PlanDraft.CHANGED);
            return card;
        }
        List<Map<String, Object>> rules = new ArrayList<>(previous.list("avoidRules")); // what he once left out stays out
        if (in.has("avoid")) {
            rules.add(ActionPayload.of("words", words(in.text("avoid")), "weekdays", List.copyOf(weekdays(input.get("avoidWeekdays")))));
        }
        List<MenuService.Avoid> avoid = rules.stream().map(MenuActionHandler::rule).toList();
        boolean same = previous.has("days") && monday.toString().equals(previous.text("weekStart"));
        boolean another = Boolean.parseBoolean(in.text("another"));
        MenuService.Proposal week;
        if (same && !another) {
            week = menu.adjust(owner, monday, previous.requireInteger("variant", 0, 100_000), chosen(previous), avoid,
                in.date("swapDate", null), in.text("swapSlot"), in.text("swapRecipe"));
        } else {
            week = menu.propose(owner, monday, same ? previous.requireInteger("variant", 0, 100_000) + 1 : null, avoid);
        }
        Map<String, Object> card = card(week, same ? previous : new ActionPayload(Map.of()));
        if (!rules.isEmpty()) {
            card.put("avoidRules", rules);
        }
        return card;
    }

    private static MenuService.Avoid rule(Map<String, Object> rule) {
        return new MenuService.Avoid(((List<?>) rule.getOrDefault("words", List.of())).stream().map(String::valueOf).toList(),
            weekdays(rule.get("weekdays")));
    }

    private static Map<String, Object> card(MenuService.Proposal week, ActionPayload previous) {
        Map<String, String> before = new HashMap<>();
        for (Map<String, Object> d : previous.list("days")) {
            new ActionPayload(d).list("meals").forEach(m ->
                before.put(d.get("date") + "|" + m.get("slot") + "|" + m.get("ordinal"), String.valueOf(m.get("name"))));
        }
        Map<LocalDate, List<MenuPlanner.Pick>> byDay = week.meals().stream()
            .collect(Collectors.groupingBy(MenuPlanner.Pick::date, java.util.TreeMap::new, Collectors.toList()));
        List<Map<String, Object>> days = new ArrayList<>();
        byDay.forEach((date, picks) -> days.add(ActionPayload.of("date", date.toString(), "meals", picks.stream()
            .sorted(java.util.Comparator.comparingInt(MenuPlanner.Pick::atMin)).map(p -> {
                String old = before.get(date + "|" + p.slot().wire() + "|" + p.ordinal());
                return ActionPayload.of("slot", p.slot().wire(), "ordinal", p.ordinal(),
                    "recipeId", p.recipeId() == null ? null : p.recipeId().toString(), "name", p.name(), "kcal", p.kcal(),
                    "changed", !before.isEmpty() && !p.name().equals(old) ? Boolean.TRUE : null);
            }).toList())));
        return ActionPayload.of("weekStart", week.weekStart().toString(), "variant", week.variant(),
            "shoppingCount", week.shoppingCount(), "days", days);
    }

    private static List<String> words(String csv) {
        return csv == null ? List.of() : Arrays.stream(csv.split("[,;]")).map(String::strip).filter(s -> !s.isEmpty()).toList();
    }

    /** ISO weekdays (1 = Monday), as the model sends them. */
    static Set<Integer> weekdays(Object raw) {
        if (!(raw instanceof List<?> l)) {
            return Set.of();
        }
        return l.stream().map(v -> {
            int d = v instanceof Number n ? n.intValue() : 0;
            if (d < 1 || d > 7) {
                throw ChatActionErrors.field("weekdays");
            }
            return d;
        }).collect(Collectors.toCollection(java.util.TreeSet::new));
    }

    private static List<MenuService.Chosen> chosen(ActionPayload card) {
        List<MenuService.Chosen> out = new ArrayList<>();
        for (Map<String, Object> d : card.list("days")) {
            ActionPayload day = new ActionPayload(d);
            for (Map<String, Object> m : day.list("meals")) {
                ActionPayload meal = new ActionPayload(m);
                out.add(new MenuService.Chosen(day.date("date", null), meal.requireText("slot"),
                    meal.requireInteger("ordinal", 0, 20), meal.uuid("recipeId")));
            }
        }
        return out;
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        MenuService.Approved a = menu.approveChosen(owner, p.date("weekStart", null),
            p.requireInteger("variant", 0, 100_000), chosen(p));
        return ActionPayload.of("weekId", a.weekId().toString(), "before", a.before() == null ? null
            : ActionPayload.of("variant", a.before().variant(), "repeated", a.before().repeated(),
                "mealIds", a.before().mealIds().stream().map(UUID::toString).toList()), "state", a.state());
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        MenuService.Before before = undo.get("before") instanceof Map<?, ?> b ? new MenuService.Before(
            ((Number) b.get("variant")).intValue(), Boolean.TRUE.equals(b.get("repeated")),
            ((List<?>) b.get("mealIds")).stream().map(id -> UUID.fromString(id.toString())).toList()) : null;
        if (!menu.revert(owner, new ActionPayload(undo).requireUuid("weekId"), before,
                String.valueOf(undo.get("state")))) {
            throw ChatActionErrors.changed();
        }
    }

    @Override
    public String line(Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        return "heti menü " + payload.get("weekStart") + " héttől: " + p.list("days").stream().map(d -> d.get("date") + ": "
            + new ActionPayload(d).list("meals").stream().map(m -> String.valueOf(m.get("name")))
                .collect(Collectors.joining(", "))).collect(Collectors.joining("; "))
            + "; bevásárlólista: " + payload.get("shoppingCount") + " tétel";
    }

    @Override
    public String slot(Map<String, Object> payload) {
        return String.valueOf(payload.get("weekStart"));
    }
}
