package io.mrkuhne.mezo.feature.atlas.view.resolver;

import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasValue;
import io.mrkuhne.mezo.api.dto.AtlasWorkoutSummaryPayload;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResult;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlocks;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasResolveContext;
import io.mrkuhne.mezo.feature.atlas.core.block.StandardBlockPayloads;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.atlas.view.metric.ViewFormat;
import io.mrkuhne.mezo.feature.atlas.view.service.ViewToolkit;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.ExerciseSetEntity;
import io.mrkuhne.mezo.feature.train.entity.SportSessionEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseSetRepository;
import io.mrkuhne.mezo.feature.train.repository.SportSessionRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.math.BigDecimal;
import java.time.Duration;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/** {@code workout_summary}: one finished gym session or sport session — a date, or the latest one. */
@Component
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_VIEW_SWITCH, havingValue = "true")
public class WorkoutResolver extends ScopedResolver {

    private static final int LOOKBACK_DAYS = 120;

    private final AtlasDataUseService dataUse;
    private final WorkoutSessionRepository workouts;
    private final SportSessionRepository sports;
    private final ExerciseSetRepository sets;
    private final ExerciseRepository exercises;

    public WorkoutResolver(ViewToolkit kit, AtlasDataUseService dataUse, WorkoutSessionRepository workouts,
        SportSessionRepository sports, ExerciseSetRepository sets, ExerciseRepository exercises) {
        super(kit);
        this.dataUse = dataUse;
        this.workouts = workouts;
        this.sports = sports;
        this.sets = sets;
        this.exercises = exercises;
    }

    @Override
    public Set<String> kinds() {
        return Set.of("workout_summary");
    }

    @Override
    protected AtlasBlockResult doResolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        String lang = lang(context);
        if (!dataUse.allowed(owner, "training")) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "Az edzés adatai ki vannak kapcsolva, ezért ez nem mutatható.",
                "The training data is switched off, so this cannot be shown."));
        }
        Optional<LocalDate> date = request.date("date");
        LocalDate from = date.orElse(context.today().minusDays(LOOKBACK_DAYS));
        LocalDate to = date.orElse(context.today());
        Optional<WorkoutSessionEntity> gym = workouts.findDoneInstancesBetween(owner, from, to).stream()
            .reduce((a, b) -> b);
        Optional<SportSessionEntity> sport = sports.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(owner, from, to)
            .stream().findFirst();
        if (gym.isEmpty() && sport.isEmpty()) {
            return AtlasBlockResult.refused(date.isPresent()
                ? ViewFormat.pick(lang, "Ezen a napon (" + date.get() + ") nincs befejezett edzés.", "There is no finished workout on " + date.get() + ".")
                : ViewFormat.pick(lang, "Nincs befejezett edzés az utóbbi időből.", "There is no finished workout lately."));
        }
        boolean useGym = gym.isPresent() && (sport.isEmpty() || !sport.get().getDate().isAfter(gym.get().getDate()));
        return useGym ? gym(owner, gym.get(), lang) : sport(sport.get(), lang);
    }

    private AtlasBlockResult gym(UUID owner, WorkoutSessionEntity w, String lang) {
        List<ExerciseSetEntity> all = sets.findByCreatedByAndWorkoutSessionIdOrderByCreatedAtAsc(owner, w.getId());
        List<ExerciseSetEntity> working = all.stream()
            .filter(s -> !s.isSkipped() && "working".equals(s.getKind()) && s.getReps() != null && s.getWeightKg() != null).toList();
        double volume = working.stream().mapToDouble(s -> s.getWeightKg().doubleValue() * s.getReps()).sum();
        Map<UUID, String> names = exercises.findByCreatedByAndWorkoutSessionIdInOrderByOrderIndexAsc(owner, List.of(w.getId())).stream()
            .collect(Collectors.toMap(ExerciseEntity::getId, ExerciseEntity::getName, (a, b) -> a));
        List<String> highlights = new ArrayList<>();
        working.stream().max(java.util.Comparator.comparingDouble(s -> s.getWeightKg().doubleValue()))
            .ifPresent(s -> highlights.add(ViewFormat.pick(lang, "Legnehezebb sorozat: ", "Heaviest set: ")
                + names.getOrDefault(s.getExerciseId(), "?") + " " + ViewFormat.number(s.getWeightKg().doubleValue(), lang)
                + " kg × " + s.getReps()));
        Integer minutes = w.getActiveSeconds() != null ? (int) Math.round(w.getActiveSeconds() / 60.0)
            : w.getStartedAt() != null && w.getFinishedAt() != null ? (int) Duration.between(w.getStartedAt(), w.getFinishedAt()).toMinutes() : null;
        String title = w.getMuscle() == null || w.getMuscle().isBlank() ? w.getDayLabel() : w.getMuscle();
        AtlasWorkoutSummaryPayload payload = AtlasWorkoutSummaryPayload.builder().date(w.getDate()).title(clip(title, 120)).kind("gym")
            .duration(minutes == null ? null : AtlasValue.builder().value(BigDecimal.valueOf(minutes)).unit("min")
                .formatted(minutes + " min").build())
            .volume(working.isEmpty() ? null : AtlasValue.builder().value(BigDecimal.valueOf(Math.round(volume))).unit("kg")
                .formatted(Math.round(volume) + " kg").build())
            .sets(working.size()).highlights(highlights).build();
        AtlasEvidenceRef ref = EvidenceRefs.measurement("workout", w.getId(), title);
        String digest = w.getDate() + " " + title + ": " + working.size() + ViewFormat.pick(lang, " munkasorozat", " working sets")
            + (working.isEmpty() ? "" : ", " + ViewFormat.pick(lang, "összvolumen ", "total volume ") + Math.round(volume) + " kg")
            + (minutes == null ? "" : ", " + minutes + " min") + (highlights.isEmpty() ? "" : ". " + highlights.getFirst()) + ".";
        return AtlasBlockResult.of(AtlasBlocks.of(StandardBlockPayloads.WORKOUT_SUMMARY, clip(title, 120), digest, payload, List.of(ref), null),
            List.of(ref), digest);
    }

    private AtlasBlockResult sport(SportSessionEntity s, String lang) {
        String name = s.getSport() == null ? "sport" : s.getSport();
        boolean run = name.toLowerCase().contains("run") || name.toLowerCase().contains("fut");
        List<String> highlights = new ArrayList<>();
        if (s.getSetsPlayed() != null) {
            highlights.add(s.getSetsPlayed() + ViewFormat.pick(lang, " lejátszott szett", " sets played"));
        }
        if (s.getKcal() != null) {
            highlights.add(s.getKcal() + " kcal" + (Boolean.TRUE.equals(s.getKcalIsEstimate()) ? ViewFormat.pick(lang, " (becsült)", " (estimated)") : ""));
        }
        AtlasWorkoutSummaryPayload payload = AtlasWorkoutSummaryPayload.builder().date(s.getDate()).title(clip(name, 120))
            .kind(run ? "run" : "sport")
            .duration(s.getDurationMin() == null ? null : AtlasValue.builder().value(BigDecimal.valueOf(s.getDurationMin())).unit("min")
                .formatted(s.getDurationMin() + " min").build())
            .effort(s.getRpe() == null ? null : AtlasValue.builder().value(s.getRpe()).unit("RPE")
                .formatted("RPE " + ViewFormat.number(s.getRpe().doubleValue(), lang)).build())
            .highlights(highlights).build();
        AtlasEvidenceRef ref = EvidenceRefs.measurement("sport", s.getId(), name);
        String digest = s.getDate() + " " + name + ": " + (s.getDurationMin() == null ? "" : s.getDurationMin() + " min")
            + (s.getRpe() == null ? "" : ", RPE " + ViewFormat.number(s.getRpe().doubleValue(), lang))
            + (highlights.isEmpty() ? "" : ", " + String.join(", ", highlights)) + ".";
        return AtlasBlockResult.of(AtlasBlocks.of(StandardBlockPayloads.WORKOUT_SUMMARY, clip(name, 120), digest, payload, List.of(ref), null),
            List.of(ref), digest);
    }

    private static String clip(String s, int max) {
        return s == null ? "" : s.length() <= max ? s : s.substring(0, max);
    }
}
