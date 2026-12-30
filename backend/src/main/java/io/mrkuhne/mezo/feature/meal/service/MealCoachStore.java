package io.mrkuhne.mezo.feature.meal.service;

import io.mrkuhne.mezo.api.dto.Macros;
import io.mrkuhne.mezo.api.dto.Nutrients;
import io.mrkuhne.mezo.feature.meal.entity.MealEntity;
import io.mrkuhne.mezo.feature.meal.entity.MealItemEntity;
import io.mrkuhne.mezo.feature.meal.mapper.MealMapper;
import io.mrkuhne.mezo.feature.meal.repository.MealRepository;
import io.mrkuhne.mezo.feature.nutrition.entity.MealBreakdownJson;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The transactional half of the meal coach (mezo-mr4n): reads a day fully inside ONE short
 * read-only transaction and writes prose back in another. It exists as its own bean on purpose —
 * {@link MealCoachService} must call the LLM with NO transaction open (a batch would otherwise pin
 * a pooled connection for the whole roundtrip), and a {@code @Transactional} method called from
 * within the same class would bypass the proxy and silently run without one.
 *
 * <p>Reads return detached {@link LoadedMeal} records, not entities: the meal's LAZY items are
 * summed while the session is still open, so nothing can lazy-initialize outside it.
 */
@Service
@RequiredArgsConstructor
class MealCoachStore {

    /** One day-meal, fully materialized: its envelope plus its own macro totals. {@code plate} is the
     *  {@link MealCoachProseCarry#materialKey}: what was eaten, without its time and title. */
    record LoadedMeal(UUID id, String title, String slot, Instant loggedAt,
                      MealBreakdownJson breakdown,
                      BigDecimal kcal, BigDecimal p, BigDecimal c, BigDecimal f,
                      List<ItemLine> items, String plate) {
    }

    /**
     * One logged line as the coach reads it — the glucose tips (owner, 2026-09-26) must name the
     * plate's OWN items („a mézből feleannyi"), so the prompt needs them. {@code sugarG} and
     * {@code fiberG} are null when the source had no data — "no data" is not "0 g".
     */
    record ItemLine(String name, BigDecimal amount, String unit, BigDecimal c, BigDecimal sugarG,
                    BigDecimal fiberG, BigDecimal p, BigDecimal f, BigDecimal kcal,
                    BigDecimal saturatedFatG, Integer nova, String source) {

        /** The carbs-only shape (tests, older call sites) — the rest prints as "nincs adat". */
        ItemLine(String name, BigDecimal amount, String unit, BigDecimal c, BigDecimal sugarG,
                 BigDecimal fiberG, BigDecimal p) {
            this(name, amount, unit, c, sugarG, fiberG, p, null, null, null, null, null);
        }
    }

    private final MealRepository mealRepository;
    private final MealMapper mapper;

    /** The day's meals in log order, items already summed. */
    @Transactional(readOnly = true)
    List<LoadedMeal> loadDay(UUID userId, LocalDate date) {
        return mealRepository
            .findByCreatedByAndMealDateAndDeletedFalseOrderByLoggedAtAsc(userId, date).stream()
            .map(this::toLoaded)
            .toList();
    }

    /** The owned meal's date — the day a single-meal open belongs to (404 when foreign/missing). */
    @Transactional(readOnly = true)
    LocalDate dateOfOwnedMeal(UUID userId, UUID mealId) {
        return mealRepository.findByIdAndCreatedByAndDeletedFalse(mealId, userId)
            .map(MealEntity::getMealDate)
            .orElseThrow(() -> new SystemRuntimeErrorException(
                SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
    }

    /**
     * Writes prose into the meal's existing envelope — value, confidence, dimensions and tools are
     * copied verbatim, so a coach run can never move a number. Returns the updated meal, or empty
     * when it vanished, has no envelope to enrich, or is no longer the {@code plate} the coach saw
     * (mezo-r36n9.585: a verdict about the old plate must not land on the corrected one).
     */
    @Transactional
    Optional<LoadedMeal> writeProse(UUID userId, UUID mealId, String plate, String summary, String tagline,
        List<MealBreakdownJson.ImproveRow> improve, Map<String, String> dimensionNotes,
        List<MealBreakdownJson.GlucoseTip> glucose) {
        return mealRepository.findByIdAndCreatedByAndDeletedFalse(mealId, userId)
            .filter(meal -> meal.getBreakdown() != null)
            .filter(meal -> plate.equals(MealCoachProseCarry.materialKey(meal)))
            .map(meal -> {
                MealBreakdownJson det = meal.getBreakdown();
                meal.setBreakdown(new MealBreakdownJson(det.value(), det.confidence(), summary,
                    tagline, mergeDimensionNotes(det.dimensions(), dimensionNotes), improve,
                    det.tools(), det.formulaVersion(), glucose));
                return this.toLoaded(mealRepository.saveAndFlush(meal));
            });
    }

    /**
     * Writes each note into the dimension carrying its id; ids the envelope doesn't have are
     * dropped silently. Every other field of the dimension is copied verbatim (mirrors {@link
     * #writeProse}'s "coach never moves a number" contract). A weight-0 ("Nincs adat", degraded)
     * dimension NEVER gets a note, even if the LLM disobeys the prompt rule and sends one — the
     * prompt asks nicely, this is the enforcement, since an untrusted LLM answer cannot be trusted
     * to honor a prose-only instruction.
     */
    static List<MealBreakdownJson.Dimension> mergeDimensionNotes(
        List<MealBreakdownJson.Dimension> dimensions, Map<String, String> notes) {
        if (dimensions == null) {
            return dimensions;
        }
        return dimensions.stream()
            .map(d -> notes != null && notes.containsKey(d.id()) && !isDegraded(d)
                ? withNote(d, notes.get(d.id())) : d)
            .toList();
    }

    private static boolean isDegraded(MealBreakdownJson.Dimension d) {
        return d.weight() == null || d.weight().signum() == 0;
    }

    private static MealBreakdownJson.Dimension withNote(MealBreakdownJson.Dimension d, String note) {
        return new MealBreakdownJson.Dimension(d.id(), d.label(), d.weight(), d.score(), d.coverage(), d.detail(),
            d.macro(), d.micros(), d.nova(), d.context(), d.timing(), note);
    }

    /**
     * A nap egy étkezése, a tételek KANONIKUS képlettel összegezve
     * ({@link MealMapper#contribution}: {@code factor = amount / snapshotPer}). Korábban a nyers
     * {@code snapshotKcal} összeg ment, ami minden {@code amount != snapshotPer} tételnél tévedett
     * — egy per-100 g soron logolt 250 g a 100 g-os értéket adta (mezo-jcpt.19 S2b).
     */
    private LoadedMeal toLoaded(MealEntity meal) {
        BigDecimal kcal = BigDecimal.ZERO;
        BigDecimal p = BigDecimal.ZERO;
        BigDecimal c = BigDecimal.ZERO;
        BigDecimal f = BigDecimal.ZERO;
        List<ItemLine> items = new java.util.ArrayList<>();
        for (MealItemEntity item : meal.getItems()) {
            Macros x = mapper.contribution(item);
            kcal = kcal.add(x.getKcal());
            p = p.add(x.getP());
            c = c.add(x.getC());
            f = f.add(x.getF());
            Nutrients n = mapper.nutrients(item);
            items.add(new ItemLine(item.getSnapshotName(), item.getAmount(), item.getUnit(), x.getC(),
                n.getSugarG(), n.getFiberG(), x.getP(), x.getF(), x.getKcal(), n.getSaturatedFatG(),
                item.getSnapshotNova() == null ? null : item.getSnapshotNova().intValue(), item.getSource()));
        }
        return new LoadedMeal(meal.getId(), meal.getTitle(), meal.getSlot(), meal.getLoggedAt(),
            meal.getBreakdown(), kcal, p, c, f, List.copyOf(items), MealCoachProseCarry.materialKey(meal));
    }
}
