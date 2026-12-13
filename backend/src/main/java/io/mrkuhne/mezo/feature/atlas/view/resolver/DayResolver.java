package io.mrkuhne.mezo.feature.atlas.view.resolver;

import io.mrkuhne.mezo.api.dto.AtlasDailySummaryPayload;
import io.mrkuhne.mezo.api.dto.AtlasDailySummaryPayloadItemsInner;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasTimelinePayload;
import io.mrkuhne.mezo.api.dto.AtlasTimelinePayloadItemsInner;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResult;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlocks;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasResolveContext;
import io.mrkuhne.mezo.feature.atlas.core.block.StandardBlockPayloads;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.atlas.core.stats.AtlasStats;
import io.mrkuhne.mezo.feature.atlas.core.stats.Baseline;
import io.mrkuhne.mezo.feature.atlas.view.metric.MetricInfo;
import io.mrkuhne.mezo.feature.atlas.view.metric.MetricInfos;
import io.mrkuhne.mezo.feature.atlas.view.metric.ViewFormat;
import io.mrkuhne.mezo.feature.atlas.view.metric.ViewPeriod;
import io.mrkuhne.mezo.feature.atlas.view.service.ViewToolkit;
import io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInRepository;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.feature.habit.entity.HabitDayEntity;
import io.mrkuhne.mezo.feature.habit.repository.HabitDayRepository;
import io.mrkuhne.mezo.feature.habit.service.HabitCatalogService;
import io.mrkuhne.mezo.feature.meal.repository.MealRepository;
import io.mrkuhne.mezo.feature.train.repository.SportSessionRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/** {@code daily_summary} (one day at a glance, with what is missing) and {@code timeline} (what happened, in order). */
@Component
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_VIEW_SWITCH, havingValue = "true")
public class DayResolver extends ScopedResolver {

    private static final List<MetricKey> SUMMARY = List.of(MetricKey.SLEEP_DURATION_H, MetricKey.SLEEP_QUALITY,
        MetricKey.CHECKIN_ENERGY, MetricKey.CHECKIN_MOOD, MetricKey.CHECKIN_STRESS, MetricKey.DAILY_KCAL,
        MetricKey.DAILY_PROTEIN_G, MetricKey.DAILY_WATER_ML, MetricKey.STEPS, MetricKey.COMBINED_LOAD_MIN,
        MetricKey.HABITS_DONE, MetricKey.DAY_SCORE);
    private static final int MAX_TIMELINE = 40;
    private static final DateTimeFormatter HHMM = DateTimeFormatter.ofPattern("HH:mm");
    private static final Set<String> TIMELINE_KINDS = Set.of("workout", "sport", "sleep", "checkin", "meal", "habit");

    private final AtlasDataUseService dataUse;
    private final WorkoutSessionRepository workouts;
    private final SportSessionRepository sports;
    private final SleepLogRepository sleeps;
    private final CheckInRepository checkIns;
    private final MealRepository meals;
    private final HabitDayRepository habitDays;
    private final ObjectProvider<HabitCatalogService> habitCatalog;

    public DayResolver(ViewToolkit kit, AtlasDataUseService dataUse, WorkoutSessionRepository workouts,
        SportSessionRepository sports, SleepLogRepository sleeps, CheckInRepository checkIns, MealRepository meals,
        HabitDayRepository habitDays, ObjectProvider<HabitCatalogService> habitCatalog) {
        super(kit);
        this.dataUse = dataUse;
        this.workouts = workouts;
        this.sports = sports;
        this.sleeps = sleeps;
        this.checkIns = checkIns;
        this.meals = meals;
        this.habitDays = habitDays;
        this.habitCatalog = habitCatalog;
    }

    @Override
    public Set<String> kinds() {
        return Set.of("daily_summary", "timeline");
    }

    @Override
    protected AtlasBlockResult doResolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        return "daily_summary".equals(request.kind()) ? summary(owner, request, context) : timeline(owner, request, context);
    }

    private AtlasBlockResult summary(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        String lang = lang(context);
        LocalDate date = request.date("date").orElse(context.today());
        if (date.isAfter(context.today())) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "Jövőbeli napról még nincs összegzés.", "There is no summary for a future day yet."));
        }
        ViewPeriod day = new ViewPeriod(date, date);
        int baselineDays = kit.props().baselineDays();
        List<AtlasDailySummaryPayloadItemsInner> items = new ArrayList<>();
        List<String> missing = new ArrayList<>();
        List<String> lines = new ArrayList<>();
        List<AtlasEvidenceRef> evidence = new ArrayList<>();
        int present = 0;
        int considered = 0;
        for (MetricKey key : SUMMARY) {
            MetricInfo info = MetricInfos.of(key).orElse(null);
            if (info == null || !dataUse.allowed(owner, info.domain())) {
                continue;
            }
            ViewToolkit.Ask ask = kit.ask(owner, key.name(), lang);
            if (!ask.ok()) {
                continue;
            }
            considered++;
            Map<LocalDate, Double> series = kit.read(owner, info, date.minusDays(baselineDays), date);
            Double v = series.get(date);
            String label = info.label(lang);
            if (v == null || !Double.isFinite(v)) {
                items.add(AtlasDailySummaryPayloadItemsInner.builder().key(key.name().toLowerCase()).label(label)
                    .value(ViewFormat.value(info, null, lang)).state("missing").build());
                missing.add(label);
                continue;
            }
            present++;
            String state = "okay";
            if (info.higherIsBetter()) {
                Baseline b = AtlasStats.baseline(series, date, baselineDays);
                if (b.n() >= 7 && b.mean().isPresent() && b.sd().isPresent()) {
                    var z = AtlasStats.zScore(v, b.mean().getAsDouble(), b.sd().getAsDouble());
                    state = z.isPresent() ? (z.getAsDouble() >= 0.5 ? "good" : z.getAsDouble() <= -1 ? "low" : "okay") : "okay";
                }
            }
            items.add(AtlasDailySummaryPayloadItemsInner.builder().key(key.name().toLowerCase()).label(label)
                .value(ViewFormat.value(info, v, lang)).state(state).build());
            lines.add(label + " " + ViewFormat.text(info, v, lang));
            evidence.add(kit.evidence(info, day, lang));
        }
        if (considered == 0) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "Az adatkörök ki vannak kapcsolva, nincs mit összegezni.",
                "The data domains are switched off, so there is nothing to summarise."));
        }
        AtlasDailySummaryPayload payload = AtlasDailySummaryPayload.builder().date(date).items(items).missing(missing).build();
        String digest = date + ": " + String.join(", ", lines)
            + (missing.isEmpty() ? "." : (lines.isEmpty() ? "" : ". ") + ViewFormat.pick(lang, "Nincs adat: ", "No data: ") + String.join(", ", missing) + ".");
        double cov = present / (double) considered;
        return AtlasBlockResult.of(AtlasBlocks.of(StandardBlockPayloads.DAILY_SUMMARY, date.toString(),
            SeriesResolver.clip(digest, 1100), payload, evidence, kit.rules().of(present, cov)), evidence, digest);
    }

    private AtlasBlockResult timeline(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        String lang = lang(context);
        var periods = kit.props().periods();
        ViewPeriod period = kit.period(request, context, periods.defaultTimelineDays(), periods.maxTimelineDays());
        if (period == null) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "A időszak kezdete a vége után van.", "The period starts after it ends."));
        }
        List<String> wanted = request.texts("kinds").stream().map(String::toLowerCase).filter(TIMELINE_KINDS::contains).toList();
        Set<String> kinds = wanted.isEmpty() ? TIMELINE_KINDS : Set.copyOf(wanted);
        ZoneId zone = context.zone();
        List<AtlasTimelinePayloadItemsInner> all = new ArrayList<>();
        if (kinds.contains("workout") && dataUse.allowed(owner, "training")) {
            workouts.findDoneInstancesBetween(owner, period.from(), period.to()).forEach(w -> all.add(item(w.getDate(),
                w.getFinishedAt() == null ? null : HHMM.format(w.getFinishedAt().atZone(zone)), "workout",
                w.getMuscle() == null || w.getMuscle().isBlank() ? w.getDayLabel() : w.getMuscle(),
                w.getActiveSeconds() == null ? null : Math.round(w.getActiveSeconds() / 60.0) + (lang.equals("en") ? " min" : " perc"))));
        }
        if (kinds.contains("sport") && dataUse.allowed(owner, "training")) {
            sports.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(owner, period.from(), period.to())
                .forEach(s -> all.add(item(s.getDate(), s.getTime(), "sport", s.getSport(),
                    s.getDurationMin() == null ? null : s.getDurationMin() + (lang.equals("en") ? " min" : " perc"))));
        }
        if (kinds.contains("sleep") && dataUse.allowed(owner, "sleep")) {
            sleeps.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(owner, period.from(), period.to())
                .forEach(s -> all.add(item(s.getDate(), s.getWakeup(), "sleep", ViewFormat.pick(lang, "Alvás", "Sleep"),
                    s.getDurationH() == null ? null : ViewFormat.duration(s.getDurationH().doubleValue(), lang))));
        }
        if (kinds.contains("checkin") && dataUse.allowed(owner, "mood")) {
            checkIns.findByCreatedByAndDeletedFalseAndDateBetween(owner, period.from(), period.to())
                .forEach(c -> all.add(item(c.getDate(), c.getSlotTime(), "checkin", "Check-in", null)));
        }
        if (kinds.contains("meal") && dataUse.allowed(owner, "nutrition")) {
            meals.findByCreatedByAndDeletedFalseAndMealDateBetweenOrderByMealDateAsc(owner, period.from(), period.to())
                .forEach(m -> all.add(item(m.getMealDate(), m.getLoggedAt() == null ? null : HHMM.format(m.getLoggedAt().atZone(zone)),
                    "meal", m.getTitle() == null || m.getTitle().isBlank() ? String.valueOf(m.getSlot()) : m.getTitle(), null)));
        }
        // The habit feature switch may be off: then its catalog bean is absent and the habit part is left out.
        HabitCatalogService catalog = habitCatalog.getIfAvailable();
        if (catalog != null && kinds.contains("habit") && dataUse.allowed(owner, "habits")) {
            Map<String, String> titles = new HashMap<>();
            catalog.activeOrderedWithoutBootstrap(owner).forEach(h -> titles.put(h.getHabitKey(), h.getTitle()));
            habitDays.findByCreatedByAndHabitDateBetween(owner, period.from(), period.to()).stream()
                .filter(h -> HabitDayEntity.STATUS_DONE.equals(h.getStatus()))
                .forEach(h -> all.add(item(h.getHabitDate(), h.getDoneAt() == null ? null : HHMM.format(h.getDoneAt().atZone(zone)),
                    "habit", titles.getOrDefault(h.getHabitKey(), h.getHabitKey()), null)));
        }
        all.sort(Comparator.comparing(AtlasTimelinePayloadItemsInner::getDate)
            .thenComparing(i -> i.getTime() == null ? "" : i.getTime()));
        List<AtlasTimelinePayloadItemsInner> kept = all.size() > MAX_TIMELINE ? all.subList(all.size() - MAX_TIMELINE, all.size()) : all;
        AtlasTimelinePayload payload = AtlasTimelinePayload.builder().items(new ArrayList<>(kept)).build();
        StringBuilder digest = new StringBuilder(period.from() + ".." + period.to() + ": " + kept.size()
            + ViewFormat.pick(lang, " esemény", " events"));
        kept.stream().limit(12).forEach(i -> digest.append("; ").append(i.getDate()).append(' ').append(i.getKind()).append(' ').append(i.getTitle())
            .append(i.getDetail() == null ? "" : " (" + i.getDetail() + ")"));
        digest.append('.');
        return AtlasBlockResult.of(AtlasBlocks.of(StandardBlockPayloads.TIMELINE, null, SeriesResolver.clip(digest.toString(), 1100), payload,
            List.of(), null), List.of(), digest.toString());
    }

    private static AtlasTimelinePayloadItemsInner item(LocalDate date, String time, String kind, String title, String detail) {
        String t = time != null && time.matches("\\d{1,2}:\\d{2}") ? (time.length() == 4 ? "0" + time : time) : null;
        return AtlasTimelinePayloadItemsInner.builder().date(date).time(t).kind(kind)
            .title(title == null ? kind : title.length() > 120 ? title.substring(0, 120) : title).detail(detail).build();
    }
}
