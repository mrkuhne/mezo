package io.mrkuhne.mezo.feature.meal.service;

import io.mrkuhne.mezo.api.dto.FuelDayResponse;
import io.mrkuhne.mezo.api.dto.MealIngredientOverrideRequest;
import io.mrkuhne.mezo.api.dto.MealItemRequest;
import io.mrkuhne.mezo.api.dto.MealProvenance;
import io.mrkuhne.mezo.api.dto.MealRequest;
import io.mrkuhne.mezo.api.dto.MealResponse;
import io.mrkuhne.mezo.api.dto.Nutrients;
import io.mrkuhne.mezo.api.dto.RecipeLogResponse;
import io.mrkuhne.mezo.api.dto.RecipeMacros;
import io.mrkuhne.mezo.feature.biometrics.checkin.config.OwnerZoneProperties;
import io.mrkuhne.mezo.feature.meal.entity.MealEntity;
import io.mrkuhne.mezo.feature.meal.entity.MealItemEntity;
import io.mrkuhne.mezo.feature.meal.entity.MealItemRecipeOverrideJson;
import io.mrkuhne.mezo.feature.meal.entity.MealProvenanceJson;
import io.mrkuhne.mezo.feature.meal.mapper.MealMapper;
import io.mrkuhne.mezo.feature.meal.repository.MealItemRepository;
import io.mrkuhne.mezo.feature.meal.repository.MealRepository;
import io.mrkuhne.mezo.feature.nutrition.entity.MealBreakdownJson;
import io.mrkuhne.mezo.feature.nutrition.service.DailyTargets;
import io.mrkuhne.mezo.feature.nutrition.service.DayContext;
import io.mrkuhne.mezo.feature.nutrition.service.MealRole;
import io.mrkuhne.mezo.feature.nutrition.service.dayplan.SlotKey;
import io.mrkuhne.mezo.feature.nutrition.service.MealScoringService;
import io.mrkuhne.mezo.feature.nutrition.service.MealScoringService.ScoredLine;
import io.mrkuhne.mezo.feature.nutrition.service.MealWindow;
import io.mrkuhne.mezo.feature.pantry.entity.PantryCatalogEntity;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.feature.pantry.repository.PantryItemRepository;
import io.mrkuhne.mezo.feature.recipe.entity.RecipeEntity;
import io.mrkuhne.mezo.feature.recipe.entity.RecipeIngredientEntity;
import io.mrkuhne.mezo.feature.recipe.mapper.RecipeMapper;
import io.mrkuhne.mezo.feature.recipe.repository.RecipeRepository;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import io.mrkuhne.mezo.techcore.time.CapturedAtWindow;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.Clock;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Owner-scoped meal logging over the {@code meal} → {@code meal_item} aggregate (mirrors
 * {@link io.mrkuhne.mezo.feature.recipe.service.RecipeService}). A logged item is POLYMORPHIC:
 * it references a recipe OR a pantry item ({@code source} discriminator + exactly-one-of arm).
 * Each item captures a per-basis macro snapshot at write time so the line stays renderable after
 * the source is soft-deleted, identical in rationale to {@code recipe_ingredient}.
 *
 * <p>Contribution formula (identical to the recipe mapper + the FE mock):
 * {@code factor = amount / snapshotPer}; {@code contribution.X = round(snapshot.X × factor)}
 * whole-number HALF_UP; {@code meal.macros = Σ line contributions}.
 *
 * <p>{@code score} + {@code breakdown} (the meal score envelope) are computed at write by the
 * deterministic {@link MealScoringService} (mezo-yta) — pre-scoring rows stay NULL (FE sparkle).
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class MealService {

    private final MealRepository repository;
    private final MealItemRepository mealItemRepository;
    private final io.mrkuhne.mezo.common.image.ImageStore imageStore;
    private final RecipeRepository recipeRepository;
    private final PantryItemRepository pantryItemRepository;
    private final RecipeMapper recipeMapper; // reused for the recipe whole-macro rollup
    private final MealMapper mapper;
    private final FuelDayService fuelDayService;
    private final MealScoringService scoringService;
    private final io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService workoutWindowQueryService;
    private final io.mrkuhne.mezo.feature.nutrition.config.MealScoringProperties scoringProperties;
    /** Fires {@link MealSavedEvent} so the coach can narrate the meal right away (owner, 2026-09-26). */
    private final org.springframework.context.ApplicationEventPublisher events;
    /** Boop B4: the owner zone dates the {@code capturedAt} window; "now" is the application Clock when one is defined (tests). */
    private final OwnerZoneProperties ownerZone;
    private final ObjectProvider<Clock> clock;
    private final FoodAliasService foodAliasService;

    @Transactional
    public MealResponse create(UUID userId, MealRequest req) {
        if (req.getClientRef() != null) {
            return createIdempotent(userId, req, req.getClientRef());
        }
        MealEntity meal = new MealEntity();
        meal.setCreatedBy(userId); // server-side ownership — never from the client
        OffsetDateTime loggedAt = applyHeader(meal, req);
        meal.setProvenance(toProvenance(req.getProvenance())); // AI confirm path; NULL for manual rows
        rebuildItems(userId, meal, req.getItems());
        learnAliases(userId, req.getItems());
        applyScore(userId, meal, loggedAt);
        MealResponse saved = mapper.toResponse(repository.save(meal)); // cascade=ALL persists the items
        events.publishEvent(new MealSavedEvent(userId, saved.getId()));
        return saved;
    }

    /**
     * Boop retry path (B4, same shape as B3's journal create): the meal for a repeated {@code clientRef} is
     * returned untouched, never duplicated, and only the call that really created it fills the items, scores
     * and publishes the saved event. The header is claimed with {@code INSERT … ON CONFLICT DO NOTHING}, so a
     * concurrent request with the same ref waits on the index until this transaction commits (header AND
     * items together), then reads the finished meal - no unique violation, no half-built row visible.
     */
    private MealResponse createIdempotent(UUID userId, MealRequest req, UUID ref) {
        var existing = repository.findByCreatedByAndClientRefAndDeletedFalse(userId, ref);
        if (existing.isPresent()) {
            return mapper.toResponse(existing.get());
        }
        OffsetDateTime moment = momentOf(req);
        int created = repository.insertIfClientRefAbsent(userId, moment.toInstant(), moment.toLocalDate(),
            req.getSlot(), req.getTitle(), ref);
        MealEntity meal = repository.findByCreatedByAndClientRefAndDeletedFalse(userId, ref).orElseThrow();
        if (created == 0) {
            return mapper.toResponse(meal); // lost the race: the winner's committed meal
        }
        OffsetDateTime loggedAt = applyHeader(meal, req);
        meal.setProvenance(toProvenance(req.getProvenance()));
        rebuildItems(userId, meal, req.getItems());
        learnAliases(userId, req.getItems());
        applyScore(userId, meal, loggedAt);
        MealResponse saved = mapper.toResponse(repository.save(meal));
        events.publishEvent(new MealSavedEvent(userId, saved.getId()));
        return saved;
    }

    @Transactional
    public void update(UUID userId, UUID id, MealRequest req) {
        MealEntity meal = requireOwned(userId, id);
        MealCoachProseCarry.Snapshot before = MealCoachProseCarry.before(meal);
        OffsetDateTime loggedAt = applyHeader(meal, req);
        meal.setProvenance(toProvenance(req.getProvenance())); // re-captured like the snapshots
        rebuildItems(userId, meal, req.getItems()); // dirty-checked; flush on tx commit
        applyScore(userId, meal, loggedAt); // re-scored like the snapshots are re-captured
        before.restoreIfImmaterial(meal); // a time/title-only edit keeps the coach's tip (mezo-r36n9.486)
        events.publishEvent(new MealSavedEvent(userId, meal.getId()));
    }

    @Transactional
    public void delete(UUID userId, UUID id) {
        MealEntity meal = requireOwned(userId, id);
        // @SQLDelete soft-deletes the meal but does NOT cascade to @OneToMany children on a
        // soft-delete (UPDATE, not DELETE) — so bulk-soft-delete the items explicitly first.
        mealItemRepository.softDeleteByMealId(meal.getId());
        repository.delete(meal); // @SQLDelete -> is_deleted = true
        if (meal.getPhotoId() != null) {
            imageStore.delete(userId, meal.getPhotoId()); // the photo's bytes go with the meal (Boop B4)
        }
        events.publishEvent(new MealDeletedEvent(userId, meal.getMealDate()));
    }

    /**
     * Újrapontoz egy MÁR PERZISZTÁLT étkezést ugyanazon a write-path-on, amit a {@link #create} és
     * az {@link #update} használ (mezo-jcpt.2 backfill) — így a súly-renormalizálás és a makró
     * kcal-szignifikancia szabálya pontosan EGY helyen él, és nem duplikálódik SQL-be.
     *
     * <p>A timing-kontextushoz kellő LOKÁLIS falóra-idő NINCS a soron fagyasztva (csak egy UTC
     * {@code Instant} van), ezért a ház konvenciójával vezetjük le ugyanerre az oszlopra:
     * {@code ZoneId.systemDefault()} — ahogy a {@code MealCoachService} is teszi. Ez egyben
     * MEGGYÓGYÍTJA a mezo-g8qm sorokat: azoknál a tárolt {@code Instant} helyes UTC volt, csak az
     * írás-idejű falióra-idő csúszott el, így a helyes instantból levezetett helyi idő most a
     * helyes {@code MealRole}-t adja (az issue jegyzete szerint ezek addig csak újralogolással
     * gyógyultak volna). A konvenció korlátja a SZERVER zónája, nem a felhasználóé — amíg a kettő
     * egyezik, pontos.
     *
     * <p>A blast radius mezo-jcpt.19 óta nagyobb: a levezetett helyi idő nemcsak a {@code timingSub}-ot
     * és a szerepet befolyásolja, hanem a context dimenzió NEVEZŐJÉT is ({@code windowPassed} egy
     * slot ablakát a helyi órához méri) — egy zóna-eltérés így már nem csak eltolja az elvárt keretet,
     * hanem MEGVÁLTOZTATHATJA, hogy egy slot lejártnak számít-e. Legrosszabb eset: egy 23:00-kor
     * lokálisan logolt snacket 21:00-nak olvasva a vacsora ablaka még nem járt le, a nevező 0.40 lesz
     * 0.10 helyett — 4×-es kilengés az elvárt keretben, ami PERZISZTENSEN beleíródik az envelope-ba.
     *
     * <p>Az envelope ÜRES próza-fészkekkel íródik újra, betartva a coach-invariánst: egy elavult
     * verdikt nem élheti túl a számokat, amiket magyarázott ({@code MealCoachService} javadoc). A
     * coach a következő score-sheet-nyitáskor újragenerálja.
     *
     * @return {@code true}, ha újrapontozott; {@code false}, ha az étkezés eltűnt vagy sosem volt
     *     envelope-ja (pre-scoring sor — annak a backfillhez semmi köze).
     */
    @Transactional
    public boolean rescore(UUID mealId) {
        MealEntity meal = repository.findById(mealId).orElse(null);
        if (meal == null || meal.getBreakdown() == null) {
            return false;
        }
        BigDecimal before = meal.getScore();
        OffsetDateTime loggedAt = meal.getLoggedAt().atZone(ZoneId.systemDefault()).toOffsetDateTime();
        // The backfill runs with no request behind it: bind the meal's owner so the envelope's
        // sentences are written in the owner's language, not in the default one.
        LlmActorContext.runAs(meal.getCreatedBy(), () -> applyScore(meal.getCreatedBy(), meal, loggedAt));
        repository.saveAndFlush(meal);
        log.debug("Re-scored meal {} ({}): {} -> {}", mealId, meal.getMealDate(), before, meal.getScore());
        return true;
    }

    /** One live meal of the owner (the chat card's undo compares before it deletes, mezo-r36n9.407). */
    @Transactional(readOnly = true)
    public Optional<MealResponse> find(UUID userId, UUID id) {
        return repository.findByIdAndCreatedByAndDeletedFalse(id, userId).map(mapper::toResponse);
    }

    /** Thin delegation so the controller depends on {@code MealService} only (cf. recipe slice). */
    public FuelDayResponse getDay(UUID userId, LocalDate date) {
        return fuelDayService.getDay(userId, date);
    }

    /**
     * Cross-feature read for {@code GET /api/recipe/{id}/logs}: the recipe's logged meal-items,
     * newest meal first, each projected to its per-line contribution (snapshot × amount/snapshotPer,
     * whole-number HALF_UP — the same formula as the meal/recipe mapper).
     */
    // Annotated by exception: walks item.getMeal() (LAZY) with open-in-view false (spring_patterns.md).
    @Transactional(readOnly = true)
    public List<RecipeLogResponse> recipeLogs(UUID userId, UUID recipeId) {
        // One row per MEAL (mezo-r36n9.181): a recipe logged ingredient by ingredient is several
        // marker lines in one meal, and they read as one log of the recipe, their contributions summed.
        Map<UUID, List<MealItemEntity>> byMeal = new LinkedHashMap<>();
        for (MealItemEntity item : mealItemRepository
            .findByRecipeIdAndCreatedByAndDeletedFalseOrderByMeal_LoggedAtDesc(recipeId, userId)) {
            byMeal.computeIfAbsent(item.getMeal().getId(), k -> new ArrayList<>()).add(item);
        }
        return byMeal.values().stream()
            .map(items -> {
                MealEntity meal = items.get(0).getMeal();
                BigDecimal kcal = BigDecimal.ZERO, p = BigDecimal.ZERO, c = BigDecimal.ZERO, f = BigDecimal.ZERO;
                for (MealItemEntity item : items) {
                    BigDecimal per = item.getSnapshotPer() == null || item.getSnapshotPer().signum() == 0
                        ? BigDecimal.ONE : item.getSnapshotPer();
                    BigDecimal factor = item.getAmount().divide(per, 6, RoundingMode.HALF_UP);
                    kcal = kcal.add(orDefault(item.getSnapshotKcal(), BigDecimal.ZERO).multiply(factor));
                    p = p.add(orDefault(item.getSnapshotProteinG(), BigDecimal.ZERO).multiply(factor));
                    c = c.add(orDefault(item.getSnapshotCarbsG(), BigDecimal.ZERO).multiply(factor));
                    f = f.add(orDefault(item.getSnapshotFatG(), BigDecimal.ZERO).multiply(factor));
                }
                return RecipeLogResponse.builder()
                    .mealId(meal.getId())
                    .slot(meal.getSlot())
                    .score(meal.getScore()) // null for pre-scoring rows (FE sparkle)
                    .loggedAt(meal.getLoggedAt().atOffset(ZoneOffset.UTC))
                    .kcal(scaled(kcal, BigDecimal.ONE))
                    .p(scaled(p, BigDecimal.ONE))
                    .c(scaled(c, BigDecimal.ONE))
                    .f(scaled(f, BigDecimal.ONE))
                    .build();
            })
            .toList();
    }


    /** Per-line contribution scalar: snapshot × factor, whole-number HALF_UP (cf. RecipeMapper). */
    private static BigDecimal scaled(BigDecimal base, BigDecimal factor) {
        BigDecimal v = base == null ? BigDecimal.ZERO : base;
        return v.multiply(factor).setScale(0, RoundingMode.HALF_UP);
    }

    /**
     * The moment a NEW meal is filed at: Boop's {@code capturedAt} (window-checked in the OWNER zone, its own
     * offset dates the meal) wins over {@code loggedAt}, which wins over now. "Now" is read in the owner zone
     * ({@code mezo.wearable.zone}) off the application clock, never as a UTC date: between the owner's midnight
     * and UTC's the two calendars disagree, and a UTC "today" files the meal on yesterday (mezo-wui0z).
     */
    private OffsetDateTime momentOf(MealRequest req) {
        Clock now = clock.getIfAvailable(Clock::systemUTC);
        if (req.getCapturedAt() != null) {
            return CapturedAtWindow.require(req.getCapturedAt(), ownerZone.zoneId(), now);
        }
        return req.getLoggedAt() == null ? OffsetDateTime.now(now.withZone(ownerZone.zoneId())) : req.getLoggedAt();
    }

    /**
     * Header fields, with the server-side date write-path: {@code meal_date} is always the date part of the
     * meal's moment ({@link #momentOf}), in that moment's own offset.
     *
     * <p>A request without a timestamp on a meal that already has one (an update, or the second pass of
     * {@link #createIdempotent}) keeps the stored moment AND the stored day: an edit says what was eaten, not
     * when, so it must not re-stamp the meal to the time of the edit (mezo-wui0z) - the same rule as the plan
     * window below.
     *
     * @return the offset-bearing moment - its LOCAL wall-clock time feeds the scoring context (timing fit),
     *     which the stored UTC {@code Instant} alone could not reproduce. A kept moment is read in the owner zone.
     */
    private OffsetDateTime applyHeader(MealEntity meal, MealRequest req) {
        OffsetDateTime loggedAt;
        if (req.getCapturedAt() == null && req.getLoggedAt() == null && meal.getLoggedAt() != null) {
            loggedAt = meal.getLoggedAt().atZone(ownerZone.zoneId()).toOffsetDateTime();
        } else {
            loggedAt = momentOf(req);
            meal.setLoggedAt(loggedAt.toInstant());
            meal.setMealDate(loggedAt.toLocalDate());
        }
        meal.setSlot(req.getSlot());
        // mezo-6g52f: a tervező-ablak csak akkor íródik, ha a kérés hozza — frissítéskor a hiánya
        // megtartja a tárolt ablakot (a szerkesztő nem ismeri az eredeti ablakot).
        if (req.getWindow() != null) {
            meal.setWindowFrom(LocalTime.parse(req.getWindow().getFrom()));
            meal.setWindowTo(LocalTime.parse(req.getWindow().getTo()));
        }
        meal.setTitle(req.getTitle());
        return loggedAt;
    }

    /**
     * Deterministic score at write (mezo-yta, ADR 0006): builds the scorer's lines via
     * {@link #scoringLines} — contribution via the SAME amount/snapshotPer formula as the mapper,
     * nutrition-quality facts from the frozen snapshot (mezo-m6uv), scaled by that same factor —
     * and sets {@code score} + {@code breakdown} atomically. There is now exactly ONE route to
     * those four numbers: the write-time freeze. NOVA is likewise frozen; only {@code category}
     * (plant diversity) is still read live off the pantry row.
     *
     * <p>Since mezo-tm3sb a {@code source='recipe'} item is NOT one line: it expands into one line
     * per ingredient, so the quality dimensions judge what was actually eaten. See
     * {@link #scoringLines}.
     *
     * <p>The rubric's macro targets are the goal-aware {@link DailyTargets} (mezo-3g5w): the
     * active goal's prescribed day when one covers {@code meal.mealDate}, else the config
     * fallback — the SAME resolution the FuelDay MacroHero reads, so the score and the hero never
     * judge the day against different numbers.
     *
     * <p>A context dimenzió a nap addigi állapotát is megkapja (mezo-jcpt.19): a napi keret
     * maradékához mér, nem a statikus slot-arányhoz. A saját sor id alapján ki van zárva, mert ez
     * a metódus update-kor és re-score-kor is fut, amikor az étkezés már a napban van.
     */
    void applyScore(UUID userId, MealEntity meal, OffsetDateTime loggedAt) {
        // A drink is not judged (Boop, mezo-r36n9.160): it counts in the day, never in the meal score.
        if (SlotKey.DRINK.wire().equals(meal.getSlot())) {
            meal.setScore(null);
            meal.setBreakdown(null);
            return;
        }
        List<ScoredLine> lines = scoringLines(userId, meal);
        List<MealScoringService.WorkoutWindow> windows = workoutWindowQueryService
            .windowsFor(userId, meal.getMealDate()).stream()
            .map(w -> new MealScoringService.WorkoutWindow(w.start(), w.end(), w.done()))
            .toList();
        MealRole role = MealScoringService.classifyRole(loggedAt.toLocalTime(), windows,
            scoringProperties.preLeadMin(), scoringProperties.postTrailMin());
        DailyTargets base = fuelDayService.dailyTargets(userId, meal.getMealDate());
        DayContext day = fuelDayService.dayContext(userId, meal.getMealDate(),
            loggedAt.toInstant(), meal.getId());
        MealWindow window = meal.getWindowFrom() == null ? null
            : new MealWindow(meal.getWindowFrom(), meal.getWindowTo());
        MealBreakdownJson breakdown =
            scoringService.scoreMeal(meal.getSlot(), lines, loggedAt.toLocalTime(), role, base, day, window);
        meal.setBreakdown(breakdown);
        meal.setScore(breakdown.value());
    }

    /**
     * The scorer's input lines: one per item, EXCEPT a {@code source='recipe'} item, which expands
     * into one line per ingredient (mezo-tm3sb).
     *
     * <p>Why the expansion. A recipe item is a single composite row: the recipe's name, its
     * per-serving macro rollup, one {@code novaDominant} stamp and an {@code "adag"} basis that
     * carries no gram mass. Handed to the scorer that way, {@code nova} read 100% of one group for
     * EVERY recipe-logged meal, {@code plant_diversity} saw a null category and degraded, and
     * {@code energy_density} degraded for want of a mass — while the same recipe's own template
     * breakdown, built per ingredient by {@code RecipeService.fitLines}, got all three right.
     *
     * <p>The fallback to the composite row is not a nicety: a recipe deleted (or emptied) after the
     * log must still score the meal from its FROZEN snapshot rather than drop it to zero. The
     * macros the user sees are unaffected either way — {@code MealItemEntity} is not touched here,
     * so the frozen snapshot stays the single source of the meal's numbers; only the quality
     * dimensions gain the ingredient-level view.
     *
     * <p>Query shape: the recipes are resolved once each (Hibernate's first-level cache serves the
     * one {@code buildItem} already loaded on the write path) and the pantry rows behind ALL their
     * lines come back in ONE batch read, as {@code RecipeService} does — never a query per line.
     */
    /** The meal's scoring lines (recipe items expanded per ingredient) — the Kaja day engine's input (mezo-r36n9.288.8). */
    @Transactional(readOnly = true)
    public List<ScoredLine> scoringLinesOf(UUID userId, MealEntity meal) {
        return scoringLines(userId, meal);
    }

    private List<ScoredLine> scoringLines(UUID userId, MealEntity meal) {
        Map<UUID, RecipeEntity> recipes = recipesOf(userId, meal);
        Map<UUID, PantryItemEntity> pantryById = pantryForLinesOf(recipes.values());
        List<ScoredLine> lines = new ArrayList<>(meal.getItems().size());
        for (MealItemEntity item : meal.getItems()) {
            RecipeEntity recipe = "recipe".equals(item.getSource()) && item.getRecipeId() != null
                ? recipes.get(item.getRecipeId()) : null;
            if (recipe == null || recipe.getLines().isEmpty()) {
                lines.add(toScoredLine(userId, item)); // frozen-snapshot fallback
            } else {
                lines.addAll(MealCompositeLines.expandRecipeItem(
                    recipe, overridesOf(item), item.getAmount(), pantryById));
            }
        }
        return lines;
    }

    /** Owner-scoped, not-deleted recipes behind the meal's recipe items; a gone recipe is absent. */
    private Map<UUID, RecipeEntity> recipesOf(UUID userId, MealEntity meal) {
        Map<UUID, RecipeEntity> byId = new LinkedHashMap<>();
        for (MealItemEntity item : meal.getItems()) {
            if (!"recipe".equals(item.getSource()) || item.getRecipeId() == null
                || byId.containsKey(item.getRecipeId())) {
                continue;
            }
            recipeRepository.findByIdAndCreatedByAndDeletedFalse(item.getRecipeId(), userId)
                .ifPresent(r -> byId.put(r.getId(), r));
        }
        return byId;
    }

    /** ONE batch pantry read for the live NOVA + category of every expanded ingredient. */
    private Map<UUID, PantryItemEntity> pantryForLinesOf(Collection<RecipeEntity> recipes) {
        List<UUID> ids = recipes.stream()
            .flatMap(r -> r.getLines().stream().map(RecipeIngredientEntity::getPantryItemId))
            .filter(Objects::nonNull)
            .distinct()
            .toList();
        return ids.isEmpty() ? Map.of() : pantryItemRepository.findAllWithCatalogByIdIn(ids).stream()
            .collect(Collectors.toMap(PantryItemEntity::getId, Function.identity()));
    }

    /** The stored override envelope → {@code lineOrder → amount}; a NULL envelope means "as written". */
    private static Map<Integer, BigDecimal> overridesOf(MealItemEntity item) {
        List<MealItemRecipeOverrideJson> stored = item.getRecipeOverrides();
        if (stored == null || stored.isEmpty()) {
            return Map.of();
        }
        Map<Integer, BigDecimal> byOrder = new LinkedHashMap<>();
        for (MealItemRecipeOverrideJson o : stored) {
            if (o != null && o.lineOrder() != null && o.amount() != null) {
                byOrder.put(o.lineOrder(), o.amount());
            }
        }
        return byOrder;
    }

    private ScoredLine toScoredLine(UUID userId, MealItemEntity item) {
        BigDecimal per = item.getSnapshotPer() == null || item.getSnapshotPer().signum() == 0
            ? BigDecimal.ONE : item.getSnapshotPer();
        BigDecimal factor = item.getAmount().divide(per, 6, RoundingMode.HALF_UP);
        // Frozen facts (mezo-m6uv): the item's OWN snapshot, scaled by the same factor as the
        // macros. A pantry row that drifted after the log can no longer rewrite this meal's score.
        // Each fact travels as its own nullable value — the old single `hasFacts` OR-flag let a
        // fiber-only line claim coverage for saturated fat, which scored every such meal a perfect
        // 100 on Zsírminőség (mezo-1f7b).
        // `category` is a plant-diversity input, not a nutrition fact — it stays a live pantry read
        // (freezing it belongs with the NOVA sibling, mezo-4tzf). A recipe line is a composite:
        // honest null, exactly as before.
        String category = "pantry".equals(item.getSource())
            ? pantryCategory(userId, item.getPantryItemId()) : null;
        String amountLabel = item.getAmount().stripTrailingZeros().toPlainString() + item.getUnit();
        return new ScoredLine(
            item.getSnapshotName(), amountLabel,
            scaled(item.getSnapshotKcal(), factor), scaled(item.getSnapshotProteinG(), factor),
            scaled(item.getSnapshotCarbsG(), factor), scaled(item.getSnapshotFatG(), factor),
            item.getSnapshotNova(),
            scaleFact(item.getSnapshotFiberG(), factor), scaleFact(item.getSnapshotSugarG(), factor),
            scaleFact(item.getSnapshotSaltG(), factor),
            scaleFact(item.getSnapshotSaturatedFatG(), factor),
            category, gramAmount(item.getAmount(), item.getUnit()));
    }

    /** The live pantry category of a pantry-arm line (plant-diversity input); null when the row is gone. */
    private String pantryCategory(UUID userId, UUID pantryItemId) {
        return pantryItemRepository.findByIdAndCreatedByAndDeletedFalse(pantryItemId, userId)
            .map(p -> p.getCatalog().getCategory())
            .orElse(null);
    }

    /** Line amount in grams for mass units (ml≈g); null for discrete units (db etc.). */
    private static BigDecimal gramAmount(BigDecimal amount, String unit) {
        if (amount == null || unit == null) {
            return null;
        }
        return switch (unit.trim().toLowerCase()) {
            case "g", "ml" -> amount;
            case "kg", "l" -> amount.multiply(BigDecimal.valueOf(1000));
            default -> null;
        };
    }

    private static BigDecimal scaleFact(BigDecimal v, BigDecimal factor) {
        return v == null ? null : v.multiply(factor);
    }

    /** Full-replace the item collection from the request, in array order. */
    /** A draft line saved with the word he said teaches the alias (mezo-r36n9.303); estimate lines teach nothing. */
    private void learnAliases(UUID userId, List<MealItemRequest> items) {
        for (MealItemRequest it : items) {
            if (it.getSaidName() == null || it.getSaidName().isBlank()) {
                continue;
            }
            if ("pantry".equals(it.getSource()) && it.getPantryItemId() != null) {
                foodAliasService.learn(userId, it.getSaidName(), it.getPantryItemId(), null);
            } else if ("recipe".equals(it.getSource()) && it.getRecipeId() != null) {
                foodAliasService.learn(userId, it.getSaidName(), null, it.getRecipeId());
            }
        }
    }

    private void rebuildItems(UUID userId, MealEntity meal, List<MealItemRequest> itemReqs) {
        meal.getItems().clear(); // orphanRemoval deletes any previously attached items
        for (int i = 0; i < itemReqs.size(); i++) {
            meal.getItems().add(buildItem(userId, meal, itemReqs.get(i), i));
        }
    }

    /**
     * Branch by {@code source}: recipe-arm snapshots the recipe's per-serving macros (whole rollup
     * ÷ servings, basis "adag", per 1); pantry-arm snapshots the live PantryItem per-basis (exactly
     * like {@code recipe_ingredient}). Missing/foreign/deleted source -> 400 on "items".
     */
    private MealItemEntity buildItem(UUID userId, MealEntity meal, MealItemRequest req, int index) {
        MealItemEntity item = new MealItemEntity();
        item.setCreatedBy(userId); // owned child — server-side, never from the client
        item.setMeal(meal); // bidirectional back-ref REQUIRED (proven in mezo-lns)
        item.setLineOrder(index);
        item.setSource(req.getSource());
        item.setAmount(req.getAmount());
        item.setUnit(req.getUnit());

        // ingredientOverrides is a recipe-arm concept only — never silently ignored on another arm
        if (!"recipe".equals(req.getSource())
            && req.getIngredientOverrides() != null && !req.getIngredientOverrides().isEmpty()) {
            throw invalidItems();
        }

        if ("recipe".equals(req.getSource())) {
            RecipeEntity recipe = resolveRecipe(userId, req.getRecipeId());
            item.setRecipeId(recipe.getId());
            Map<Integer, BigDecimal> overrides = resolveOverrides(recipe, req);
            item.setRecipeOverrides(toOverrideEnvelope(recipe, overrides));
            // the frozen snapshot is computed from the OVERRIDDEN set; an empty map reproduces the
            // stored rollup exactly, so an un-overridden log stays bit-identical
            RecipeMacros whole = recipeMapper.rollupWithOverrides(recipe, overrides);
            BigDecimal servings = BigDecimal.valueOf(
                recipe.getServings() == null || recipe.getServings() < 1 ? 1 : recipe.getServings());
            item.setSnapshotName(recipe.getName());
            item.setSnapshotPer(BigDecimal.ONE);     // 1 adag basis
            item.setSnapshotBasisUnit("adag");
            item.setSnapshotKcal(perServing(whole.getKcal(), servings));
            item.setSnapshotProteinG(perServing(whole.getP(), servings));
            item.setSnapshotCarbsG(perServing(whole.getC(), servings));
            item.setSnapshotFatG(perServing(whole.getF(), servings));
            // The nutrient facts follow the SAME frozen-from-the-overridden-set rule as the macros
            // (mezo-m6uv): an empty override map reproduces the stored rollup exactly.
            Nutrients wholeNutrients = recipeMapper.rollupNutrientsWithOverrides(recipe, overrides);
            item.setSnapshotFiberG(perServingGram(wholeNutrients.getFiberG(), servings));
            item.setSnapshotSugarG(perServingGram(wholeNutrients.getSugarG(), servings));
            item.setSnapshotSaltG(perServingGram(wholeNutrients.getSaltG(), servings));
            item.setSnapshotSaturatedFatG(perServingGram(wholeNutrients.getSaturatedFatG(), servings));
            // Only a line dropped to 0 changes WHICH ingredients went in, so only then can the
            // dominant NOVA move. A non-zero amount change leaves the ingredient set — and with it
            // the recipe's frozen novaDominant — intact; recomputing there would swap a frozen value
            // for a live pantry read on an unrelated edit, and a since-deleted pantry row would
            // silently lower the meal's NOVA. Fully freezing this needs recipe_ingredient.snapshot_nova.
            boolean anyLineDropped = overrides.values().stream().anyMatch(a -> a.signum() == 0);
            item.setSnapshotNova(anyLineDropped
                ? dominantNova(recipe, overrides) : recipe.getNovaDominant());
        } else if ("pantry".equals(req.getSource())) {
            PantryItemEntity p = resolvePantry(userId, req.getPantryItemId());
            PantryCatalogEntity c = p.getCatalog();
            item.setPantryItemId(p.getId());
            // "Part of recipe" marker (mezo-r36n9.181): a recipe logged ingredient by ingredient sends
            // each ingredient as a pantry line carrying the recipe's id. The marker is a label, not a
            // source — a recipe deleted since (a usual meal re-logged weeks later) just drops it
            // instead of refusing the whole meal.
            if (req.getRecipeId() != null) {
                recipeRepository.findByIdAndCreatedByAndDeletedFalse(req.getRecipeId(), userId)
                    .ifPresent(r -> {
                        item.setRecipeId(r.getId());
                        item.setRecipeSnapshotName(r.getName());
                    });
            }
            item.setSnapshotName(c.getName());
            item.setSnapshotPer(orDefault(c.getServingAmount(), BigDecimal.ONE));
            item.setSnapshotBasisUnit(c.getServingUnit() == null ? "unit" : c.getServingUnit());
            item.setSnapshotKcal(orDefault(c.getKcal(), BigDecimal.ZERO));
            item.setSnapshotProteinG(orDefault(c.getProteinG(), BigDecimal.ZERO));
            item.setSnapshotCarbsG(orDefault(c.getCarbsG(), BigDecimal.ZERO));
            item.setSnapshotFatG(orDefault(c.getFatG(), BigDecimal.ZERO));
            item.setSnapshotFiberG(c.getFiberG());
            item.setSnapshotSugarG(c.getSugarG());
            item.setSnapshotSaltG(c.getSaltG());
            item.setSnapshotSaturatedFatG(c.getSaturatedFatG());
            item.setSnapshotNova(c.getNova());
        } else if ("estimate".equals(req.getSource())) {
            // AI/manual estimate arm: NO recipe/pantry FK — the request carries its own verbatim
            // per-basis snapshot (name + basis + full macro set), persisted as-is (no live source).
            if (req.getRecipeId() != null || req.getPantryItemId() != null) {
                throw invalidItems();
            }
            if (req.getName() == null || req.getName().isBlank()
                || req.getPer() == null || req.getPer().signum() <= 0
                || req.getBasisUnit() == null || req.getBasisUnit().isBlank()
                || req.getKcal() == null || req.getProteinG() == null
                || req.getCarbsG() == null || req.getFatG() == null) {
                throw invalidItems();
            }
            item.setSnapshotName(req.getName());
            item.setSnapshotPer(req.getPer());
            item.setSnapshotBasisUnit(req.getBasisUnit());
            item.setSnapshotKcal(req.getKcal());
            item.setSnapshotProteinG(req.getProteinG());
            item.setSnapshotCarbsG(req.getCarbsG());
            item.setSnapshotFatG(req.getFatG());
            // Nutrition-quality facts on the estimate arm (mezo-1f7b): nullable end-to-end, so an
            // AI estimate that could not name a value degrades the dimension instead of scoring a
            // fabricated 0 g. Before this the four columns could ONLY be filled by a pantry/recipe
            // line, which is why every AI-logged meal read as flawless on Zsírminőség.
            item.setSnapshotFiberG(req.getFiberG());
            item.setSnapshotSugarG(req.getSugarG());
            item.setSnapshotSaltG(req.getSaltG());
            item.setSnapshotSaturatedFatG(req.getSaturatedFatG());
            item.setSnapshotNova(req.getNova() == null ? null : req.getNova().shortValue());
        } else {
            throw invalidItems(); // unknown source — the contract pattern should have caught it
        }
        return item;
    }

    /** Owner-scoped, not-deleted recipe lookup; missing/foreign/deleted are indistinguishable 400s. */
    private RecipeEntity resolveRecipe(UUID userId, UUID recipeId) {
        if (recipeId == null) {
            throw invalidItems();
        }
        return recipeRepository.findByIdAndCreatedByAndDeletedFalse(recipeId, userId)
            .orElseThrow(this::invalidItems);
    }

    /**
     * Request overrides → {@code lineOrder → amount}, fully validated (mezo-ormb). {@code lineOrder}
     * is the key; {@code pantryItemId} is a CONSISTENCY CHECK — {@code recipe_ingredient} has no
     * unique {@code (recipe_id, pantry_item_id)}, so a recipe may list the same item twice, and a
     * reorder between the client's read and this write would otherwise land on the wrong line.
     * Every anomaly is a 400 on "items"; nothing is silently skipped.
     */
    private Map<Integer, BigDecimal> resolveOverrides(RecipeEntity recipe, MealItemRequest req) {
        List<MealIngredientOverrideRequest> reqs = req.getIngredientOverrides();
        if (reqs == null || reqs.isEmpty()) {
            return Map.of();
        }
        Map<Integer, RecipeIngredientEntity> byOrder = recipe.getLines().stream()
            .collect(Collectors.toMap(RecipeIngredientEntity::getLineOrder, Function.identity()));
        Map<Integer, BigDecimal> resolved = new LinkedHashMap<>();
        for (MealIngredientOverrideRequest o : reqs) {
            // a null ELEMENT slips past @Valid (the cascade validates non-null elements only) —
            // without this guard it would NPE into a 500 instead of the contract's 400
            if (o == null || o.getLineOrder() == null || o.getAmount() == null
                || o.getAmount().signum() < 0) {
                throw invalidItems();
            }
            RecipeIngredientEntity line = byOrder.get(o.getLineOrder());
            if (line == null || !line.getPantryItemId().equals(o.getPantryItemId())) {
                throw invalidItems(); // unknown line, or a different ingredient sits there now
            }
            if (resolved.put(o.getLineOrder(), o.getAmount()) != null) {
                throw invalidItems(); // the same line overridden twice
            }
        }
        return resolved;
    }

    /**
     * The persisted envelope: ONLY the changed lines, self-describing (snapshot name + unit +
     * the recipe's original amount) so the log renders without resolving the live recipe.
     * Empty → NULL, never {@code []}, so an un-overridden row keeps its exact current shape.
     */
    private static List<MealItemRecipeOverrideJson> toOverrideEnvelope(
            RecipeEntity recipe, Map<Integer, BigDecimal> overrides) {
        if (overrides.isEmpty()) {
            return null;
        }
        return recipe.getLines().stream()
            .filter(l -> overrides.containsKey(l.getLineOrder()))
            .map(l -> new MealItemRecipeOverrideJson(l.getLineOrder(), l.getPantryItemId(),
                l.getSnapshotName(), l.getUnit(), l.getAmount(), overrides.get(l.getLineOrder())))
            .toList();
    }

    /**
     * Dominant NOVA over the lines that ACTUALLY went in (effective amount &gt; 0), read from the live
     * pantry rows. The recipe's stored {@code novaDominant} would still claim a zeroed-out
     * highest-NOVA ingredient, freezing a NOVA the meal never contained.
     */
    private Short dominantNova(RecipeEntity recipe, Map<Integer, BigDecimal> overrides) {
        // ids come from the OWNED recipe's lines; @SQLRestriction filters soft-deleted rows
        List<UUID> ids = recipe.getLines().stream()
            .filter(l -> overrides.getOrDefault(l.getLineOrder(), l.getAmount()).signum() > 0)
            .map(RecipeIngredientEntity::getPantryItemId)
            .toList();
        if (ids.isEmpty()) {
            return null;
        }
        return pantryItemRepository.findAllWithCatalogByIdIn(ids).stream()
            .map(p -> p.getCatalog().getNova())
            .filter(Objects::nonNull)
            .max(Short::compareTo)
            .orElse(null);
    }

    /** Owner-scoped, not-deleted pantry-item lookup; missing/foreign/deleted are indistinguishable 400s. */
    private PantryItemEntity resolvePantry(UUID userId, UUID pantryItemId) {
        if (pantryItemId == null) {
            throw invalidItems();
        }
        return pantryItemRepository.findByIdAndCreatedByAndDeletedFalse(pantryItemId, userId)
            .orElseThrow(this::invalidItems);
    }

    /** Ownership gate: missing and foreign rows are indistinguishable (404). */
    private MealEntity requireOwned(UUID userId, UUID id) {
        return repository.findByIdAndCreatedByAndDeletedFalse(id, userId)
            .orElseThrow(() -> new SystemRuntimeErrorException(
                SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
    }

    private SystemRuntimeErrorException invalidItems() {
        return new SystemRuntimeErrorException(
            SystemMessage.field("VALIDATION_INVALID_VALUE", "items").build(), HttpStatus.BAD_REQUEST);
    }

    /** Request provenance dto → typed jsonb envelope; absent provenance stays NULL (manual/legacy row). */
    private static MealProvenanceJson toProvenance(MealProvenance dto) {
        if (dto == null) {
            return null;
        }
        return new MealProvenanceJson(dto.getOrigin(), dto.getModel(), dto.getConfidence(), dto.getRawText());
    }

    /**
     * per-serving snapshot = whole-recipe macro ÷ servings, kept at FULL PRECISION (scale 6, mirroring
     * the contribution {@code factor} scale). Rounding happens exactly once downstream at the
     * contribution boundary ({@link #scaled}) — rounding here too would double-round the recipe arm
     * (e.g. 297÷2=148.5→149, ×2→298 instead of the correct 297), diverging from the FE single-round
     * and the already-exact pantry arm (mezo-8xy). The {@code snapshot_kcal} column is bare numeric, so
     * the fractional value persists losslessly.
     */
    // Package-private so MealAiDraftService's recipe arm reuses the exact per-serving rollup (mezo-78rn).
    static BigDecimal perServing(BigDecimal whole, BigDecimal servings) {
        BigDecimal v = whole == null ? BigDecimal.ZERO : whole;
        return v.divide(servings, 6, RoundingMode.HALF_UP);
    }

    /**
     * Per-serving grams at THREE decimals — the nutrient sibling of {@link #perServing}. Three, not
     * one: the whole-recipe rollup this divides is already a per-line rounded sum
     * ({@code RecipeMapper.scaledGram}), so a second 1-decimal quantum here would compound the first
     * (a 20 g line of a 0.4 g/100 g source in a 2-serving recipe is truly 0.04 g/adag, which double
     * 1-decimal rounding inflates to 0.1 g — 2.5×, and it is salt, the number this feature exists to
     * show). Grams are stored and summed at three decimals; rounding to one decimal is a DISPLAY
     * concern the frontend formatter owns. Matches the migrations' {@code round(…, 3)} backfill.
     * Null stays null so a fact-less recipe does not turn into a fake 0 g (mezo-m6uv).
     */
    static BigDecimal perServingGram(BigDecimal whole, BigDecimal servings) {
        return whole == null ? null : whole.divide(servings, 3, RoundingMode.HALF_UP);
    }

    private static BigDecimal orDefault(BigDecimal value, BigDecimal fallback) {
        return value == null ? fallback : value;
    }
}
