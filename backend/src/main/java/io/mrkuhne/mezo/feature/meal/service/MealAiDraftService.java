package io.mrkuhne.mezo.feature.meal.service;

import io.mrkuhne.mezo.api.dto.MealAiDraftAlternative;
import io.mrkuhne.mezo.api.dto.MealAiDraftItem;
import io.mrkuhne.mezo.api.dto.MealAiDraftResponse;
import io.mrkuhne.mezo.api.dto.RecipeMacros;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.meal.config.MealAiLogProperties;
import io.mrkuhne.mezo.feature.meal.repository.MealItemRepository;
import io.mrkuhne.mezo.feature.meal.service.FoodAliasService.AliasHit;
import io.mrkuhne.mezo.feature.meal.service.MealAmountPrior.AmountBasis;
import io.mrkuhne.mezo.feature.meal.service.MealAmountPrior.ResolvedAmount;
import io.mrkuhne.mezo.feature.meal.service.MealHabits.HabitStat;
import io.mrkuhne.mezo.feature.meal.service.MealLineMatcher.Confidence;
import io.mrkuhne.mezo.feature.meal.service.MealLineMatcher.MatchOption;
import io.mrkuhne.mezo.feature.meal.service.MealLineMatcher.MatchResult;
import io.mrkuhne.mezo.feature.meal.service.MealLineMatcher.RecipeRef;
import io.mrkuhne.mezo.feature.meal.service.MealLineMatcher.ShelfRef;
import io.mrkuhne.mezo.feature.meal.service.MealRecognition.AmountSource;
import io.mrkuhne.mezo.feature.meal.service.MealRecognition.Recognition;
import io.mrkuhne.mezo.feature.meal.service.MealRecognition.RecognizedItem;
import io.mrkuhne.mezo.feature.pantry.entity.PantryCatalogEntity;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.feature.pantry.repository.PantryCatalogRepository;
import io.mrkuhne.mezo.feature.pantry.repository.PantryItemRepository;
import io.mrkuhne.mezo.feature.pantry.service.PantryCatalogService;
import io.mrkuhne.mezo.feature.pantry.service.PantryMatcher;
import io.mrkuhne.mezo.feature.pantry.service.PantryNameIndex;
import io.mrkuhne.mezo.feature.recipe.entity.RecipeEntity;
import io.mrkuhne.mezo.feature.recipe.mapper.RecipeMapper;
import io.mrkuhne.mezo.feature.recipe.repository.RecipeRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import io.mrkuhne.mezo.techcore.message.UserMessages;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.multipart.MultipartFile;

/**
 * Stateless AI meal-draft pipeline (mezo-78rn, rebuilt mezo-r36n9.303): ONE catalog-free LLM call only RECOGNIZES
 * the foods and amounts ({@link MealRecognition}); the owner's pantry / recipes are matched deterministically
 * afterwards ({@link FoodAliasService} -> {@link MealLineMatcher} with his {@link MealHabits}), amounts start from
 * what he said, else his usual ({@link MealAmountPrior}). Matched lines get their macros from the DB row (the model
 * never picks an id); an uncertain line carries alternatives to swap to; an unmatched one stays the model's estimate.
 * Nothing is persisted here except the shelf row of a catalog food he logs for the first time — the confirmed draft
 * is written later via {@link MealService#create}.
 *
 * <p>{@link MealDraftLlm} is the meal-owned port; the companion feature provides the adapter, so
 * meal never imports {@code feature.companion} (ADR 0012 — the ArchUnit slice-cycle rule stays
 * closed). The port is reached through {@link ObjectProvider} because the meal-ai-log switch is
 * independent of the companion switch: companion off -> no adapter bean -> a clean 503 via
 * {@link #requireAvailable()} rather than a 500. {@code confidence} + {@code needsReview} are
 * deterministic (the matcher / {@link MealAiDraftValidator}) — never the LLM's self-assessment.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.MEAL_AI_LOG_SWITCH, havingValue = "true")
public class MealAiDraftService {

    private static final Set<String> SLOTS = Set.of("breakfast", "lunch", "dinner", "snack");
    /** Confidence of a LOW-matched line: it is flagged for review, the number only has to read "not sure". */
    private static final BigDecimal LOW_CONFIDENCE = new BigDecimal("0.5");
    private static final int PAST_AMOUNTS_LIMIT = 20;
    private static final Set<String> SERVING_UNITS = Set.of("adag", "db", "tál", "serving", "portion");
    private static final int MAX_ALTERNATIVES = 3;

    private final ObjectProvider<MealDraftLlm> llm;
    private final PantryItemRepository pantryItemRepository;
    private final PantryCatalogRepository pantryCatalogRepository;
    private final PantryCatalogService pantryCatalogService;
    private final RecipeRepository recipeRepository;
    private final RecipeMapper recipeMapper;
    private final MealAiLogProperties props;
    private final MealAiDraftValidator validator;
    private final MealHabits mealHabits;
    private final FoodAliasService foodAliasService;
    private final MealItemRepository mealItemRepository;
    private final LlmCallContextHolder llmCallContextHolder;
    private final UserMessages messages;
    private final PlatformTransactionManager transactionManager;

    /**
     * Returns the LLM port, or fails with a clean 503 when the companion switch is off (no adapter
     * bean). Public so Task 7's controller can gate the request before reading the multipart body.
     */
    public MealDraftLlm requireAvailable() {
        MealDraftLlm port = llm.getIfAvailable();
        if (port == null) {
            throw new SystemRuntimeErrorException(
                    SystemMessage.error("MEAL_AI_LLM_UNAVAILABLE").build(), HttpStatus.SERVICE_UNAVAILABLE);
        }
        return port;
    }

    /**
     * Two short transactions around the model call (mezo-r36n9.407), so no pooled connection waits for the model: one
     * reads the prompt's inputs, the other maps the answer. The second is read-write: logging a catalog food for the
     * first time creates the owner's shelf row (ensureItem), and the recipe arm walks the LAZY recipe.lines.
     */
    public MealAiDraftResponse draft(UUID userId, LocalDate date, String text, MultipartFile photo) {
        requireAvailable();
        boolean hasPhoto = photo != null && !photo.isEmpty();
        validate(text, hasPhoto ? photo.getSize() : 0, hasPhoto ? photo.getContentType() : null);
        return draft(userId, date, text, hasPhoto ? readBytes(photo) : null, hasPhoto ? photo.getContentType() : null);
    }

    /**
     * The same draft from raw bytes — the background job path (mezo-r36n9.303 Task 7). Inputs must already have
     * passed {@link #validate}.
     */
    public MealAiDraftResponse draft(UUID userId, LocalDate date, String text, byte[] photo, String mime) {
        return draft(userId, text, photo, mime, false);
    }

    /**
     * The draft of a chat card (mezo-r36n9.407): nothing at all is written. A catalog food he does not have on his
     * shelf yet carries its CATALOG id as {@code pantryItemId}; saving the card puts it on the shelf first.
     */
    public MealAiDraftResponse preview(UUID userId, String text) {
        validate(text, 0, null);
        return draft(userId, text, null, null, true);
    }

    private MealAiDraftResponse draft(UUID userId, String text, byte[] photo, String mime, boolean preview) {
        MealDraftLlm port = requireAvailable();

        TransactionTemplate tx = new TransactionTemplate(transactionManager);
        Prompt prompt = tx.execute(status -> {
            Ctx base = loadContext(userId);
            List<MealPersonalList.Entry> personal = MealPersonalList.top(
                    mealHabits.forOwner(userId, null), base.foods(), MealPersonalList.LIMIT);
            return new Prompt(MealRecognition.hybridPrompt(catalogSection(base),
                    MealPersonalList.promptSection(personal), "hu".equals(messages.language())), personal);
        });
        String systemPrompt = prompt.system();
        String userMessage = text == null ? "" : text;

        String answer;
        if (photo != null && photo.length > 0) {
            byte[] bytes = MealImageDownscaler.downscale(photo);
            String sentMime = bytes == photo ? mime : "image/jpeg";
            answer = llmCallContextHolder.runWith(
                    LlmCallContext.of(AiFeature.MEAL_DRAFT, "photo"),
                    () -> port.complete(systemPrompt, userMessage, bytes, sentMime));
        } else {
            answer = llmCallContextHolder.runWith(
                    LlmCallContext.of(AiFeature.MEAL_DRAFT, "text"),
                    () -> port.complete(systemPrompt, userMessage));
        }

        Recognition recognition = MealRecognition.parse(answer);
        return tx.execute(status -> toResponse(loadContext(userId), prompt.personal(), recognition, preview));
    }

    /** Rejects an empty capture, an oversized photo or a photo type we do not read — 400 before any model call. */
    public void validate(String text, long photoBytes, String photoMime) {
        boolean hasText = text != null && !text.isBlank();
        boolean hasPhoto = photoBytes > 0;
        if (!hasText && !hasPhoto) {
            throw new SystemRuntimeErrorException(
                    SystemMessage.error("MEAL_AI_INPUT_REQUIRED").build(), HttpStatus.BAD_REQUEST);
        }
        if (hasPhoto) {
            if (photoBytes > props.maxPhotoBytes()) {
                throw new SystemRuntimeErrorException(
                        SystemMessage.field("VALIDATION_INVALID_VALUE", "photo").build(), HttpStatus.BAD_REQUEST);
            }
            if (photoMime == null || !props.allowedMimeTypes().contains(photoMime)) {
                throw new SystemRuntimeErrorException(
                        SystemMessage.field("VALIDATION_INVALID_VALUE", "photo").build(), HttpStatus.BAD_REQUEST);
            }
        }
    }

    private byte[] readBytes(MultipartFile photo) {
        try {
            return photo.getBytes();
        } catch (Exception e) {
            throw new SystemRuntimeErrorException(
                    SystemMessage.field("VALIDATION_INVALID_VALUE", "photo").build(), HttpStatus.BAD_REQUEST);
        }
    }

    private record Prompt(String system, List<MealPersonalList.Entry> personal) {
    }

    /** Everything the per-line mapping needs, loaded once per draft. */
    private record Ctx(UUID userId, PantryMatcher matcher, Map<UUID, PantryItemEntity> shelfById,
            List<ShelfRef> shelf, Map<UUID, RecipeEntity> recipeById, List<RecipeRef> recipeRefs,
            Map<UUID, MealPersonalList.Food> foods, Map<UUID, HabitStat> habits,
            Map<Integer, MealPersonalList.Entry> codes, boolean preview) {
    }

    /** The old catalog block, ids and all: his shelf rows and recipes (the model copies an id, the server checks it). */
    private String catalogSection(Ctx ctx) {
        StringBuilder sb = new StringBuilder("PANTRY CATALOG (id | name | brand | serving):\n");
        for (PantryItemEntity p : ctx.shelfById().values()) {
            var c = p.getCatalog();
            sb.append(p.getId()).append(" | ").append(c.getName()).append(" | ")
              .append(c.getBrand() == null ? "-" : c.getBrand()).append(" | ")
              .append(c.getServingAmount() == null ? "100" : c.getServingAmount())
              .append(' ').append(c.getServingUnit() == null ? "g" : c.getServingUnit()).append('\n');
        }
        sb.append("\nRECIPES (id | name):\n");
        for (RecipeEntity r : ctx.recipeById().values()) {
            sb.append(r.getId()).append(" | ").append(r.getName()).append('\n');
        }
        return sb.toString();
    }

    private Ctx loadContext(UUID userId) {
        List<PantryItemEntity> shelfRows = pantryItemRepository.findByCreatedByAndDeletedFalseOrderByNameAsc(userId);
        Map<UUID, PantryItemEntity> shelfById = new LinkedHashMap<>();
        List<ShelfRef> shelf = new ArrayList<>();
        Set<UUID> shelfCatalogIds = new LinkedHashSet<>();
        for (PantryItemEntity row : shelfRows) {
            shelfById.put(row.getId(), row);
            shelf.add(new ShelfRef(row.getId(), row.getCatalog().getId(), row.getCatalog().getName()));
            shelfCatalogIds.add(row.getCatalog().getId());
        }
        // Verified foods + whatever is on his shelf (a food he quick-added is still a draft definition).
        Map<UUID, PantryCatalogEntity> pool = new LinkedHashMap<>();
        for (PantryCatalogEntity c : pantryCatalogRepository
                .findByDeletedFalseAndStatusOrderByNameAsc(PantryCatalogEntity.STATUS_VERIFIED)) {
            pool.put(c.getId(), c);
        }
        for (PantryItemEntity row : shelfRows) {
            pool.putIfAbsent(row.getCatalog().getId(), row.getCatalog());
        }

        Map<UUID, RecipeEntity> recipeById = new LinkedHashMap<>();
        List<RecipeRef> recipeRefs = new ArrayList<>();
        for (RecipeEntity r : recipeRepository.findByCreatedByAndDeletedFalseOrderByCreatedAtDesc(userId)) {
            recipeById.put(r.getId(), r);
            recipeRefs.add(new RecipeRef(r.getId(), r.getName()));
        }
        Map<UUID, MealPersonalList.Food> foods = new LinkedHashMap<>();
        for (PantryItemEntity row : shelfRows) {
            var c = row.getCatalog();
            String serving = (c.getServingAmount() == null ? "100" : c.getServingAmount().stripTrailingZeros().toPlainString())
                    + " " + (c.getServingUnit() == null ? "g" : c.getServingUnit());
            foods.put(row.getId(), new MealPersonalList.Food(row.getId(), null, c.getName(), serving));
        }
        recipeById.values().forEach(r -> foods.put(r.getId(), new MealPersonalList.Food(null, r.getId(), r.getName(), "1 adag")));
        return new Ctx(userId, PantryMatcher.of(List.copyOf(pool.values()), shelfCatalogIds), shelfById,
                shelf, recipeById, recipeRefs, foods, Map.of(), Map.of(), false);
    }

    private MealAiDraftResponse toResponse(Ctx base, List<MealPersonalList.Entry> personal, Recognition recognition,
            boolean preview) {
        UUID userId = base.userId();
        String slot = recognition.slot() != null && SLOTS.contains(recognition.slot()) ? recognition.slot() : "snack";
        Ctx ctx = new Ctx(userId, base.matcher(), base.shelfById(), base.shelf(), base.recipeById(), base.recipeRefs(),
                base.foods(), mealHabits.forOwner(userId, slot), MealPersonalList.byCode(personal), preview);

        MealAiDraftResponse res = new MealAiDraftResponse();
        // Stateless mint (mezo-76f6): no content hash, no persistence — the FE echoes this back
        // to POST /api/ai-drafts/{draftId}/outcome once the draft is accepted/edited/discarded.
        res.setDraftId(UUID.randomUUID());
        res.setSlot(slot);
        res.setTitle(recognition.title());
        res.setNote(recognition.note());

        List<MealAiDraftItem> items = new ArrayList<>();
        for (RecognizedItem recognized : recognition.items()) {
            if (items.size() >= props.maxItems()) {
                log.warn("Meal AI draft truncated at {} items", props.maxItems());
                break;
            }
            MealAiDraftItem item = mapItem(ctx, recognized);
            if (item != null) {
                items.add(item);
            }
        }
        res.setItems(items);
        return res;
    }

    /** Stage 2 for ONE recognized item: match, then pick the arm (pantry / recipe / estimate). */
    private MealAiDraftItem mapItem(Ctx ctx, RecognizedItem item) {
        if (item.name() == null || item.name().isBlank()) {
            return null;
        }
        List<AliasHit> aliases = foodAliasService.lookup(ctx.userId(), item.name());
        MealLineMatcher.Claim claim = MealLineMatcher.validClaim(item, ctx.codes(), ctx.shelf(), ctx.recipeRefs());
        if (claim == null && (item.code() != null || item.pantryItemId() != null || item.recipeId() != null)) {
            log.warn("Meal AI draft: invalid model pick for '{}' (code {}, ids {}/{}) — matcher decides", item.name(),
                    item.code(), item.pantryItemId(), item.recipeId());
        }
        MatchResult result = MealLineMatcher.matchClaimed(item, aliases, claim,
                MealLineMatcher.shortlist(ctx.matcher(), item), ctx.habits(), ctx.recipeRefs(), ctx.shelf());

        MealAiDraftItem line = result.pick() == null ? null : pickedLine(ctx, item, result.pick());
        if (line == null) {
            // NONE, or the pick could not be drafted (unit disagrees and no usual amount): the model's estimate.
            line = estimateItem(item, result.pick() != null);
            if (line == null) {
                return null;
            }
        } else if (result.confidence() == Confidence.LOW) {
            line.setNeedsReview(true);
            line.setConfidence(LOW_CONFIDENCE);
            line.setAlternatives(alternatives(ctx, item, result.alternatives()));
        }
        line.setSaidName(item.name());
        if (line.getAlternatives() == null) {
            line.setAlternatives(List.of());
        }
        return line;
    }

    /** The drafted line of the matcher's pick; null when it cannot be drafted faithfully. */
    private MealAiDraftItem pickedLine(Ctx ctx, RecognizedItem item, MatchOption pick) {
        if (pick.recipeId() != null) {
            RecipeEntity r = ctx.recipeById().get(pick.recipeId());
            return r == null ? null : recipeItem(r, item);
        }
        PantryItemEntity p = pick.pantryItemId() == null ? null : ctx.shelfById().get(pick.pantryItemId());
        if (p == null && ctx.preview()) {
            PantryItemEntity unsaved = new PantryItemEntity();
            unsaved.setCreatedBy(ctx.userId());
            unsaved.setCatalog(pantryCatalogRepository.getReferenceById(pick.catalogId()));
            MealAiDraftItem line = pantryItem(ctx.userId(), unsaved, item);
            if (line != null) {
                line.setPantryItemId(pick.catalogId());
            }
            return line;
        }
        if (p == null) {
            p = pantryCatalogService.ensureItem(ctx.userId(), pick.catalogId()); // idempotent auto-add to the shelf
            log.info("Meal AI draft: '{}' matched catalog {} -> shelf row {}", item.name(), pick.catalogId(), p.getId());
        }
        return pantryItem(ctx.userId(), p, item);
    }

    private List<MealAiDraftAlternative> alternatives(Ctx ctx, RecognizedItem item, List<MatchOption> options) {
        List<MealAiDraftAlternative> out = new ArrayList<>();
        for (MatchOption o : options) {
            if (out.size() >= MAX_ALTERNATIVES) {
                break;
            }
            MealAiDraftAlternative alt = null;
            if (o.isEstimate()) {
                if (item.kcal() != null) {
                    BigDecimal amount = positiveOr(item.amount(), BigDecimal.ONE);
                    String unit = item.unit() == null || item.unit().isBlank() ? "adag" : item.unit();
                    alt = new MealAiDraftAlternative().name(item.name()).amount(amount).unit(unit).per(amount)
                            .basisUnit(unit).kcal(item.kcal()).proteinG(zeroSafe(item.proteinG()))
                            .carbsG(zeroSafe(item.carbsG())).fatG(zeroSafe(item.fatG())).timesLogged(0);
                }
            } else if (o.recipeId() != null) {
                RecipeEntity r = ctx.recipeById().get(o.recipeId());
                alt = r == null ? null : toAlternative(recipeItem(r, item), o.habit());
            } else if (o.pantryItemId() != null) {
                PantryItemEntity p = ctx.shelfById().get(o.pantryItemId());
                MealAiDraftItem line = p == null ? null : pantryItem(ctx.userId(), p, item);
                alt = line == null ? null : toAlternative(line, o.habit());
            }
            // A catalog food that is not on his shelf yet is not offered: swapping to it would have to add a shelf row.
            if (alt != null) {
                out.add(alt);
            }
        }
        return out;
    }

    private static MealAiDraftAlternative toAlternative(MealAiDraftItem line, HabitStat habit) {
        return new MealAiDraftAlternative().pantryItemId(line.getPantryItemId()).recipeId(line.getRecipeId())
                .name(line.getName()).amount(line.getAmount()).unit(line.getUnit()).per(line.getPer())
                .basisUnit(line.getBasisUnit()).kcal(line.getKcal()).proteinG(line.getProteinG())
                .carbsG(line.getCarbsG()).fatG(line.getFatG()).timesLogged(habit.logs());
    }

    /**
     * Amount in the row's serving basis (mezo-6ezjv): gpt-5.6-luna may answer in SERVINGS
     * ({@code amount:1.5, unit:"100 g"} for a 150 g apple), which is converted here instead of being rebranded
     * as 1.5 grams. False on a genuine disagreement ("db" on a "g" row).
     */
    private static boolean unitFits(RecognizedItem item, BigDecimal per, String basisUnit) {
        String unit = item.unit();
        return unit == null || unit.isBlank() || PantryNameIndex.sameUnit(unit, basisUnit)
                || PantryNameIndex.isServingExpression(unit, per, basisUnit);
    }

    private static BigDecimal inBasis(RecognizedItem item, BigDecimal per, String basisUnit) {
        String unit = item.unit();
        if (item.amount() == null || unit == null || unit.isBlank() || PantryNameIndex.sameUnit(unit, basisUnit)) {
            return item.amount();
        }
        return item.amount().multiply(per);
    }

    private static RecognizedItem withAmount(RecognizedItem i, BigDecimal amount, String unit, AmountSource source) {
        return new RecognizedItem(i.name(), i.searchTerms(), amount, unit, source, i.kcal(), i.proteinG(),
                i.carbsG(), i.fatG(), i.fiberG(), i.sugarG(), i.saltG(), i.saturatedFatG(), i.code(), i.pantryItemId(), i.recipeId());
    }

    /** Matched pantry line: snapshot numbers from the DB row, never the LLM; amount from his words, his usual, else the estimate. */
    private MealAiDraftItem pantryItem(UUID userId, PantryItemEntity p, RecognizedItem recognized) {
        var c = p.getCatalog();
        BigDecimal per = c.getServingAmount() == null ? BigDecimal.ONE : c.getServingAmount();
        String basisUnit = c.getServingUnit() == null ? "unit" : c.getServingUnit();

        boolean fits = unitFits(recognized, per, basisUnit);
        RecognizedItem inBasis = fits
                ? withAmount(recognized, inBasis(recognized, per, basisUnit), basisUnit, recognized.amountSource())
                : withAmount(recognized, null, basisUnit, AmountSource.ESTIMATED);
        boolean needsPast = !(fits && inBasis.amountSource() == AmountSource.STATED && inBasis.amount() != null);
        List<BigDecimal> past = needsPast && p.getId() != null
                ? mealItemRepository.pastAmounts(userId, p.getId(), basisUnit, PageRequest.of(0, PAST_AMOUNTS_LIMIT))
                : List.of();
        ResolvedAmount amount = MealAmountPrior.resolve(inBasis, past);
        if (!fits && amount.basis() != AmountBasis.USUAL) {
            log.warn("Meal AI draft: unit '{}' disagrees with the serving basis of {} — demoted",
                    recognized.unit(), p.getId());
            return null;
        }

        MealAiDraftItem item = new MealAiDraftItem();
        item.setSource("pantry");
        item.setPantryItemId(p.getId());
        item.setName(c.getName());
        item.setPer(per);
        item.setBasisUnit(basisUnit);
        item.setAmount(positiveOr(amount.amount(), per));
        item.setAmountBasis(basisOf(amount.basis()));
        item.setUnit(basisUnit);
        item.setKcal(zeroSafe(c.getKcal()));
        item.setProteinG(zeroSafe(c.getProteinG()));
        item.setCarbsG(zeroSafe(c.getCarbsG()));
        item.setFatG(zeroSafe(c.getFatG()));
        item.setNova(c.getNova() == null ? null : c.getNova().intValue());
        // Quality facts from the catalog row, per basis — same nullable semantics as the macros.
        item.setFiberG(c.getFiberG());
        item.setSugarG(c.getSugarG());
        item.setSaltG(c.getSaltG());
        item.setSaturatedFatG(c.getSaturatedFatG());
        item.setConfidence(BigDecimal.ONE);
        item.setNeedsReview(false);
        return item;
    }

    private static String basisOf(AmountBasis basis) {
        return basis.name().toLowerCase(java.util.Locale.ROOT);
    }

    /** Matched recipe line: per-serving snapshot exactly like MealService's recipe arm (basis 1 adag). */
    private MealAiDraftItem recipeItem(RecipeEntity r, RecognizedItem recognized) {
        MealAiDraftItem item = new MealAiDraftItem();
        item.setSource("recipe");
        item.setRecipeId(r.getId());
        item.setName(r.getName());
        item.setPer(BigDecimal.ONE);
        item.setBasisUnit("adag");
        boolean statedServings = recognized.amountSource() == AmountSource.STATED && recognized.amount() != null
                && recognized.amount().signum() > 0 && recognized.unit() != null
                && SERVING_UNITS.contains(recognized.unit().strip().toLowerCase(java.util.Locale.ROOT));
        item.setAmount(statedServings ? recognized.amount() : BigDecimal.ONE);
        item.setAmountBasis(basisOf(statedServings ? AmountBasis.STATED : AmountBasis.ESTIMATED));
        item.setUnit("adag");
        RecipeMacros macros = recipeMapper.toResponse(r).getMacros(); // same whole-recipe rollup MealService reuses
        BigDecimal servings = BigDecimal.valueOf(
                r.getServings() == null || r.getServings() < 1 ? 1 : r.getServings());
        // per-serving = whole / servings, scale 6 — the shared MealService.perServing rollup
        item.setKcal(MealService.perServing(macros.getKcal(), servings));
        item.setProteinG(MealService.perServing(macros.getP(), servings));
        item.setCarbsG(MealService.perServing(macros.getC(), servings));
        item.setFatG(MealService.perServing(macros.getF(), servings));
        item.setNova(r.getNovaDominant() == null ? null : r.getNovaDominant().intValue());
        // Per-serving quality facts, same rollup + same divisor as the macros (mezo-1f7b).
        var whole = recipeMapper.toResponse(r).getNutrients();
        item.setFiberG(MealService.perServingGram(whole.getFiberG(), servings));
        item.setSugarG(MealService.perServingGram(whole.getSugarG(), servings));
        item.setSaltG(MealService.perServingGram(whole.getSaltG(), servings));
        item.setSaturatedFatG(MealService.perServingGram(whole.getSaturatedFatG(), servings));
        item.setConfidence(BigDecimal.ONE);
        item.setNeedsReview(false);
        return item;
    }

    /** Estimate (or demoted) line: LLM macros for the stated portion; per = amount. */
    private MealAiDraftItem estimateItem(RecognizedItem line, boolean demoted) {
        if (line.kcal() == null || line.name() == null || line.name().isBlank()) {
            log.warn("Meal AI draft: dropping macro-less line '{}'", line.name());
            return null;
        }
        MealAiDraftItem item = new MealAiDraftItem();
        item.setSource("estimate");
        item.setName(line.name());
        BigDecimal amount = positiveOr(line.amount(), BigDecimal.ONE);
        item.setAmount(amount);
        item.setAmountBasis(basisOf(line.amountSource() == AmountSource.STATED && line.amount() != null
                ? AmountBasis.STATED : AmountBasis.ESTIMATED));
        item.setUnit(line.unit() == null || line.unit().isBlank() ? "adag" : line.unit());
        item.setPer(amount);               // factor 1: snapshots carry the portion totals
        item.setBasisUnit(item.getUnit());
        item.setKcal(line.kcal());
        item.setProteinG(zeroSafe(line.proteinG()));
        item.setCarbsG(zeroSafe(line.carbsG()));
        item.setFatG(zeroSafe(line.fatG()));
        item.setNova(null);
        // The model's own per-portion estimates (mezo-1f7b). `per` is the amount on this arm, so
        // these are already on the snapshot basis, exactly like the macros above. A null stays
        // null: the scorer degrades the dimension rather than reading it as 0 g.
        item.setFiberG(line.fiberG());
        item.setSugarG(line.sugarG());
        item.setSaltG(line.saltG());
        item.setSaturatedFatG(line.saturatedFatG());
        double confidence = validator.confidence(line.kcal(), line.proteinG(), line.carbsG(), line.fatG());
        item.setConfidence(BigDecimal.valueOf(confidence));
        // boundary-INCLUSIVE threshold (mezo-8vum deviation note); demotion always forces review
        item.setNeedsReview(demoted || confidence <= props.confidenceThreshold());
        return item;
    }

    private static BigDecimal positiveOr(BigDecimal v, BigDecimal fallback) {
        return v == null || v.signum() <= 0 ? fallback : v;
    }

    private static BigDecimal zeroSafe(BigDecimal v) {
        return v == null ? BigDecimal.ZERO : v;
    }
}
