package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.JournalEntryResponse;
import io.mrkuhne.mezo.api.dto.SportSessionResponse;
import io.mrkuhne.mezo.feature.biometrics.weight.entity.WeightLogEntity;
import io.mrkuhne.mezo.feature.biometrics.weight.repository.WeightLogRepository;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.fuel.service.IntakeService;
import io.mrkuhne.mezo.feature.habit.config.HabitProperties;
import io.mrkuhne.mezo.feature.habit.entity.HabitDayEntity;
import io.mrkuhne.mezo.feature.habit.repository.HabitDayRepository;
import io.mrkuhne.mezo.feature.habit.service.HabitCatalogService;
import io.mrkuhne.mezo.feature.journal.service.JournalService;
import io.mrkuhne.mezo.feature.meal.service.MealCorrectionService;
import io.mrkuhne.mezo.feature.meal.service.MealCorrectionService.Content;
import io.mrkuhne.mezo.feature.meal.service.WaterLogService;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.feature.pantry.repository.PantryItemRepository;
import io.mrkuhne.mezo.feature.train.service.SportService;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * One thing he logged, found by what he said: the kind, the day and a few words. The model never gives an identifier;
 * when several fit, {@link EntryChoice} hands Boop the names to ask about. A card is always about exactly one entry.
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class LoggedEntries {

    static final String MEAL = "meal";
    static final String WATER = "water";
    static final String WEIGHT = "weight";
    static final String JOURNAL = "journal";
    static final String SPORT = "sport";
    static final String SUPPLEMENT = "supplement";
    static final String HABIT = "habit";
    private static final String FROM_HEALTH = "apple_health";
    private static final int NAME_CHARS = 60;

    private final MealCorrectionService meals;
    private final WaterLogService water;
    private final WeightLogRepository weights;
    private final ObjectProvider<JournalService> journal;
    private final SportService sports;
    private final IntakeService intakes;
    private final PantryItemRepository shelf;
    private final HabitDayRepository habitDays;
    private final ObjectProvider<HabitCatalogService> habits;
    private final HabitProperties habitProperties;
    private final OwnerToday today;

    /**
     * {@code id}: the row's id, for a habit its key. {@code words}: everything he may call it by. {@code value}: the domain's
     * own object, for the card that changes it.
     */
    public record Entry(String target, String id, LocalDate date, String name, String time, String sub, String words,
                        boolean photo, boolean fromHealth, Object value) {

        String label() {
            return name + (time == null ? "" : " (" + time + ")") + (sub == null ? "" : ", " + sub);
        }
    }

    /** {@code in}: {@code target, date?, words?, last?} from the model, or the card's own {@code target, date, id}. */
    @Transactional(readOnly = true)
    public Entry find(UUID owner, ActionPayload in, List<String> targets) {
        String target = in.requireText("target");
        if (!targets.contains(target)) {
            throw ChatActionErrors.field("target");
        }
        LocalDate date = ActionDays.recent(in.date("date", today.today()), today.today());
        List<Entry> day = onDay(owner, target, date);
        Entry found = in.has("id")
            ? day.stream().filter(e -> e.id().equals(in.text("id"))).findFirst().orElseThrow(() -> EntryChoice.none(labels(day)))
            : said(day, in);
        if (found.fromHealth()) {
            throw ChatActionErrors.stale("CHAT_ACTION_FROM_HEALTH");
        }
        return found;
    }

    /** {@code day} is oldest first, so the last one is what „az utolsó" means; two that read the same are one question. */
    private static Entry said(List<Entry> day, ActionPayload in) {
        List<Entry> hits = in.has("words") ? EntryWords.find(in.text("words"), day, Entry::words) : day;
        if (hits.isEmpty()) {
            throw EntryChoice.none(labels(day));
        }
        boolean last = Boolean.parseBoolean(in.text("last"));
        boolean alike = hits.stream().map(e -> e.name() + e.sub()).distinct().count() == 1;
        if (hits.size() > 1 && !last && !alike) {
            throw EntryChoice.several(labels(hits));
        }
        return hits.getLast();
    }

    private static List<String> labels(List<Entry> entries) {
        return entries.stream().map(Entry::label).toList();
    }

    private List<Entry> onDay(UUID owner, String target, LocalDate date) {
        return switch (target) {
            case MEAL -> meals.onDay(owner, date).stream().map(this::meal).toList();
            case WATER -> water.onDay(owner, date).stream().map(w -> plain(WATER, w.getId().toString(), date,
                w.getAmountMl() + " ml víz", clock(w.getCreatedAt()), w)).toList();
            case WEIGHT -> weights.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateAscCreatedAtAsc(owner, date, date)
                .stream().map(LoggedEntries::weight).toList();
            case JOURNAL -> journal.getObject().list(owner, date, date).reversed().stream().map(this::journal).toList();
            case SPORT -> sports.onDay(owner, date).stream().map(LoggedEntries::sport).toList();
            case SUPPLEMENT -> supplements(owner, date);
            case HABIT -> habits(owner, date);
            default -> throw ChatActionErrors.field("target");
        };
    }

    private static Entry plain(String target, String id, LocalDate date, String name, String time, Object value) {
        return new Entry(target, id, date, name, time, null, name, false, false, value);
    }

    private Entry meal(Content m) {
        String slot = CardWords.MEAL.getOrDefault(m.slot(), "Étkezés");
        String foods = m.lines().stream().map(MealCorrectionService.Line::name).collect(Collectors.joining(", "));
        String title = m.title() == null || m.title().isBlank() ? foods : m.title();
        return new Entry(MEAL, m.id().toString(), m.date(), slot + ": " + cut(title), clock(m.at()),
            "kb. " + Math.round(m.kcal()) + " kcal",
            slot + ("snack".equals(m.slot()) ? " uzsonna tízórai snack " : " ") + title + " " + foods, m.photo(), false, m);
    }

    private static Entry weight(WeightLogEntity w) {
        String kg = CardWords.number(w.getWeightKg()) + " kg";
        return new Entry(WEIGHT, w.getId().toString(), w.getDate(), kg, null, null, kg + " súly", false,
            FROM_HEALTH.equals(w.getSource()), w);
    }

    private Entry journal(JournalEntryResponse j) {
        return new Entry(JOURNAL, j.getId().toString(), j.getOccurredOn(), cut(j.getText()),
            j.getCreatedAt() == null ? null : clock(j.getCreatedAt().toInstant()), null, j.getText(), false, false, j);
    }

    private static Entry sport(SportSessionResponse s) {
        String name = SportNames.of(s.getSport());
        return new Entry(SPORT, s.getId().toString(), s.getDate(), name.substring(0, 1).toUpperCase(java.util.Locale.ROOT) + name.substring(1),
            s.getTime(), s.getDuration() == null ? null : s.getDuration() + " perc", name, false, false, s);
    }

    private List<Entry> supplements(UUID owner, LocalDate date) {
        var taken = intakes.listForDay(owner, date).getIntakes();
        Map<UUID, String> names = shelf.findAllWithCatalogByIdIn(taken.stream().map(i -> i.getPantryItemId()).distinct().toList())
            .stream().collect(Collectors.toMap(PantryItemEntity::getId, i -> i.getCatalog().getName()));
        return taken.stream().map(i -> {
            String name = names.getOrDefault(i.getPantryItemId(), "Kiegészítő");
            return new Entry(SUPPLEMENT, i.getId().toString(), date, name, clock(i.getTakenAt().toInstant()),
                StackSlots.title(i.getSlotKey()), name, false, false, i);
        }).toList();
    }

    /** Only what he ticked himself; a habit the app counted from his data has no tick to take off. */
    private List<Entry> habits(UUID owner, LocalDate date) {
        HabitCatalogService service = habits.getIfAvailable();
        if (service == null) {
            return List.of();
        }
        if (date.isBefore(today.today().minusDays(habitProperties.backfillDays()))) {
            throw ChatActionErrors.stale("HABIT_TOO_OLD"); // the habits page's own rule
        }
        Map<String, String> titles = service.activeOrderedWithoutBootstrap(owner).stream()
            .collect(Collectors.toMap(d -> d.getHabitKey(), d -> d.getTitle(), (a, b) -> a));
        return habitDays.findByCreatedByAndHabitDate(owner, date).stream()
            .filter(d -> HabitDayEntity.STATUS_DONE.equals(d.getStatus()) && HabitDayEntity.SOURCE_MANUAL.equals(d.getSource())
                && titles.containsKey(d.getHabitKey()))
            .map(d -> plain(HABIT, d.getHabitKey(), date, titles.get(d.getHabitKey()), d.getDoneAt() == null ? null : clock(d.getDoneAt()), d))
            .toList();
    }

    String clock(Instant at) {
        return LocalTime.ofInstant(at, today.zone()).truncatedTo(ChronoUnit.MINUTES).toString();
    }

    private static String cut(String s) {
        return s.length() > NAME_CHARS ? s.substring(0, NAME_CHARS).trim() + "…" : s;
    }
}
