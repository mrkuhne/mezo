package io.mrkuhne.mezo.feature.recipe.service;

import io.mrkuhne.mezo.api.dto.RecipeIngredientRequest;
import io.mrkuhne.mezo.api.dto.RecipeListResponse;
import io.mrkuhne.mezo.api.dto.RecipeRequest;
import io.mrkuhne.mezo.api.dto.RecipeResponse;
import io.mrkuhne.mezo.common.image.ImageStore;
import io.mrkuhne.mezo.feature.nutrition.service.MealScoringService;
import io.mrkuhne.mezo.feature.nutrition.service.MealScoringService.ScoredLine;
import io.mrkuhne.mezo.feature.pantry.entity.PantryCatalogEntity;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.feature.pantry.repository.PantryCatalogRepository;
import io.mrkuhne.mezo.feature.pantry.repository.PantryItemRepository;
import io.mrkuhne.mezo.feature.pantry.service.PantryCatalogService;
import io.mrkuhne.mezo.feature.recipe.entity.RecipeEntity;
import io.mrkuhne.mezo.feature.recipe.entity.RecipeIngredientEntity;
import io.mrkuhne.mezo.feature.recipe.mapper.RecipeMapper;
import io.mrkuhne.mezo.feature.recipe.repository.RecipeIngredientRepository;
import io.mrkuhne.mezo.feature.recipe.repository.RecipeRepository;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class RecipeService {

    private final RecipeRepository repository;
    private final PantryItemRepository pantryItemRepository;
    private final RecipeMapper mapper;
    private final RecipeIngredientRepository recipeIngredientRepository;
    private final MealScoringService scoringService;
    private final PantryCatalogRepository pantryCatalogRepository;
    private final PantryCatalogService pantryCatalogService;
    private final ImageStore images;

    @Transactional
    public RecipeResponse create(UUID userId, RecipeRequest req) {
        if (req.getClientRef() != null) {
            return createIdempotent(userId, req, req.getClientRef());
        }
        RecipeEntity recipe = new RecipeEntity();
        recipe.setCreatedBy(userId); // server-side ownership — never from the client
        mapper.applyScalars(recipe, req);
        rebuildLines(userId, recipe, req.getIngredients());
        RecipeEntity saved = repository.save(recipe); // cascade=ALL persists the lines
        return withFit(saved, mapper.toResponse(saved), pantryByIdFor(List.of(saved)));
    }

    /**
     * The retry path (mezo-dguzv, the meal create's shape): the recipe for a repeated {@code clientRef} is
     * returned as it is — never a second one, and never rewritten by the repeat — and only the call that
     * really created it fills the fields and the lines. The header is claimed with
     * {@code INSERT … ON CONFLICT DO NOTHING}, so a concurrent request with the same ref waits on the index
     * until this transaction commits (header AND lines together), then reads the finished recipe.
     */
    private RecipeResponse createIdempotent(UUID userId, RecipeRequest req, UUID ref) {
        var existing = repository.findByCreatedByAndClientRefAndDeletedFalse(userId, ref);
        if (existing.isPresent()) {
            return withFit(existing.get(), mapper.toResponse(existing.get()), pantryByIdFor(List.of(existing.get())));
        }
        int created = repository.insertIfClientRefAbsent(userId, req.getName(), req.getCategory(), ref);
        RecipeEntity recipe = repository.findByCreatedByAndClientRefAndDeletedFalse(userId, ref).orElseThrow();
        if (created == 1) {
            mapper.applyScalars(recipe, req);
            rebuildLines(userId, recipe, req.getIngredients());
            recipe = repository.saveAndFlush(recipe);
        }
        return withFit(recipe, mapper.toResponse(recipe), pantryByIdFor(List.of(recipe)));
    }

    // Reads stay annotated by exception: the mapper walks the recipe's LAZY lines and
    // open-in-view is false, so an open session is required (spring_patterns.md).
    @Transactional(readOnly = true)
    public RecipeResponse get(UUID userId, UUID id) {
        RecipeEntity recipe = requireOwned(userId, id);
        return withFit(recipe, mapper.toResponse(recipe), pantryByIdFor(List.of(recipe)));
    }

    @Transactional(readOnly = true)
    public RecipeListResponse list(UUID userId) {
        List<RecipeEntity> entities =
            repository.findByCreatedByAndDeletedFalseOrderByCreatedAtDesc(userId);
        Map<UUID, PantryItemEntity> pantryById = pantryByIdFor(entities); // ONE batch fetch
        List<RecipeResponse> recipes = entities.stream()
            .map(e -> withFit(e, mapper.toResponse(e), pantryById))
            .toList();
        return RecipeListResponse.builder().recipes(recipes).build();
    }

    /**
     * Deterministic mezo-fit at READ time (mezo-yta, spec §2 D5): computed fresh on every read so
     * ALL recipes light up retroactively and a pantry edit is reflected immediately — nothing is
     * persisted ({@code recipe.fit_score} stays reserved for the P8 calibrated fit). Per-serving
     * profile scored on macro+micro+NOVA (no logged time/slot → no context dimension).
     */
    private RecipeResponse withFit(RecipeEntity e, RecipeResponse resp,
                                   Map<UUID, PantryItemEntity> pantryById) {
        // Portion budget is keyed on the canonical breakfast|lunch|dinner|snack `category` (non-null,
        // contract-validated) — NOT the free-form nullable `slot` display label (mezo-7797).
        // The recipe's OWN stored role selects the rubric overlay (mezo-uavr): a pre/post-workout
        // template is judged as fuel, not penalized for being fast carbs.
        resp.getMezoFit().setScore(
            scoringService.recipeFit(e.getCategory(), fitLines(e, pantryById), e.getRole()));
        return resp;
    }

    /** One batch pantry fetch for the fit pass; ids come from OWNED recipes' lines.
     *  Package-private since mezo-bw3y: RecipeBreakdownService reuses the exact fit inputs. */
    Map<UUID, PantryItemEntity> pantryByIdFor(Collection<RecipeEntity> recipes) {
        List<UUID> ids = recipes.stream()
            .flatMap(r -> r.getLines().stream().map(RecipeIngredientEntity::getPantryItemId))
            .distinct()
            .toList();
        return ids.isEmpty() ? Map.of() : pantryItemRepository.findAllWithCatalogByIdIn(ids).stream()
            .collect(Collectors.toMap(PantryItemEntity::getId, Function.identity()));
    }

    /**
     * Per-serving {@link ScoredLine}s: macros AND the four nutrition-quality facts from the frozen
     * line snapshots (mezo-m6uv), both scaled by the SAME ÷ servings factor as the mapper's
     * contribution — a pantry row that drifted after the recipe was saved can no longer rewrite the
     * fit. NOVA + category stay LIVE pantry reads (freezing NOVA is the sibling mezo-4tzf).
     *
     * <p>Since the freeze the two degrade paths are SEPARATE, and neither fabricates a number:
     * a GONE pantry row now only lowers the coverage of the dimensions still fed live — {@code nova}
     * and {@code plant_diversity} — while the fact-driven {@code micro}/{@code who}/
     * {@code fat_quality} keep scoring off the line's own snapshot; conversely a line whose snapshot
     * carries none of the four facts lowers exactly those three and leaves NOVA alone. Since
     * mezo-1f7b each of those three reads its OWN fact for coverage, so a fiber-only line degrades
     * {@code who}/{@code fat_quality} rather than silently claiming to cover them. Package-private since mezo-bw3y: RecipeBreakdownService scores the same lines.
     */
    List<ScoredLine> fitLines(RecipeEntity e, Map<UUID, PantryItemEntity> pantryById) {
        BigDecimal servings = BigDecimal.valueOf(
            e.getServings() == null || e.getServings() < 1 ? 1 : e.getServings());
        // Grams are an ABSOLUTE mass — per-serving = amount ÷ servings ONLY. Unlike macros (whose
        // snapshots are per-`per`-basis, needing the amount/per term), the gram amount must NOT
        // carry amount/per, or the energy-density kcal/100g would be off by that factor.
        BigDecimal servingScale = BigDecimal.ONE.divide(servings, 6, RoundingMode.HALF_UP);
        return e.getLines().stream().map(line -> {
            BigDecimal per = line.getSnapshotPer() == null || line.getSnapshotPer().signum() == 0
                ? BigDecimal.ONE : line.getSnapshotPer();
            BigDecimal factor = line.getAmount()
                .divide(per, 6, RoundingMode.HALF_UP)
                .divide(servings, 6, RoundingMode.HALF_UP);
            PantryItemEntity p = pantryById.get(line.getPantryItemId());
            // Frozen facts (mezo-m6uv): same snapshot, same factor as the macros — the separate
            // live-pantry factFactor is gone. NOVA + category stay live reads (cf. mezo-4tzf).
            // A null fact stays null all the way into the scorer: each dimension derives its own
            // coverage from its own fact (mezo-1f7b), so it must not be flattened to a flag here.
            return new ScoredLine(
                line.getSnapshotName(),
                line.getAmount().stripTrailingZeros().toPlainString() + line.getUnit(),
                mul(line.getSnapshotKcal(), factor), mul(line.getSnapshotProteinG(), factor),
                mul(line.getSnapshotCarbsG(), factor), mul(line.getSnapshotFatG(), factor),
                p == null ? null : p.getCatalog().getNova(),
                mulOrNull(line.getSnapshotFiberG(), factor),
                mulOrNull(line.getSnapshotSugarG(), factor),
                mulOrNull(line.getSnapshotSaltG(), factor),
                mulOrNull(line.getSnapshotSaturatedFatG(), factor),
                p == null ? null : p.getCatalog().getCategory(),
                mulOrNull(gramAmount(line.getAmount(), line.getUnit()), servingScale));
        }).toList();
    }

    private static BigDecimal mul(BigDecimal v, BigDecimal factor) {
        return v == null ? BigDecimal.ZERO : v.multiply(factor);
    }

    private static BigDecimal mulOrNull(BigDecimal v, BigDecimal factor) {
        return v == null ? null : v.multiply(factor);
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

    /**
     * Full-replace of the aggregate: the editor always sends the COMPLETE recipe (all header fields +
     * all lines), so we overwrite the header and rebuild the line collection (orphanRemoval deletes the
     * lines no longer present). This is INTENTIONAL full-replace, NOT the lossy partial-input bug
     * mezo-dh6 flags for Pantry. Snapshots are re-resolved against the live pantry on every save.
     */
    @Transactional
    public void update(UUID userId, UUID id, RecipeRequest req) {
        RecipeEntity recipe = requireOwned(userId, id);
        mapper.applyScalars(recipe, req);
        rebuildLines(userId, recipe, req.getIngredients()); // dirty-checked; flush on tx commit
        recipe.setBreakdown(null); // template-breakdown cache invalidated on edit (mezo-bw3y D5 —
        recipe.setFitsFor(null);   // catches renames the numeric staleness compare can't see)
    }

    /** His own live recipe; empty when it is gone. */
    @Transactional(readOnly = true)
    public Optional<RecipeResponse> find(UUID userId, UUID id) {
        return repository.findByIdAndCreatedByAndDeletedFalse(id, userId)
            .map(r -> withFit(r, mapper.toResponse(r), pantryByIdFor(List.of(r))));
    }

    @Transactional
    public void delete(UUID userId, UUID id) {
        RecipeEntity recipe = requireOwned(userId, id);
        // @SQLDelete soft-deletes the recipe, but does NOT cascade to @OneToMany children on a
        // soft-delete (UPDATE, not DELETE) — so bulk-soft-delete the lines explicitly.
        recipeIngredientRepository.softDeleteByRecipeId(recipe.getId());
        UUID imageId = recipe.getImageId();
        repository.delete(recipe); // @SQLDelete -> is_deleted = true
        // The owner's photo has no other owner once the recipe is gone: delete its bytes (an unreachable
        // soft-deleted row would otherwise keep them forever). The FK's SET NULL only unlinks.
        if (imageId != null) {
            images.delete(userId, imageId);
        }
    }

    /**
     * Full-replace the line collection from the request, in array order. Each line resolves its
     * pantry item owner-scoped &amp; not-deleted (missing/foreign/deleted -> 400) and captures a
     * per-basis snapshot, then nova_dominant is re-derived from the live PantryItem NOVAs.
     */
    private void rebuildLines(UUID userId, RecipeEntity recipe, List<RecipeIngredientRequest> lineReqs) {
        recipe.getLines().clear(); // orphanRemoval deletes any previously attached lines
        // Resolve each line's pantry item ONCE (an imported line may name only a catalog food, which
        // is put on the shelf here — at save, where the owner has committed — never at preview).
        List<PantryItemEntity> items = lineReqs.stream().map(r -> resolveLineItem(userId, r)).toList();
        for (int i = 0; i < lineReqs.size(); i++) {
            recipe.getLines().add(buildLine(userId, recipe, items.get(i), lineReqs.get(i), i));
        }
        recipe.setNovaDominant(items.stream()
            .map(it -> it.getCatalog().getNova())
            .filter(Objects::nonNull)
            .max(Short::compareTo)
            .orElse(null));
        List<RecipeAllergenRollup.LineFacts> facts = items.stream()
            .map(it -> new RecipeAllergenRollup.LineFacts(
                it.getCatalog().getAllergens(), it.getCatalog().isLactoseFree()))
            .toList();
        recipe.setAllergens(RecipeAllergenRollup.rollup(facts));
        recipe.setLactoseFree(RecipeAllergenRollup.lactoseFree(facts));
    }

    /**
     * The line's pantry item: the owner's own row by {@code pantryItemId}, else the catalog food named by
     * {@code catalogId} put on the owner's shelf (a recipe import's confirmed match). A catalog entry
     * is bindable only when live and not somebody else's draft — the same gate as the shelf's
     * add-from-catalog; anything else is the usual indistinguishable 400.
     */
    private PantryItemEntity resolveLineItem(UUID userId, RecipeIngredientRequest req) {
        if (req.getPantryItemId() != null) {
            return resolvePantryItem(userId, req.getPantryItemId());
        }
        if (req.getCatalogId() == null) {
            throw invalidIngredients();
        }
        var catalog = pantryCatalogRepository.findById(req.getCatalogId())
            .filter(c -> !c.isDeleted())
            .filter(c -> !PantryCatalogEntity.STATUS_DRAFT.equals(c.getStatus()) || userId.equals(c.getCreatedBy()))
            .orElseThrow(this::invalidIngredients);
        return pantryCatalogService.ensureItem(userId, catalog.getId());
    }

    /** Resolves the pantry item owner-scoped, captures the per-basis snapshot, sets created_by + line_order. */
    private RecipeIngredientEntity buildLine(
            UUID userId, RecipeEntity recipe, PantryItemEntity item, RecipeIngredientRequest req, int index) {
        PantryCatalogEntity c = item.getCatalog();
        RecipeIngredientEntity line = new RecipeIngredientEntity();
        line.setCreatedBy(userId); // owned child — set server-side, never from the client
        line.setRecipe(recipe);
        line.setPantryItemId(item.getId());
        line.setAmount(req.getAmount());
        line.setUnit(req.getUnit());
        line.setNote(req.getNote());
        line.setLineOrder(index);
        snapshot(line, c);
        return line;
    }

    /**
     * The owner's recipes follow a food whose NUMBERS he just replaced (mezo-r36n9.63 — „Pontosítom" on
     * an estimated food, or any facts edit): every line of HIS recipes that uses his shelf row for that
     * definition gets a fresh snapshot. Amount, unit, note and order are untouched, and so is every other
     * line — a recipe saved on an estimate shows the precise numbers afterwards. Other users' recipes and
     * logged meals (history, ADR 0026) are never touched.
     *
     * <p>Runs in its OWN transaction: the caller is an after-commit listener, where the finished
     * transaction's resources are still bound to the thread and a joined write would never be committed.
     * The template-breakdown cache needs no reset here — its numeric staleness compare regenerates it.
     *
     * @return how many lines were refreshed
     */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public int refreshLinesOn(UUID userId, UUID catalogId) {
        PantryItemEntity item = pantryItemRepository
            .findByCreatedByAndCatalog_IdAndDeletedFalse(userId, catalogId).orElse(null);
        if (item == null) {
            return 0; // not on his shelf: none of his recipe lines can point at it
        }
        int refreshed = 0;
        for (RecipeEntity recipe : repository.findOwnedUsingPantryItem(userId, item.getId())) {
            for (RecipeIngredientEntity line : recipe.getLines()) {
                if (item.getId().equals(line.getPantryItemId())) {
                    snapshot(line, item.getCatalog()); // dirty-checked; flushed on commit
                    refreshed++;
                }
            }
        }
        return refreshed;
    }

    /** The per-basis snapshot of a definition onto a line — the ONE place a line freezes a food's numbers. */
    private static void snapshot(RecipeIngredientEntity line, PantryCatalogEntity c) {
        // Snapshot = the pantry item's per-basis macros at compose time (stable basis for contribution).
        line.setSnapshotName(c.getName());
        line.setSnapshotPer(orDefault(c.getServingAmount(), BigDecimal.ONE));
        line.setSnapshotBasisUnit(c.getServingUnit() == null ? "unit" : c.getServingUnit());
        line.setSnapshotKcal(orDefault(c.getKcal(), BigDecimal.ZERO));
        line.setSnapshotProteinG(orDefault(c.getProteinG(), BigDecimal.ZERO));
        line.setSnapshotCarbsG(orDefault(c.getCarbsG(), BigDecimal.ZERO));
        line.setSnapshotFatG(orDefault(c.getFatG(), BigDecimal.ZERO));
        // Nutrition-quality facts (mezo-m6uv): NO orDefault — a missing fact stays null, because
        // "the source carried no value" is not "0 g" and the scorer distinguishes the two.
        line.setSnapshotFiberG(c.getFiberG());
        line.setSnapshotSugarG(c.getSugarG());
        line.setSnapshotSaltG(c.getSaltG());
        line.setSnapshotSaturatedFatG(c.getSaturatedFatG());
    }

    /** Owner-scoped, not-deleted lookup; missing/foreign/deleted are indistinguishable 400s. */
    private PantryItemEntity resolvePantryItem(UUID userId, UUID pantryItemId) {
        if (pantryItemId == null) {
            throw invalidIngredients();
        }
        return pantryItemRepository.findByIdAndCreatedByAndDeletedFalse(pantryItemId, userId)
            .orElseThrow(this::invalidIngredients);
    }

    private SystemRuntimeErrorException invalidIngredients() {
        return new SystemRuntimeErrorException(
            SystemMessage.field("VALIDATION_INVALID_VALUE", "ingredients").build(), HttpStatus.BAD_REQUEST);
    }

    private static BigDecimal orDefault(BigDecimal value, BigDecimal fallback) {
        return value == null ? fallback : value;
    }

    /** Ownership gate: missing and foreign rows are indistinguishable (404). */
    private RecipeEntity requireOwned(UUID userId, UUID id) {
        return repository.findByIdAndCreatedByAndDeletedFalse(id, userId)
            .orElseThrow(() -> new SystemRuntimeErrorException(
                SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
    }
}
