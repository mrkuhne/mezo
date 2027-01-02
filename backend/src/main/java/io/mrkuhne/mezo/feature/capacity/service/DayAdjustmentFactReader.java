package io.mrkuhne.mezo.feature.capacity.service;

import io.mrkuhne.mezo.feature.capacity.entity.DayAdjustmentEntity;
import io.mrkuhne.mezo.feature.capacity.repository.DayAdjustmentRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.lifelog.service.OwnerClock;
import io.mrkuhne.mezo.feature.train.entity.ReadinessChoiceEntity.Choice;
import io.mrkuhne.mezo.feature.train.entity.ReadinessChoiceEntity;
import io.mrkuhne.mezo.feature.train.repository.ReadinessChoiceRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutDayAdjustmentRepository;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What was changed on a day's plan and accepted, as facts of that day (mezo-r36n9.585). */
@Slf4j
@Service
@RequiredArgsConstructor
public class DayAdjustmentFactReader implements FactReader {

    /** Accepted and still true; a proposed, declined or undone change is no fact. */
    private static final List<String> TRUE_STATES = List.of("active", "waiting", "done");
    private static final Map<String, String> SLOTS = Map.of("breakfast", "reggeli", "lunch", "ebéd", "dinner", "vacsora",
        "snack", "snack");
    private static final int PERCENT = 100;

    private final DayAdjustmentRepository adjustments;
    private final WorkoutDayAdjustmentRepository setDeltas;
    private final ReadinessChoiceRepository choices;
    private final OwnerClock ownerClock;

    @Override
    public FactType type() {
        return FactType.DAY_ADJUSTMENT;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        List<LifeFact> facts = new ArrayList<>();
        adjustments.findByCreatedByAndStateInAndDateBetweenAndDeletedFalseOrderByDateAscCreatedAtAsc(
            user, TRUE_STATES, from, to).forEach(a -> change(a).ifPresent(words -> facts.add(
                LifeFact.of(FactType.DAY_ADJUSTMENT, a.getId(), a.getDate())
                    .headline("Módosítás: " + words).recordedAt(a.getCreatedAt()).build())));
        setDeltas.findByCreatedByAndDateBetweenAndDeletedFalse(user, from, to).stream()
            .filter(d -> d.getSetDelta() != 0)
            .forEach(d -> facts.add(LifeFact.of(FactType.DAY_ADJUSTMENT, d.getId(), d.getDate())
                .headline("Módosítás: gyakorlatonként " + Math.abs(d.getSetDelta()) + " sorozattal "
                    + (d.getSetDelta() < 0 ? "kevesebb" : "több"))
                .detail("a terv sorozatszámai már ezzel számolnak")
                .recordedAt(d.getCreatedAt()).build()));
        choices.findByCreatedByAndDateBetweenAndDeletedFalse(user, from, to).forEach(c -> facts.add(choice(c)));
        facts.sort(Comparator.comparing(LifeFact::day).thenComparing(LifeFact::headline));
        return List.copyOf(facts);
    }

    private static LifeFact choice(ReadinessChoiceEntity c) {
        return LifeFact.of(FactType.DAY_ADJUSTMENT, c.getId(), c.getDate())
            .headline("Reggeli döntés: " + (c.getChoice() == Choice.LIGHTEN ? "könnyebb nap" : "marad az eredeti terv"))
            .recordedAt(c.getCreatedAt()).build();
    }

    /** One unreadable row must not hide the day's other changes. */
    private Optional<String> change(DayAdjustmentEntity row) {
        try {
            return Optional.of(words(AdjustmentPayload.parse(row.getKind(), row.getPayload())));
        } catch (SystemRuntimeErrorException e) {
            log.warn("Day adjustment {} of kind {} cannot be read, left out of the facts", row.getId(), row.getKind());
            return Optional.empty();
        }
    }

    private String words(AdjustmentPayload payload) {
        return switch (payload) {
            case AdjustmentPayload.MoveSessionDay m -> "az edzés átkerült erre a napra: " + HuText.day(m.toDate());
            case AdjustmentPayload.ShiftSessionTime t -> "az edzés új kezdése " + t.time();
            case AdjustmentPayload.ShortenSession m -> "az edzés " + m.minutes() + " percre rövidítve";
            case AdjustmentPayload.LightenSession l -> "az edzés a sorozatok " + Math.round(l.setsFactor() * PERCENT)
                + "%-ára könnyítve";
            case AdjustmentPayload.SwapSessionKind k -> "edzés helyett " + ("walk".equals(k.to()) ? "séta" : "átmozgatás");
            case AdjustmentPayload.SkipSession k -> "az edzés kimarad";
            case AdjustmentPayload.ShiftBedtime b -> "lefekvés ezen az estén " + b.bedtime() + "-kor";
            case AdjustmentPayload.MoveMealEnergy e -> "étkezések új kerete: " + e.slotKcal().entrySet().stream()
                .sorted(Map.Entry.comparingByKey())
                .map(s -> SLOTS.getOrDefault(s.getKey(), s.getKey()) + " " + HuText.grouped(s.getValue()) + " kcal")
                .collect(Collectors.joining(", "));
            case AdjustmentPayload.CalendarTodo c -> "naptári teendő" + (c.toStart() == null ? ""
                : ", új időpont " + HuText.day(ownerClock.dayOf(c.toStart())) + " " + ownerClock.timeOf(c.toStart()));
        };
    }
}
