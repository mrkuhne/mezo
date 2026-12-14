package io.mrkuhne.mezo.feature.meal.service;

import io.mrkuhne.mezo.feature.biometrics.checkin.config.OwnerZoneProperties;
import io.mrkuhne.mezo.feature.meal.entity.MealEntity;
import io.mrkuhne.mezo.feature.meal.entity.MealItemEntity;
import io.mrkuhne.mezo.feature.meal.entity.MealProvenanceJson;
import io.mrkuhne.mezo.feature.meal.repository.MealItemRepository;
import io.mrkuhne.mezo.feature.meal.repository.MealRepository;
import jakarta.persistence.EntityManager;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Corrects one detail of a logged meal and takes that (or a deletion) back exactly (mezo-r36n9.417). Unlike
 * {@link MealService#update} the lines keep their frozen facts: „három tojás volt, nem kettő" changes one amount, and
 * never re-reads the pantry or the recipe behind the others.
 */
@Service
@RequiredArgsConstructor
public class MealCorrectionService {

    private final MealRepository meals;
    private final MealItemRepository items;
    private final MealService mealService;
    private final OwnerZoneProperties ownerZone;
    private final ApplicationEventPublisher events;
    private final EntityManager entityManager;

    /** A meal's line; {@code kcal} is what it adds at this amount. */
    public record Line(UUID id, String name, BigDecimal amount, String unit, double kcal) {
    }

    /** What can be corrected. {@code lines} are the meal's own, in order. */
    public record Content(UUID id, String slot, String title, LocalDate date, Instant at, boolean photo, List<Line> lines,
                          MealProvenanceJson provenance) {

        /** What the meal says, without line ids: an edit in the app rewrites those and changes what stands here. */
        public String fingerprint() {
            return slot + "|" + title + "|" + date + "|" + at.truncatedTo(ChronoUnit.MINUTES) + "|" + lines.stream()
                .map(l -> l.name() + " " + l.amount().stripTrailingZeros().toPlainString() + " " + l.unit() + " " + Math.round(l.kcal()))
                .collect(Collectors.joining(";"));
        }

        public double kcal() {
            return lines.stream().mapToDouble(Line::kcal).sum();
        }
    }

    @Transactional(readOnly = true)
    public Optional<Content> find(UUID owner, UUID id) {
        return meals.findByIdAndCreatedByAndDeletedFalse(id, owner).map(MealCorrectionService::content);
    }

    @Transactional(readOnly = true)
    public List<Content> onDay(UUID owner, LocalDate date) {
        return meals.findWithItemsByCreatedByAndMealDateAndDeletedFalseOrderByLoggedAtAsc(owner, date).stream()
            .map(MealCorrectionService::content).toList();
    }

    private static Content content(MealEntity m) {
        return new Content(m.getId(), m.getSlot(), m.getTitle(), m.getMealDate(), m.getLoggedAt(), m.getPhotoId() != null,
            m.getItems().stream().map(i -> new Line(i.getId(), i.getSnapshotName(), i.getAmount(), i.getUnit(), kcal(i))).toList(),
            m.getProvenance());
    }

    private static double kcal(MealItemEntity i) {
        double per = i.getSnapshotPer() == null || i.getSnapshotPer().signum() == 0 ? 1 : i.getSnapshotPer().doubleValue();
        return i.getSnapshotKcal() == null ? 0 : i.getSnapshotKcal().doubleValue() * i.getAmount().doubleValue() / per;
    }

    /** Writes slot, title, moment and the kept lines' amounts; a line missing from {@code wanted} is taken off. */
    @Transactional
    public void apply(UUID owner, Content wanted) {
        MealEntity meal = meals.findByIdAndCreatedByAndDeletedFalse(wanted.id(), owner).orElseThrow();
        MealCoachProseCarry.Snapshot before = MealCoachProseCarry.before(meal);
        Map<UUID, Line> keep = wanted.lines().stream().collect(Collectors.toMap(Line::id, Function.identity()));
        for (MealItemEntity item : new ArrayList<>(meal.getItems())) {
            Line line = keep.get(item.getId());
            if (line == null) {
                meal.getItems().remove(item); // orphanRemoval soft-deletes it
            } else if (item.getAmount().compareTo(line.amount()) != 0) {
                item.setAmount(line.amount());
            }
        }
        meal.setSlot(wanted.slot());
        meal.setTitle(wanted.title());
        meal.setLoggedAt(wanted.at());
        meal.setMealDate(wanted.date());
        meal.setProvenance(wanted.provenance());
        mealService.applyScore(owner, meal, wanted.at().atZone(ownerZone.zoneId()).toOffsetDateTime());
        before.restoreIfImmaterial(meal); // a time/title-only correction keeps the coach's tip (mezo-r36n9.486)
        meals.saveAndFlush(meal);
        events.publishEvent(new MealSavedEvent(owner, meal.getId()));
    }

    /** Back to {@code before}, whatever lines the meal has now. The caller has checked that it is still his to take back. */
    @Transactional
    public void putBack(UUID owner, Content before) {
        meals.findByIdAndCreatedByAndDeletedFalse(before.id(), owner).ifPresent(m -> {
            entityManager.flush();
            entityManager.detach(m); // the lines change underneath it
            items.keepOnly(before.id(), before.lines().stream().map(Line::id).toList());
            apply(owner, before);
        });
    }

    /** Takes {@link MealService#delete} back with exactly these lines. The deleted photo stays deleted. */
    @Transactional
    public void restore(UUID owner, UUID id, List<UUID> lines) {
        if (meals.restore(id, owner) == 1) {
            if (!lines.isEmpty()) {
                items.keepOnly(id, lines);
            }
            events.publishEvent(new MealSavedEvent(owner, id));
        }
    }
}
