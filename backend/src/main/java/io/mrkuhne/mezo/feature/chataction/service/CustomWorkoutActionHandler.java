package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.CustomWorkoutResponse;
import io.mrkuhne.mezo.api.dto.CustomWorkoutUpsertRequest;
import io.mrkuhne.mezo.api.dto.GymExerciseInput;
import io.mrkuhne.mezo.api.dto.PlannedSkipKind;
import io.mrkuhne.mezo.api.dto.PlannedSkipReason;
import io.mrkuhne.mezo.api.dto.PlannedSkipRequest;
import io.mrkuhne.mezo.api.dto.Technique;
import io.mrkuhne.mezo.api.dto.TechniqueSource;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.chataction.entity.ChatActionEntity;
import io.mrkuhne.mezo.feature.chataction.entity.ChatActionStatus;
import io.mrkuhne.mezo.feature.chataction.repository.ChatActionRepository;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.train.service.ExerciseCatalogLookup;
import io.mrkuhne.mezo.feature.train.service.ExerciseCatalogLookup.Entry;
import io.mrkuhne.mezo.feature.train.service.TrainService;
import java.math.BigDecimal;
import java.time.Duration;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * A one-off workout for today (mezo-r36n9.449): Boop names the exercises from the catalogue, the app sets them as it
 * recommends (style, technique, challenge) and with his last weights, the tap saves it as a custom workout and, when
 * it replaces the planned one, skips that. Undo deletes it (and gives the planned one back) while it is unstarted and
 * unchanged. Payload {@code {name, date, minutes, style, effort, replacesPlanned, planned?{label, time}, exercises:
 * [{name, catalogId, muscle, type, warmupSets, sets, repMin, repMax, rir, restSec?, technique?, challenge, weightKg?}],
 * workoutId (after the tap)}}.
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class CustomWorkoutActionHandler implements ChatActionHandler {

    static final String TYPE = "custom_workout";
    static final String QUESTIONS_FIRST = "CHAT_ACTION_WORKOUT_QUESTIONS_FIRST";
    static final int MAX_EXERCISES = 12;
    /** The questions card answered this recently counts for the workout. */
    private static final Duration QUESTIONS_FRESH = Duration.ofHours(12);
    private static final String SKIP_REASON = "Egyedi edzés helyette";

    private final ExerciseCatalogLookup catalog;
    private final TrainService train;
    private final PlannedWorkouts workouts;
    private final SkipWrites skips;
    private final ChatActionRepository cards;
    private final OwnerToday today;

    @Override
    public String type() {
        return TYPE;
    }

    /**
     * Boop's workout for today that waits to be started (the Edzés page shows it on top, mezo-r36n9.449): a card
     * tapped for today whose workout is still saved and was never started. Undone, deleted or started → none.
     */
    public Optional<ChatActionEntity> waitingToday(UUID owner) {
        String day = today.today().toString();
        return cards.findTop10ByCreatedByAndTypeAndStatusAndDeletedFalseOrderByExecutedAtDesc(owner, TYPE,
                ChatActionStatus.DONE.wire()).stream()
            .filter(c -> c.getPayload() != null && day.equals(c.getPayload().get("date")))
            .filter(c -> {
                Object id = c.getPayload().get("workoutId");
                if (id == null) {
                    return false;
                }
                UUID workout;
                try {
                    workout = UUID.fromString(id.toString());
                } catch (IllegalArgumentException e) {
                    return false;
                }
                return train.customWorkoutFingerprint(owner, workout).isPresent() && !train.customWorkoutStarted(owner, workout);
            })
            .findFirst();
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        // The gate is for Boop's draft only: a stored or edited card carries the server-set date (the tool cannot send
        // one), and a card drafted at 8:05 must still save at 20:30.
        if (!in.has("date") && !cards.existsByCreatedByAndTypeAndStatusAndExecutedAtAfterAndDeletedFalse(owner,
                QuestionsActionHandler.TYPE, ChatActionStatus.DONE.wire(), today.now().minus(QUESTIONS_FRESH))) {
            throw ChatActionErrors.stale(QUESTIONS_FIRST);
        }
        String name = in.requireText("name").trim();
        if (name.length() > 60) {
            throw ChatActionErrors.field("name");
        }
        List<Map<String, Object>> asked = in.list("exercises");
        if (asked.isEmpty() || asked.size() > MAX_EXERCISES) {
            throw ChatActionErrors.field("exercises");
        }
        LocalDate date = today.today();
        // „helyette" was answered for the card's day: past midnight it must not skip the new day's workout
        if (in.has("date") && !date.toString().equals(in.text("date"))) {
            throw ChatActionErrors.stale(ChatActionErrors.DAY_PASSED);
        }
        Optional<PlannedWorkouts.Gym> planned = workouts.gym(owner, date);
        if (planned.isPresent() && !in.has("replacesPlanned")) {
            throw ChatActionErrors.field("replacesPlanned"); // helyette vagy mellé?
        }
        boolean replaces = planned.isPresent() && Boolean.TRUE.equals(input.get("replacesPlanned"));
        String effort = in.has("effort") ? in.text("effort") : "medium";
        if (!Set.of("easy", "medium", "hard").contains(effort)) {
            throw ChatActionErrors.field("effort");
        }
        List<Entry> all = catalog.all();
        boolean edited = asked.stream().anyMatch(e -> e.containsKey("repMin"));
        List<GymExerciseInput> rows = new ArrayList<>();
        for (Map<String, Object> e : asked) {
            rows.add(edited ? exact(new ActionPayload(e), all) : wished(new ActionPayload(e), all));
        }
        if (rows.stream().filter(r -> Boolean.TRUE.equals(r.getChallenge())).count() > 1) {
            throw ChatActionErrors.field("challenge");
        }
        // the app's recommendation for what Boop named; what he edited stays as he set it
        List<GymExerciseInput> set = edited ? rows : train.previewCustomWorkout(owner, rows, !"easy".equals(effort));
        Map<UUID, BigDecimal> last = catalog.lastWorkingWeights(owner,
            set.stream().map(GymExerciseInput::getCatalogId).filter(Objects::nonNull).toList());
        List<Map<String, Object>> exercises = new ArrayList<>();
        for (int i = 0; i < set.size(); i++) {
            GymExerciseInput r = set.get(i);
            Object weight = edited && asked.get(i).get("weightKg") != null ? asked.get(i).get("weightKg") : last.get(r.getCatalogId());
            exercises.add(ActionPayload.of("name", r.getName(), "catalogId", r.getCatalogId() == null ? null : r.getCatalogId().toString(),
                "muscle", r.getMuscle(), "type", r.getType().getValue(), "warmupSets", r.getWarmupSets(),
                "sets", r.getWorkingSets(), "repMin", r.getRepMin(), "repMax", r.getRepMax(), "rir", r.getTargetRIR(),
                "restSec", r.getRestSec(), "technique", r.getTechnique() == null || r.getTechnique() == Technique.NONE
                    ? null : r.getTechnique().getValue(),
                "challenge", Boolean.TRUE.equals(r.getChallenge()), "weightKg", weight));
        }
        Map<String, Object> out = ActionPayload.of("name", name, "date", date.toString(), "minutes", minutes(set),
            "style", train.customStyleWire(owner), "effort", effort, "replacesPlanned", replaces,
            "planned", planned.map(g -> ActionPayload.of("label", g.label(),
                "time", g.time() == null ? null : PlannedWorkouts.hhmm(g.time()))).orElse(null),
            "exercises", exercises);
        if (input.get(PlanDraft.PREVIOUS) instanceof Map<?, ?> previous) {
            out.put("changed", changed(previous, out));
        }
        return out;
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        List<Entry> all = catalog.all();
        List<GymExerciseInput> rows = new ArrayList<>();
        for (Map<String, Object> e : p.list("exercises")) {
            GymExerciseInput row = exact(new ActionPayload(e), all);
            row.setAnchorWeightKg(e.get("weightKg") == null ? null : new BigDecimal(e.get("weightKg").toString()));
            rows.add(row);
        }
        CustomWorkoutResponse saved = train.createCustomWorkout(owner, CustomWorkoutUpsertRequest.builder()
            .name(p.requireText("name")).exercises(rows).build(), false);
        payload.put("workoutId", saved.getId().toString());
        Map<String, Object> undo = ActionPayload.of("workoutId", saved.getId().toString(),
            "fingerprint", train.customWorkoutFingerprint(owner, saved.getId()).orElse(""));
        if (Boolean.TRUE.equals(payload.get("replacesPlanned"))) {
            Map<String, Object> skip = skips.write(owner, new PlannedSkipRequest().date(p.date("date", today.today()))
                .kind(PlannedSkipKind.GYM).reasonCategory(PlannedSkipReason.OTHER).reasonText(SKIP_REASON));
            undo.put("skipId", skip.get("id"));
        }
        return undo;
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        ActionPayload u = new ActionPayload(undo);
        UUID id = u.requireUuid("workoutId");
        Optional<String> now = train.customWorkoutFingerprint(owner, id);
        if (now.isPresent()) {
            if (train.customWorkoutStarted(owner, id) || !now.get().equals(u.text("fingerprint"))) {
                throw ChatActionErrors.changed(); // started or edited since: his now, not the card's
            }
            train.deleteCustomWorkout(owner, id);
        }
        if (u.has("skipId")) {
            skips.undo(owner, new ActionPayload(payload).date("date", today.today()),
                ActionPayload.of("id", u.text("skipId")));
        }
    }

    @Override
    public String line(Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        String rows = p.list("exercises").stream()
            .map(e -> e.get("name") + " " + e.get("sets") + "×" + e.get("repMin") + "–" + e.get("repMax")
                + (e.get("technique") == null ? "" : " +" + e.get("technique"))
                + (Boolean.TRUE.equals(e.get("challenge")) ? " +kihívás" : ""))
            .reduce((a, b) -> a + ", " + b).orElse("");
        return "egyedi edzés mára: " + p.text("name") + " (kb. " + payload.get("minutes") + " perc; " + rows + ")"
            + (Boolean.TRUE.equals(payload.get("replacesPlanned")) ? "; a betervezett edzés kimarad" : "");
    }

    @Override
    public boolean keepsPrevious() {
        return true;
    }

    /** A row Boop asked for: a catalogue exercise by its name, and how many working sets. */
    private static GymExerciseInput wished(ActionPayload e, List<Entry> all) {
        Entry entry = resolve(e.text("catalogId"), e.requireText("name"), all);
        int sets = Optional.ofNullable(e.integer("sets", 1, 10)).orElse(3);
        boolean compound = "compound".equals(entry.type());
        return base(entry).warmupSets(compound ? 1 : 0).workingSets(sets).repMin(8).repMax(12).targetRIR(2);
    }

    /** A row as the card carries it (or as he edited it): every number checked, nothing re-set. */
    private static GymExerciseInput exact(ActionPayload e, List<Entry> all) {
        Entry entry = resolve(e.text("catalogId"), e.requireText("name"), all);
        int repMin = e.requireInteger("repMin", 1, 100);
        int repMax = e.requireInteger("repMax", 1, 100);
        if (repMax < repMin) {
            throw ChatActionErrors.field("repMax");
        }
        GymExerciseInput in = base(entry).warmupSets(Optional.ofNullable(e.integer("warmupSets", 0, 5)).orElse(0))
            .workingSets(e.requireInteger("sets", 1, 10)).repMin(repMin).repMax(repMax)
            .targetRIR(e.requireInteger("rir", 0, 5)).restSec(e.integer("restSec", 0, 600))
            .challenge(Boolean.TRUE.equals(e.raw().get("challenge")));
        if (e.has("technique")) {
            try {
                Technique t = Technique.fromValue(e.text("technique"));
                if (t != Technique.NONE) {
                    in.technique(t).techniqueSource(TechniqueSource.PLANNER);
                }
            } catch (IllegalArgumentException bad) {
                throw ChatActionErrors.field("technique");
            }
        }
        return in;
    }

    private static GymExerciseInput base(Entry entry) {
        return new GymExerciseInput().name(entry.name()).muscle(entry.muscle()).catalogId(entry.id())
            .type(GymExerciseInput.TypeEnum.fromValue(entry.type() == null ? "isolation" : entry.type()));
    }

    /** The catalogue exercise by id, else by name; none or several → which one? */
    private static Entry resolve(String catalogId, String name, List<Entry> all) {
        if (catalogId != null) {
            Optional<Entry> byId = all.stream().filter(e -> e.id().toString().equalsIgnoreCase(catalogId)).findFirst();
            if (byId.isPresent()) {
                return byId.get();
            }
        }
        List<Entry> named = ExerciseCatalogLookup.named(all, name);
        if (named.size() == 1) {
            return named.getFirst();
        }
        if (named.size() > 1) {
            Optional<Entry> same = named.stream().filter(e -> e.name().equalsIgnoreCase(name.trim())).findFirst();
            if (same.isPresent()) {
                return same.get();
            }
            throw EntryChoice.several(named.stream().map(Entry::name).toList());
        }
        throw EntryChoice.none(similar(name, all));
    }

    /** Catalogue names sharing a word of at least four letters with what Boop wrote. */
    private static List<String> similar(String name, List<Entry> all) {
        Set<String> words = new HashSet<>(Arrays.stream(name.toLowerCase(Locale.ROOT).split("[^\\p{L}0-9]+"))
            .filter(w -> w.length() >= 4).toList());
        return all.stream().map(Entry::name)
            .filter(n -> Arrays.stream(n.toLowerCase(Locale.ROOT).split("[^\\p{L}0-9]+")).anyMatch(words::contains))
            .limit(12).toList();
    }

    /** Working sets × (40 s + rest), warm-ups a minute each, a minute between exercises, five to start. */
    static int minutes(List<GymExerciseInput> rows) {
        double seconds = 300;
        for (GymExerciseInput r : rows) {
            int rest = r.getRestSec() != null ? r.getRestSec()
                : GymExerciseInput.TypeEnum.COMPOUND == r.getType() ? 150 : 90;
            seconds += r.getWorkingSets() * (40 + rest) + 60.0 * (r.getWarmupSets() == null ? 0 : r.getWarmupSets()) + 60;
        }
        return (int) (Math.round(seconds / 60 / 5) * 5);
    }

    /** What is new since the card it replaces: {@code name} and {@code item:<exercise>} keys. */
    private static List<String> changed(Map<?, ?> previous, Map<String, Object> now) {
        List<String> out = new ArrayList<>();
        if (!Objects.equals(previous.get("name"), now.get("name"))) {
            out.add("name");
        }
        Map<Object, Object> before = new LinkedHashMap<>();
        if (previous.get("exercises") instanceof List<?> list) {
            for (Object o : list) {
                if (o instanceof Map<?, ?> m) {
                    before.put(m.get("name"), m.get("sets") + "/" + m.get("repMin") + "/" + m.get("repMax"));
                }
            }
        }
        @SuppressWarnings("unchecked")
        List<Map<String, Object>> rows = (List<Map<String, Object>>) now.get("exercises");
        for (Map<String, Object> r : rows) {
            Object was = before.get(r.get("name"));
            if (was == null || !was.equals(r.get("sets") + "/" + r.get("repMin") + "/" + r.get("repMax"))) {
                out.add("item:" + r.get("name"));
            }
        }
        return out;
    }
}
