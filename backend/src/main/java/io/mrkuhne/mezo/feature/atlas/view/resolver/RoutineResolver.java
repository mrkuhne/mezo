package io.mrkuhne.mezo.feature.atlas.view.resolver;

import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasRoutineProgressPayload;
import io.mrkuhne.mezo.api.dto.AtlasRoutineProgressPayloadDaysInner;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResult;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlocks;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasResolveContext;
import io.mrkuhne.mezo.feature.atlas.core.block.StandardBlockPayloads;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.atlas.view.metric.ViewFormat;
import io.mrkuhne.mezo.feature.atlas.view.metric.ViewPeriod;
import io.mrkuhne.mezo.feature.atlas.view.service.ViewToolkit;
import io.mrkuhne.mezo.feature.habit.entity.HabitDayEntity;
import io.mrkuhne.mezo.feature.habit.entity.HabitDefEntity;
import io.mrkuhne.mezo.feature.habit.repository.HabitDayRepository;
import io.mrkuhne.mezo.feature.habit.service.HabitCatalogService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/** {@code routine_progress}: how one habit (or all active ones together) went, day by day. */
@Component
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_VIEW_SWITCH, havingValue = "true")
public class RoutineResolver extends ScopedResolver {

    private final AtlasDataUseService dataUse;
    private final HabitDayRepository habitDays;
    private final ObjectProvider<HabitCatalogService> catalog;

    public RoutineResolver(ViewToolkit kit, AtlasDataUseService dataUse, HabitDayRepository habitDays, ObjectProvider<HabitCatalogService> catalog) {
        super(kit);
        this.dataUse = dataUse;
        this.habitDays = habitDays;
        this.catalog = catalog;
    }

    @Override
    public Set<String> kinds() {
        return Set.of("routine_progress");
    }

    @Override
    protected AtlasBlockResult doResolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        String lang = lang(context);
        if (!dataUse.allowed(owner, "habits")) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "A szokások adatai ki vannak kapcsolva, ezért ez nem mutatható.",
                "The habits data is switched off, so this cannot be shown."));
        }
        HabitCatalogService habitCatalog = catalog.getIfAvailable();
        if (habitCatalog == null) {
            // The habit feature is switched off: there is nothing to show.
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "Még nincs aktív szokásod.", "You have no active habits yet."));
        }
        var periods = kit.props().periods();
        ViewPeriod period = kit.period(request, context, periods.defaultRoutineDays(), periods.maxRoutineDays());
        if (period == null) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "A időszak kezdete a vége után van.", "The period starts after it ends."));
        }
        List<HabitDefEntity> defs = habitCatalog.activeOrderedWithoutBootstrap(owner);
        Optional<String> wanted = request.text("habit");
        HabitDefEntity single = null;
        if (wanted.isPresent()) {
            single = find(defs, wanted.get()).orElse(null);
            if (single == null) {
                return AtlasBlockResult.refused(ViewFormat.pick(lang, "Nincs ilyen szokásod: " + wanted.get() + ".",
                    "You have no such habit: " + wanted.get() + "."));
            }
        } else if (defs.isEmpty()) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "Még nincs aktív szokásod.", "You have no active habits yet."));
        }
        Set<String> keys = single != null ? Set.of(single.getHabitKey())
            : defs.stream().map(HabitDefEntity::getHabitKey).collect(Collectors.toSet());
        Map<LocalDate, List<HabitDayEntity>> byDay = new HashMap<>();
        habitDays.findByCreatedByAndHabitDateBetween(owner, period.from(), period.to()).stream()
            .filter(r -> keys.contains(r.getHabitKey()))
            .forEach(r -> byDay.computeIfAbsent(r.getHabitDate(), d -> new ArrayList<>()).add(r));

        LocalDate today = context.today();
        List<AtlasRoutineProgressPayloadDaysInner> days = new ArrayList<>();
        int done = 0;
        int planned = 0;
        for (LocalDate d = period.from(); !d.isAfter(period.to()); d = d.plusDays(1)) {
            String state = state(byDay.get(d), d, today);
            days.add(AtlasRoutineProgressPayloadDaysInner.builder().date(d).state(state).build());
            if ("done".equals(state)) {
                done++;
                planned++;
            } else if ("missed".equals(state)) {
                planned++;
            }
        }
        int streak = 0;
        for (int i = days.size() - 1; i >= 0; i--) {
            String s = days.get(i).getState();
            if ("done".equals(s)) {
                streak++;
            } else if (!(i == days.size() - 1 && period.to().equals(today) && "not_planned".equals(s))) {
                break;
            }
        }
        String name = single != null ? single.getTitle() : ViewFormat.pick(lang, "Szokások", "Habits");
        AtlasRoutineProgressPayload payload = AtlasRoutineProgressPayload.builder().name(clip(name, 80)).from(period.from())
            .to(period.to()).doneDays(done).plannedDays(planned).streak(streak).days(days).build();
        List<AtlasEvidenceRef> evidence = single == null ? List.of() : List.of(EvidenceRefs.measurement("habit", single.getId(), single.getTitle()));
        String digest = name + ", " + period.from() + ".." + period.to() + ": " + done + "/" + planned
            + ViewFormat.pick(lang, " tervezett napon teljesítve", " planned days done") + ", "
            + ViewFormat.pick(lang, "jelenlegi sorozat ", "current streak ") + streak + ViewFormat.pick(lang, " nap.", " days.");
        return AtlasBlockResult.of(AtlasBlocks.of(StandardBlockPayloads.ROUTINE_PROGRESS, clip(name, 120), digest, payload, evidence,
            kit.rules().of(planned, planned / (double) period.days())), evidence, digest);
    }

    private static String state(List<HabitDayEntity> rows, LocalDate d, LocalDate today) {
        if (rows == null || rows.isEmpty()) {
            return "not_planned";
        }
        boolean allDone = rows.stream().allMatch(r -> HabitDayEntity.STATUS_DONE.equals(r.getStatus()));
        if (allDone) {
            return "done";
        }
        boolean open = d.equals(today) && rows.stream().noneMatch(r -> HabitDayEntity.STATUS_MISSED.equals(r.getStatus()));
        return open ? "not_planned" : "missed";
    }

    private static Optional<HabitDefEntity> find(List<HabitDefEntity> defs, String wanted) {
        String w = wanted.strip();
        try {
            UUID id = UUID.fromString(w);
            Optional<HabitDefEntity> byId = defs.stream().filter(h -> id.equals(h.getId())).findFirst();
            if (byId.isPresent()) {
                return byId;
            }
        } catch (IllegalArgumentException ignored) {
            // not an id: a name
        }
        return defs.stream().filter(h -> w.equalsIgnoreCase(h.getHabitKey()) || w.equalsIgnoreCase(h.getTitle())).findFirst()
            .or(() -> defs.stream().filter(h -> h.getTitle().toLowerCase().contains(w.toLowerCase())).findFirst());
    }

    private static String clip(String s, int max) {
        return s.length() <= max ? s : s.substring(0, max);
    }
}
