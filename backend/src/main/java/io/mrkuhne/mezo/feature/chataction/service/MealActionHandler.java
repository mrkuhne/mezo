package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.MealAiDraftItem;
import io.mrkuhne.mezo.api.dto.MealAiDraftResponse;
import io.mrkuhne.mezo.api.dto.MealItemRequest;
import io.mrkuhne.mezo.api.dto.MealProvenance;
import io.mrkuhne.mezo.api.dto.MealRequest;
import io.mrkuhne.mezo.api.dto.MealResponse;
import io.mrkuhne.mezo.api.dto.MealWindow;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.meal.service.MealAiDraftService;
import io.mrkuhne.mezo.feature.meal.service.MealService;
import io.mrkuhne.mezo.feature.meal.service.dayplan.DayPlanService;
import io.mrkuhne.mezo.feature.nutrition.service.dayplan.WindowState;
import io.mrkuhne.mezo.feature.pantry.repository.PantryItemRepository;
import io.mrkuhne.mezo.feature.pantry.service.PantryService;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Component;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;

/**
 * Meal: {@code {slot, date, time?, title?, text, items: [draft lines]}}. The model only passes the owner's words; the
 * app's own meal estimate ({@link MealAiDraftService}: his pantry, recipes and usual amounts first) makes the lines. A
 * line keeps the draft's shape: {@code kcal} and the macros are for {@code per basisUnit}.
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class MealActionHandler implements ChatActionHandler {

    private static final Set<String> SLOTS = Set.of("breakfast", "lunch", "dinner", "snack");
    private static final Map<String, LocalTime> USUAL_TIME = Map.of("breakfast", LocalTime.of(8, 0),
        "lunch", LocalTime.of(13, 0), "snack", LocalTime.of(16, 0), "dinner", LocalTime.of(19, 0));
    private static final Map<String, String> SLOT_WORD = Map.of("breakfast", "reggeli", "lunch", "ebéd",
        "dinner", "vacsora", "snack", "nasi");
    private static final int MAX_ITEMS = 30;
    private static final TypeReference<LinkedHashMap<String, Object>> MAP = new TypeReference<>() {
    };

    private final ObjectProvider<MealAiDraftService> drafts;
    private final MealService meals;
    private final PantryItemRepository shelf;
    private final PantryService pantry;
    private final DayPlanService dayPlan;
    private final OwnerToday today;
    private final ObjectMapper objectMapper;

    @Override
    public String type() {
        return "meal";
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        LocalDate date = ActionDays.recent(in.date("date", today.today()), today.today());
        LocalTime time = in.time("time");
        if (time != null && moment(date, time).toInstant().isAfter(today.now().plus(5, ChronoUnit.MINUTES))) {
            throw ChatActionErrors.field("time");
        }
        String slot = in.text("slot");
        if (slot != null && !SLOTS.contains(slot)) {
            throw ChatActionErrors.field("slot");
        }
        String title = in.text("title");
        List<Map<String, Object>> items;
        if (in.has("items")) {
            items = in.list("items").stream().map(MealActionHandler::checked).toList();
        } else {
            MealAiDraftResponse draft = estimate(owner, in.requireText("text"));
            slot = slot != null ? slot : draft.getSlot();
            title = draft.getTitle();
            items = draft.getItems().stream().map(this::line).toList();
        }
        if (items.isEmpty() || items.size() > MAX_ITEMS || slot == null) {
            throw ChatActionErrors.field("items");
        }
        LocalTime at = time == null ? assumedTime(date, slot) : time;
        return ActionPayload.of("slot", slot, "date", date.toString(), "time", at.truncatedTo(ChronoUnit.MINUTES).toString(),
            "title", title, "text", in.text("text"), "items", items);
    }

    private MealAiDraftResponse estimate(UUID owner, String text) {
        MealAiDraftService service = drafts.getIfAvailable();
        if (service == null) {
            throw ChatActionErrors.unavailable();
        }
        return service.preview(owner, text);
    }

    private Map<String, Object> line(MealAiDraftItem item) {
        Map<String, Object> m = objectMapper.convertValue(item, MAP);
        m.keySet().removeAll(Set.of("alternatives", "confidence"));
        m.values().removeIf(Objects::isNull);
        return m;
    }

    /** A line as the phone sends it back: only the amount is the owner's to change, but every number is checked. */
    private static Map<String, Object> checked(Map<String, Object> line) {
        ActionPayload p = new ActionPayload(line);
        p.requireText("source");
        p.requireText("name");
        p.requireText("unit");
        p.requireDecimal("amount", "0.01", "5000");
        for (String key : List.of("kcal", "proteinG", "carbsG", "fatG")) {
            p.requireDecimal(key, "0", "10000");
        }
        p.requireDecimal("per", "0.01", "10000");
        return line;
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        LocalDate date = p.date("date", null);
        String slot = p.requireText("slot");
        List<MealItemRequest> items = requests(owner, p.list("items"));
        OffsetDateTime moment = moment(date, p.time("time"));
        MealResponse saved = meals.create(owner, MealRequest.builder().slot(slot).title(p.text("title")).items(items)
            .capturedAt(moment).clientRef(ref).window(window(owner, date, slot, moment.toLocalTime()))
            .provenance(MealProvenance.builder().origin("ai-text").rawText(p.text("text")).build()).build());
        return ActionPayload.of("id", saved.getId().toString(), "state", fingerprint(saved));
    }

    /** The app's estimate of {@code text} as card lines (a correction in words re-estimates the whole meal). */
    List<Map<String, Object>> lines(UUID owner, String text) {
        List<Map<String, Object>> out = estimate(owner, text).getItems().stream().map(this::line).toList();
        if (out.isEmpty() || out.size() > MAX_ITEMS) {
            throw ChatActionErrors.field("newText");
        }
        return out;
    }

    List<MealItemRequest> requests(UUID owner, List<Map<String, Object>> lines) {
        List<MealItemRequest> items = new ArrayList<>();
        for (Map<String, Object> line : lines) {
            items.add(onShelf(owner, objectMapper.convertValue(checked(line), MealItemRequest.class)));
        }
        return items;
    }

    /** A food the draft took from the catalog goes on his shelf now, with the tap (see {@code MealAiDraftService.preview}). */
    private MealItemRequest onShelf(UUID owner, MealItemRequest item) {
        UUID id = item.getPantryItemId();
        if (id != null && shelf.findByIdAndCreatedByAndDeletedFalse(id, owner).isEmpty()) {
            item.setPantryItemId(pantry.addFromCatalog(owner, id).getId());
        }
        return item;
    }

    /**
     * When he ate it, if he did not say: the draft's moment, or the slot's usual hour when that is long past (a
     * breakfast told in the evening) or the meal is of an earlier day. Fixed here, so the card shows it and a late tap
     * does not move the meal.
     */
    private LocalTime assumedTime(LocalDate date, String slot) {
        LocalTime usual = USUAL_TIME.get(slot);
        if (!date.equals(today.today())) {
            return usual;
        }
        LocalTime now = LocalTime.ofInstant(today.now(), today.zone());
        return !"snack".equals(slot) && usual.until(now, ChronoUnit.HOURS) >= 3 ? usual : now;
    }

    private OffsetDateTime moment(LocalDate date, LocalTime time) {
        return date.atTime(time).atZone(today.zone()).toOffsetDateTime();
    }

    /** The planned window this meal answers, so it is timed against his plan: the open one of the slot nearest to it. */
    private MealWindow window(UUID owner, LocalDate date, String slot, LocalTime at) {
        return dayPlan.plan(owner, date).windows().stream()
            .filter(w -> slot.equals(w.slot().wire()) && w.state() != WindowState.DONE && w.state() != WindowState.SKIPPED)
            .min(java.util.Comparator.comparingLong(w -> Math.abs(ChronoUnit.MINUTES.between(w.from(), at))))
            .map(w -> MealWindow.builder().from(w.from().truncatedTo(ChronoUnit.MINUTES).toString())
                .to(w.to().truncatedTo(ChronoUnit.MINUTES).toString()).build())
            .orElse(null);
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        UUID id = new ActionPayload(undo).requireUuid("id");
        Optional<MealResponse> now = meals.find(owner, id);
        if (now.isEmpty()) {
            return;
        }
        if (!fingerprint(now.get()).equals(undo.get("state"))) {
            throw ChatActionErrors.changed();
        }
        meals.delete(owner, id);
    }

    /** What the owner could have edited: slot, day, title, and each line's amount. */
    private static String fingerprint(MealResponse m) {
        return m.getSlot() + "|" + m.getMealDate() + "|" + m.getTitle() + "|" + m.getItems().stream()
            .map(i -> i.getName() + " " + i.getAmount().stripTrailingZeros().toPlainString() + i.getUnit())
            .collect(Collectors.joining(";"));
    }

    /** „Mégis három tojás volt reggelire": of several untapped meals the same slot and day is the one meant. */
    @Override
    public boolean sameThing(Map<String, Object> a, Map<String, Object> b) {
        return Objects.equals(a.get("slot"), b.get("slot")) && Objects.equals(a.get("date"), b.get("date"));
    }

    @Override
    public String line(Map<String, Object> payload) {
        List<Map<String, Object>> items = new ActionPayload(payload).list("items");
        double kcal = items.stream().mapToDouble(MealActionHandler::kcal).sum();
        return SLOT_WORD.get(payload.get("slot")) + " (" + payload.get("date") + "): " + items.stream()
            .map(i -> i.get("name") + " " + i.get("amount") + " " + i.get("unit")).collect(Collectors.joining(", "))
            + "; összesen kb. " + Math.round(kcal) + " kcal";
    }

    static double kcal(Map<String, Object> line) {
        ActionPayload p = new ActionPayload(line);
        return p.decimal("kcal").doubleValue() * p.decimal("amount").doubleValue() / p.decimal("per").doubleValue();
    }
}
