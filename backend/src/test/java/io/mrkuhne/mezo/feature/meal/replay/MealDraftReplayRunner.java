package io.mrkuhne.mezo.feature.meal.replay;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ArrayNode;
import com.fasterxml.jackson.databind.node.ObjectNode;
import io.mrkuhne.mezo.feature.meal.service.MealHabits.HabitStat;
import io.mrkuhne.mezo.feature.meal.service.MealImageDownscaler;
import io.mrkuhne.mezo.feature.meal.service.FoodAliasService.AliasHit;
import io.mrkuhne.mezo.feature.meal.service.MealLineMatcher;
import io.mrkuhne.mezo.feature.meal.service.MealPersonalList;
import io.mrkuhne.mezo.feature.meal.service.MealLineMatcher.MatchOption;
import io.mrkuhne.mezo.feature.meal.service.MealLineMatcher.MatchResult;
import io.mrkuhne.mezo.feature.meal.service.MealLineMatcher.RecipeRef;
import io.mrkuhne.mezo.feature.meal.service.MealLineMatcher.ShelfRef;
import io.mrkuhne.mezo.feature.meal.service.MealRecognition;
import io.mrkuhne.mezo.feature.meal.service.MealRecognition.AmountSource;
import io.mrkuhne.mezo.feature.meal.service.MealRecognition.Recognition;
import io.mrkuhne.mezo.feature.meal.service.MealRecognition.RecognizedItem;
import io.mrkuhne.mezo.feature.pantry.entity.PantryCatalogEntity;
import io.mrkuhne.mezo.feature.pantry.service.PantryMatcher;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.Base64;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import java.util.TreeSet;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/**
 * Replay measurement for the meal-draft pipeline (mezo-r36n9.303, plan Task 6) — NEVER part of CI.
 * Enabled only with {@code -Dmezo.replay.dir=<dir>} (optional smoke knobs {@code -Dmezo.replay.reruns=1 -Dmezo.replay.textCases=2}); plain Java, no Spring context, real OpenAI calls
 * (key from the OPENAI_API_KEY environment variable). The directory holds read-only exports of the owner's
 * data ({@code catalog.json}, {@code recipes.json}, {@code meal_items.json}, {@code drafts.json},
 * {@code photos/<photo_id>.jpg}) and {@code ../sp.txt} (the old catalog prompt, used as-is); outputs
 * ({@code out/cases.csv}, {@code out/summary.md}) stay in that directory — personal data, never committed.
 *
 * <p>Variants: OLD = old catalog prompt at reasoning effort high (production today); NEW-{none,low,medium} =
 * {@link MealRecognition} prompt + strict schema, photo downscaled, then the in-memory deterministic matcher with
 * habits computed from the OTHER saved meals (the evaluated meal excluded), no aliases.
 * Metrics: latency p50/p95, same-photo consistency (share of reruns whose picked-id set equals the majority set),
 * agreement (share of the meal's saved pantry/recipe lines whose id the draft picked), cost from usage tokens.
 */
@EnabledIfSystemProperty(named = "mezo.replay.dir", matches = ".+")
class MealDraftReplayRunner {

    private static final ObjectMapper JSON = new ObjectMapper();
    private static final String MODEL = "gpt-5.6-luna";
    private static final int PHOTO_RERUNS = Integer.getInteger("mezo.replay.reruns", 5);
    private static final int TEXT_CASES = Integer.getInteger("mezo.replay.textCases", 40);
    private static final long TEXT_MATCH_WINDOW_SECONDS = 8 * 60;
    private static final int HABIT_WINDOW_DAYS = 90;
    private static final double USD_INPUT = 0.20;
    private static final double USD_CACHED = 0.02;
    private static final double USD_OUTPUT = 1.20;

    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(20)).build();

    // ---- the exported data -------------------------------------------------------------------------------

    private record SavedItem(String mealId, Instant createdAt, String slot, String photoId, String pantryItemId,
            String recipeId) {
    }

    private record Case(String kind, String caseId, int rerun, String userMessage, byte[] photo,
            Set<String> excludedMeals, Set<String> gold) {
    }

    private record Call(String variant, Case c, long latencyMs, int promptTokens, int cachedTokens,
            int completionTokens, Set<String> picked, Set<String> pickedOrAlt, String slot, String error) {
        double cost() {
            return ((promptTokens - cachedTokens) * USD_INPUT + cachedTokens * USD_CACHED
                    + completionTokens * USD_OUTPUT) / 1_000_000.0;
        }
    }

    private Path dir;
    private String apiKey;
    private String oldPrompt;
    private String newSchema;
    private PantryMatcher matcher;
    private List<ShelfRef> shelf;
    private List<RecipeRef> recipes;
    private Map<String, String> shelfIdByCatalogId;
    private List<SavedItem> saved;
    private Map<UUID, MealPersonalList.Food> foods;
    private String catalogSection;

    @Test
    void replay() throws Exception {
        dir = Path.of(System.getProperty("mezo.replay.dir"));
        apiKey = System.getenv("OPENAI_API_KEY");
        if (apiKey == null || apiKey.isBlank()) {
            throw new IllegalStateException("OPENAI_API_KEY is not set");
        }
        oldPrompt = Files.readString(dir.resolveSibling("sp.txt"));
        newSchema = Files.readString(Path.of("src/main/resources/llm-schema/meal_draft.json"));
        load();

        List<Case> photoCases = photoCases();
        List<Case> textCases = textCases();
        System.out.printf("replay: %d photos x %d reruns, %d text cases%n",
                photoCases.size() / PHOTO_RERUNS, PHOTO_RERUNS, textCases.size());

        List<Call> calls = new ArrayList<>();
        List<String> variants = new ArrayList<>(List.of(System.getProperty("mezo.replay.variants", "OLD,NEW-none,NEW-low,NEW-medium").split(",")));
        for (String variant : variants) {
            for (Case c : concat(photoCases, textCases)) {
                Call call = run(variant, c);
                calls.add(call);
                System.out.printf("%s %s %s#%d %dms picked=%d/%d %s%n", variant, c.kind(), c.caseId().substring(0, 6),
                        c.rerun(), call.latencyMs(), hits(call), c.gold().size(), call.error() == null ? "" : call.error());
            }
            writeOutputs(calls); // after each variant, so a crash keeps what was measured
        }
        System.out.println("replay: done -> " + dir.resolve("out"));
    }

    private static <T> List<T> concat(List<T> a, List<T> b) {
        List<T> out = new ArrayList<>(a);
        out.addAll(b);
        return out;
    }

    // ---- loading + cases ---------------------------------------------------------------------------------

    private void load() throws Exception {
        List<PantryCatalogEntity> rows = new ArrayList<>();
        Set<UUID> shelfCatalogIds = new HashSet<>();
        shelf = new ArrayList<>();
        shelfIdByCatalogId = new HashMap<>();
        foods = new HashMap<>();
        for (JsonNode n : JSON.readTree(dir.resolve("catalog.json").toFile())) {
            PantryCatalogEntity e = new PantryCatalogEntity();
            e.setId(UUID.fromString(n.get("id").asText()));
            e.setName(n.get("name").asText());
            e.setBrand(text(n, "brand"));
            e.setKind(n.hasNonNull("kind") ? n.get("kind").asText() : "food");
            rows.add(e);
            if (n.path("on_shelf").asBoolean(false) && n.hasNonNull("pantry_item_id")) {
                shelfCatalogIds.add(e.getId());
                shelf.add(new ShelfRef(UUID.fromString(n.get("pantry_item_id").asText()), e.getId(), e.getName()));
                shelfIdByCatalogId.put(e.getId().toString(), n.get("pantry_item_id").asText());
                UUID shelfId = UUID.fromString(n.get("pantry_item_id").asText());
                foods.put(shelfId, new MealPersonalList.Food(shelfId, null, e.getName(),
                        n.path("serving_amount").asText("100") + " " + n.path("serving_unit").asText("g")));
            }
        }
        matcher = PantryMatcher.of(rows, shelfCatalogIds);
        List<String> catalogLines = new ArrayList<>();
        for (JsonNode n : JSON.readTree(dir.resolve("catalog.json").toFile())) {
            if (n.path("on_shelf").asBoolean(false) && n.hasNonNull("pantry_item_id")) {
                catalogLines.add(n.get("name").asText() + "\u0000" + n.get("pantry_item_id").asText() + " | " + n.get("name").asText()
                        + " | " + (n.hasNonNull("brand") ? n.get("brand").asText() : "-") + " | "
                        + n.path("serving_amount").asText("100") + " " + n.path("serving_unit").asText("g") + "\n");
            }
        }
        catalogLines.sort(String::compareTo);
        StringBuilder cs = new StringBuilder("PANTRY CATALOG (id | name | brand | serving):\n");
        catalogLines.forEach(l -> cs.append(l.substring(l.indexOf('\u0000') + 1)));
        cs.append("\nRECIPES (id | name):\n");
        for (JsonNode n : JSON.readTree(dir.resolve("recipes.json").toFile())) {
            cs.append(n.get("id").asText()).append(" | ").append(n.get("name").asText()).append('\n');
        }
        catalogSection = cs.toString();
        recipes = new ArrayList<>();
        for (JsonNode n : JSON.readTree(dir.resolve("recipes.json").toFile())) {
            UUID rid = UUID.fromString(n.get("id").asText());
            recipes.add(new RecipeRef(rid, n.get("name").asText()));
            foods.put(rid, new MealPersonalList.Food(null, rid, n.get("name").asText(), "1 adag"));
        }
        saved = new ArrayList<>();
        for (JsonNode n : JSON.readTree(dir.resolve("meal_items.json").toFile())) {
            saved.add(new SavedItem(n.get("meal_id").asText(), OffsetDateTime.parse(n.get("created_at").asText()).toInstant(),
                    text(n, "slot"), text(n, "photo_id"), text(n, "pantry_item_id"), text(n, "recipe_id")));
        }
    }

    private static String text(JsonNode n, String field) {
        return n.hasNonNull(field) ? n.get(field).asText() : null;
    }

    /** The saved pantry/recipe ids of the given meals — what the draft should have picked. */
    private Set<String> goldOf(Set<String> mealIds) {
        Set<String> gold = new TreeSet<>();
        for (SavedItem i : saved) {
            if (!mealIds.contains(i.mealId())) {
                continue;
            }
            if (i.recipeId() != null && i.pantryItemId() == null) {
                gold.add(i.recipeId());
            } else if (i.pantryItemId() != null && i.recipeId() == null) {
                gold.add(i.pantryItemId());
            }
        }
        return gold;
    }

    private List<Case> photoCases() throws Exception {
        List<Case> out = new ArrayList<>();
        try (var files = Files.list(dir.resolve("photos"))) {
            for (Path p : files.filter(f -> f.toString().endsWith(".jpg")).sorted().toList()) {
                String photoId = p.getFileName().toString().replace(".jpg", "");
                Set<String> meals = new LinkedHashSet<>();
                saved.stream().filter(i -> photoId.equals(i.photoId())).forEach(i -> meals.add(i.mealId()));
                if (meals.isEmpty()) {
                    continue;
                }
                byte[] bytes = Files.readAllBytes(p);
                for (int r = 1; r <= PHOTO_RERUNS; r++) {
                    out.add(new Case("photo", photoId, r, "", bytes, meals, goldOf(meals)));
                }
            }
        }
        return out;
    }

    /** The last {@value #TEXT_CASES} text drafts that have a saved meal within 8 minutes after them. */
    private List<Case> textCases() throws Exception {
        Map<String, Instant> mealStart = new LinkedHashMap<>();
        saved.forEach(i -> mealStart.merge(i.mealId(), i.createdAt(), (a, b) -> a.isBefore(b) ? a : b));
        List<Case> all = new ArrayList<>();
        int idx = 0;
        for (JsonNode n : JSON.readTree(dir.resolve("drafts.json").toFile())) {
            idx++;
            String message = n.path("user_message").asText("");
            if (!"text".equals(n.path("operation").asText()) || message.isBlank()) {
                continue;
            }
            Instant at = OffsetDateTime.parse(n.get("created_at").asText()).toInstant();
            String best = null;
            long bestGap = Long.MAX_VALUE;
            for (var e : mealStart.entrySet()) {
                long gap = Duration.between(at, e.getValue()).getSeconds();
                if (gap >= 0 && gap <= TEXT_MATCH_WINDOW_SECONDS && gap < bestGap) {
                    best = e.getKey();
                    bestGap = gap;
                }
            }
            if (best != null) {
                Set<String> meals = Set.of(best);
                all.add(new Case("text", UUID.nameUUIDFromBytes(("d" + idx).getBytes(StandardCharsets.UTF_8)).toString(),
                        1, message, null, meals, goldOf(meals)));
            }
        }
        return all.size() <= TEXT_CASES ? all : all.subList(all.size() - TEXT_CASES, all.size());
    }

    // ---- one call ----------------------------------------------------------------------------------------

    private Call run(String variant, Case c) {
        try {
            boolean old = variant.startsWith("OLD");
            boolean hybrid = variant.startsWith("HYB-");
            boolean personalList = variant.startsWith("NEWP-") || hybrid;
            List<MealPersonalList.Entry> personal = personalList
                    ? MealPersonalList.top(habits(c.excludedMeals(), null), foods, MealPersonalList.LIMIT) : List.of();
            String effort = variant.equals("OLD") ? "high"
                    : old ? variant.split("-")[1] : variant.substring(variant.indexOf('-') + 1);
            ObjectNode body = JSON.createObjectNode();
            body.put("model", MODEL);
            body.put("reasoning_effort", effort);
            ArrayNode messages = body.putArray("messages");
            messages.addObject().put("role", "system").put("content", old ? oldPrompt : hybrid
                    ? MealRecognition.hybridPrompt(catalogSection, MealPersonalList.promptSection(personal), true)
                    : MealRecognition.systemPrompt(MealPersonalList.promptSection(personal), true));
            ObjectNode user = messages.addObject().put("role", "user");
            if (c.photo() != null) {
                byte[] bytes = old && !variant.endsWith("-1024") ? c.photo() : MealImageDownscaler.downscale(c.photo());
                ArrayNode parts = user.putArray("content");
                if (!c.userMessage().isBlank()) {
                    parts.addObject().put("type", "text").put("text", c.userMessage());
                }
                parts.addObject().put("type", "image_url").putObject("image_url")
                        .put("url", "data:image/jpeg;base64," + Base64.getEncoder().encodeToString(bytes));
            } else {
                user.put("content", c.userMessage());
            }
            if (!old) {
                ObjectNode format = body.putObject("response_format");
                format.put("type", "json_schema");
                ObjectNode schema = format.putObject("json_schema");
                schema.put("name", "meal_draft");
                schema.put("strict", true);
                schema.set("schema", JSON.readTree(newSchema));
            }

            long t0 = System.nanoTime();
            JsonNode res = post(body);
            long ms = (System.nanoTime() - t0) / 1_000_000;
            String answer = res.at("/choices/0/message/content").asText();
            Path answers = Files.createDirectories(dir.resolve("out").resolve("answers")); // lets the matcher be re-tuned offline
            Files.writeString(answers.resolve(variant + "_" + c.caseId() + "_" + c.rerun() + ".json"), answer);
            int prompt = res.at("/usage/prompt_tokens").asInt();
            int cached = res.at("/usage/prompt_tokens_details/cached_tokens").asInt();
            int completion = res.at("/usage/completion_tokens").asInt();

            Set<String> picked = new TreeSet<>();
            Set<String> pickedOrAlt = new TreeSet<>();
            String slot = "snack";
            if (old) {
                String json = answer.substring(answer.indexOf('{'), answer.lastIndexOf('}') + 1);
                JsonNode root = JSON.readTree(json);
                for (JsonNode item : root.path("items")) {
                    addIf(picked, item.path("pantryItemId"));
                    addIf(picked, item.path("recipeId"));
                }
                pickedOrAlt.addAll(picked);
            } else {
                Recognition rec = MealRecognition.parse(answer);
                slot = rec.slot() != null ? rec.slot() : "snack";
                Map<UUID, HabitStat> habits = habits(c.excludedMeals(), slot);
                for (RecognizedItem item : rec.items()) {
                    MatchResult m = matchItem(item, habits, MealPersonalList.byCode(personal));
                    if (m.pick() != null) {
                        picked.add(idOf(m.pick()));
                        pickedOrAlt.add(idOf(m.pick()));
                        m.alternatives().stream().filter(a -> !a.isEstimate()).forEach(a -> pickedOrAlt.add(idOf(a)));
                    }
                }
            }
            return new Call(variant, c, ms, prompt, cached, completion, picked, pickedOrAlt, slot, null);
        } catch (Exception e) {
            String msg = String.valueOf(e.getMessage()).replaceAll("[\\r\\n,\"]+", " ");
            return new Call(variant, c, 0, 0, 0, 0, Set.of(), Set.of(), "", e.getClass().getSimpleName() + ": "
                    + msg.substring(0, Math.min(120, msg.length())));
        }
    }

    /** The production matching: validated claim (code / id) after learned aliases (none in the replay), then the matcher. */
    private MatchResult matchItem(RecognizedItem item, Map<UUID, HabitStat> habits,
            Map<Integer, MealPersonalList.Entry> codes) {
        MealLineMatcher.Claim claim = MealLineMatcher.validClaim(item, codes, shelf, recipes);
        return MealLineMatcher.matchClaimed(item, List.of(), claim, MealLineMatcher.shortlist(matcher, item), habits,
                recipes, shelf);
    }

    private static void addIf(Set<String> into, JsonNode id) {
        if (id.isTextual() && !id.asText().isBlank()) {
            into.add(id.asText());
        }
    }

    /** Shelf row id (what a saved line stores), else the catalog id of a food not on the shelf, else the recipe id. */
    private String idOf(MatchOption o) {
        if (o.recipeId() != null) {
            return o.recipeId().toString();
        }
        if (o.pantryItemId() != null) {
            return o.pantryItemId().toString();
        }
        String shelfId = shelfIdByCatalogId.get(String.valueOf(o.catalogId()));
        return shelfId != null ? shelfId : String.valueOf(o.catalogId());
    }

    /** Habits from every saved meal EXCEPT the evaluated one(s), last 90 days before the newest saved line. */
    private Map<UUID, HabitStat> habits(Set<String> excludedMeals, String slot) {
        Instant newest = saved.stream().map(SavedItem::createdAt).max(Comparator.naturalOrder()).orElse(Instant.now());
        Instant since = newest.minus(Duration.ofDays(HABIT_WINDOW_DAYS));
        Map<UUID, HabitStat> out = new HashMap<>();
        for (SavedItem i : saved) {
            if (excludedMeals.contains(i.mealId()) || i.createdAt().isBefore(since)) {
                continue;
            }
            String id = i.recipeId() != null && i.pantryItemId() == null ? i.recipeId()
                    : i.pantryItemId() != null && i.recipeId() == null ? i.pantryItemId() : null;
            if (id == null) {
                continue;
            }
            boolean inSlot = slot != null && slot.equals(i.slot());
            out.merge(UUID.fromString(id), new HabitStat(1, i.createdAt(), inSlot ? 1 : 0),
                    (a, b) -> new HabitStat(a.logs() + 1, a.lastLoggedAt().isAfter(b.lastLoggedAt())
                            ? a.lastLoggedAt() : b.lastLoggedAt(), a.logsInSlot() + b.logsInSlot()));
        }
        return out;
    }

    private JsonNode post(ObjectNode body) throws Exception {
        String payload = JSON.writeValueAsString(body);
        Exception last = null;
        for (int attempt = 1; attempt <= 4; attempt++) {
            try {
                HttpRequest req = HttpRequest.newBuilder(URI.create("https://api.openai.com/v1/chat/completions"))
                        .timeout(Duration.ofSeconds(180)).header("Authorization", "Bearer " + apiKey)
                        .header("Content-Type", "application/json")
                        .POST(HttpRequest.BodyPublishers.ofString(payload)).build();
                // the clock of the caller runs around post(): a retried call counts its whole wait, like the phone's
                HttpResponse<String> res = http.send(req, HttpResponse.BodyHandlers.ofString());
                if (res.statusCode() == 429 || res.statusCode() >= 500) {
                    last = new IllegalStateException("HTTP " + res.statusCode());
                    Thread.sleep(2000L * attempt * attempt);
                    continue;
                }
                if (res.statusCode() != 200) {
                    throw new IllegalStateException("HTTP " + res.statusCode() + " " + res.body());
                }
                return JSON.readTree(res.body());
            } catch (java.io.IOException e) {
                last = e;
                Thread.sleep(2000L * attempt);
            }
        }
        throw last;
    }

    // ---- metrics + output --------------------------------------------------------------------------------

    private static int hits(Call c) {
        Set<String> h = new HashSet<>(c.c().gold());
        h.retainAll(c.picked());
        return h.size();
    }

    private static int hitsWithAlternatives(Call c) {
        Set<String> h = new HashSet<>(c.c().gold());
        h.retainAll(c.pickedOrAlt());
        return h.size();
    }

    private static long percentile(List<Long> sorted, double p) {
        if (sorted.isEmpty()) {
            return 0;
        }
        int idx = (int) Math.min(sorted.size() - 1, Math.max(0, Math.ceil(p * sorted.size()) - 1));
        return sorted.get(idx);
    }

    private void writeOutputs(List<Call> calls) throws Exception {
        Path out = dir.resolve("out");
        Files.createDirectories(out);
        StringBuilder csv = new StringBuilder("variant,kind,case,rerun,latency_ms,prompt_tokens,cached_tokens,"
                + "completion_tokens,cost_usd,slot,n_gold,hits,hits_with_alternatives,n_picked,picked_ids,error\n");
        for (Call c : calls) {
            csv.append(String.join(",", c.variant(), c.c().kind(), c.c().caseId(), "" + c.c().rerun(), "" + c.latencyMs(),
                    "" + c.promptTokens(), "" + c.cachedTokens(), "" + c.completionTokens(),
                    String.format(Locale.ROOT, "%.5f", c.cost()), c.slot(), "" + c.c().gold().size(), "" + hits(c),
                    "" + hitsWithAlternatives(c), "" + c.picked().size(), "\"" + String.join(" ", c.picked()) + "\"",
                    c.error() == null ? "" : c.error())).append('\n');
        }
        Files.writeString(out.resolve("cases" + System.getProperty("mezo.replay.tag", "") + ".csv"), csv);

        StringBuilder md = new StringBuilder("# Meal draft replay\n\n");
        md.append("Ship criteria: p95 <= 12000 ms, same-photo consistency >= 90 %, agreement >= OLD.\n\n");
        md.append("| variant | calls (ok/err) | p50 ms | p95 ms | photo p95 ms | consistency | per-line consistency | agreement | agreement incl. alternatives | cost / call USD | total USD |\n");
        md.append("|---|---|---|---|---|---|---|---|---|---|---|\n");
        Map<String, List<Call>> byVariant = new LinkedHashMap<>();
        calls.forEach(c -> byVariant.computeIfAbsent(c.variant(), k -> new ArrayList<>()).add(c));
        for (var e : byVariant.entrySet()) {
            List<Call> ok = e.getValue().stream().filter(c -> c.error() == null).toList();
            List<Long> lat = ok.stream().map(Call::latencyMs).sorted().toList();
            List<Long> photoLat = ok.stream().filter(c -> c.c().kind().equals("photo")).map(Call::latencyMs).sorted().toList();
            int gold = ok.stream().mapToInt(c -> c.c().gold().size()).sum();
            int hit = ok.stream().mapToInt(MealDraftReplayRunner::hits).sum();
            int hitAlt = ok.stream().mapToInt(MealDraftReplayRunner::hitsWithAlternatives).sum();
            double cost = ok.stream().mapToDouble(Call::cost).sum();
            md.append(String.format(Locale.ROOT, "| %s | %d/%d | %d | %d | %d | %s | %s | %s | %s | %.4f | %.3f |%n", e.getKey(),
                    ok.size(), e.getValue().size() - ok.size(), percentile(lat, 0.5), percentile(lat, 0.95),
                    percentile(photoLat, 0.95), pct(consistency(ok), 1), pct(lineConsistency(ok), 1), pct(hit, gold), pct(hitAlt, gold),
                    ok.isEmpty() ? 0 : cost / ok.size(), cost));
        }
        md.append("\nConsistency = share of photo reruns whose picked pantry/recipe id set equals the majority set of "
                + "its photo. Agreement = saved pantry/recipe lines (both counted per meal, estimates excluded) whose id "
                + "the draft picked; text cases and photos pooled. NEW matcher runs without learned aliases; habits "
                + "come from all other saved meals.\n");
        Files.writeString(out.resolve("summary" + System.getProperty("mezo.replay.tag", "") + ".md"), md.toString());
    }

    /** Photo reruns only: returns the share (0..1) packed as a fraction string input for {@link #pct}. */
    private static double[] consistency(List<Call> ok) {
        Map<String, List<Set<String>>> byPhoto = new LinkedHashMap<>();
        ok.stream().filter(c -> c.c().kind().equals("photo"))
                .forEach(c -> byPhoto.computeIfAbsent(c.c().caseId(), k -> new ArrayList<>()).add(c.picked()));
        int agree = 0;
        int total = 0;
        for (List<Set<String>> sets : byPhoto.values()) {
            Map<Set<String>, Integer> freq = new HashMap<>();
            sets.forEach(s -> freq.merge(s, 1, Integer::sum));
            agree += freq.values().stream().max(Integer::compare).orElse(0);
            total += sets.size();
        }
        return new double[] {agree, total};
    }

    private static String pct(double[] frac, int unused) {
        return frac[1] == 0 ? "n/a" : String.format(Locale.ROOT, "%.0f %%", 100.0 * frac[0] / frac[1]);
    }

    private static String pct(int num, int den) {
        return den == 0 ? "n/a" : String.format(Locale.ROOT, "%.0f %%", 100.0 * num / den);
    }

    // ---- offline re-scoring of saved answers (no API spend) ----------------------------------------------

    /** Re-scores {@code out/answers/} with the CURRENT matcher: {@code -Dmezo.replay.dir=<dir> -Dmezo.replay.rescore=true}. */
    @Test
    @EnabledIfSystemProperty(named = "mezo.replay.rescore", matches = "true")
    void rescore() throws Exception {
        dir = Path.of(System.getProperty("mezo.replay.dir"));
        load();
        List<Case> cases = concat(photoCases(), textCases());
        Set<String> reachable = new HashSet<>(shelfIdByCatalogId.values());
        recipes.forEach(r -> reachable.add(r.id().toString()));
        StringBuilder md = new StringBuilder("| variant | whole-set consistency | per-line consistency | agreement | incl. alternatives |\n|---|---|---|---|---|\n");
        StringBuilder miss = new StringBuilder();
        for (String variant : System.getProperty("mezo.replay.variants", "NEW-none,NEW-low,NEW-medium").split(",")) {
            List<Call> calls = new ArrayList<>();
            Map<String, Integer> kinds = new LinkedHashMap<>();
            for (Case c : cases) {
                Path f = dir.resolve("out/answers").resolve(variant + "_" + c.caseId() + "_" + c.rerun() + ".json");
                if (!Files.exists(f)) {
                    continue;
                }
                if (variant.startsWith("OLD")) {
                    // Hybrid sketch: the old catalog-prompt answer, every id validated against his shelf / recipes; an
                    // invalid or missing id falls back to the deterministic matcher on the said name.
                    try {
                        calls.add(hybrid(variant, c, JSON.readTree(extractJson(Files.readString(f)))));
                    } catch (Exception e) {
                        // an unparseable answer is a failed call, as in the live table: not scored
                    }
                    continue;
                }
                Recognition rec = MealRecognition.parse(Files.readString(f));
                String slot = rec.slot() != null ? rec.slot() : "snack";
                Map<UUID, HabitStat> habits = habits(c.excludedMeals(), slot);
                Set<String> picked = new TreeSet<>();
                Set<String> pickedOrAlt = new TreeSet<>();
                Set<String> inShortlist = new HashSet<>();
                for (RecognizedItem item : rec.items()) {
                    var shortlist = MealLineMatcher.shortlist(matcher, item);
                    shortlist.forEach(sc -> inShortlist.add(shelfIdByCatalogId.getOrDefault(sc.food().getId().toString(), sc.food().getId().toString())));
                    MatchResult m = matchItem(item, habits, MealPersonalList.byCode(
                            variant.startsWith("NEWP-") || variant.startsWith("HYB-") ? MealPersonalList.top(habits(c.excludedMeals(), null), foods,
                                    MealPersonalList.LIMIT) : List.of()));
                    for (RecipeRef r : recipes) {
                        if (item.searchTerms() != null && PantryMatcher.score(item.name(), r.name()) > 0) {
                            inShortlist.add(r.id().toString());
                        }
                    }
                    if (m.pick() != null) {
                        picked.add(idOf(m.pick()));
                        pickedOrAlt.add(idOf(m.pick()));
                        m.alternatives().stream().filter(a -> !a.isEstimate()).forEach(a -> pickedOrAlt.add(idOf(a)));
                    }
                }
                calls.add(new Call(variant, c, 0, 0, 0, 0, picked, pickedOrAlt, slot, null));
                for (String g : c.gold()) {
                    String kind = !reachable.contains(g) ? "A not on shelf/recipes"
                            : picked.contains(g) ? "B hit"
                            : pickedOrAlt.contains(g) ? "C in alternatives"
                            : inShortlist.contains(g) ? "D shortlisted, lost the ranking" : "E never shortlisted (naming)";
                    kinds.merge(kind, 1, Integer::sum);
                }
            }
            int gold = calls.stream().mapToInt(c -> c.c().gold().size()).sum();
            double[] cons = consistency(calls);
            md.append(String.format(Locale.ROOT, "| %s | %s | %s | %s | %s |%n", variant, pct(cons, 1),
                    pct(lineConsistency(calls), 1), pct(calls.stream().mapToInt(MealDraftReplayRunner::hits).sum(), gold),
                    pct(calls.stream().mapToInt(MealDraftReplayRunner::hitsWithAlternatives).sum(), gold)));
            miss.append(variant).append(" gold lines by outcome: ").append(new TreeMap<>(kinds)).append('\n');
        }
        Files.createDirectories(dir.resolve("out"));
        Files.writeString(dir.resolve("out/rescore.md"), md + "\n" + miss);
        System.out.println(md + "\n" + miss);
    }

    private static String extractJson(String answer) {
        return answer.substring(answer.indexOf('{'), answer.lastIndexOf('}') + 1);
    }

    private Call hybrid(String variant, Case c, JsonNode root) {
        Set<String> valid = new HashSet<>(shelfIdByCatalogId.values());
        recipes.forEach(r -> valid.add(r.id().toString()));
        String slot = root.path("slot").asText("snack");
        Map<UUID, HabitStat> habits = habits(c.excludedMeals(), slot);
        Set<String> picked = new TreeSet<>();
        Set<String> pickedOrAlt = new TreeSet<>();
        for (JsonNode item : root.path("items")) {
            String id = item.path("pantryItemId").isTextual() ? item.path("pantryItemId").asText()
                    : item.path("recipeId").isTextual() ? item.path("recipeId").asText() : null;
            if (id != null && valid.contains(id)) {
                picked.add(id);
                pickedOrAlt.add(id);
                continue;
            }
            RecognizedItem said = new RecognizedItem(item.path("name").asText(""), List.of(), null, null,
                    AmountSource.ESTIMATED, null, null, null, null, null, null, null, null);
            if (said.name().isBlank()) {
                continue;
            }
            MatchResult m = matchItem(said, habits, Map.of());
            if (m.pick() != null) {
                picked.add(idOf(m.pick()));
                pickedOrAlt.add(idOf(m.pick()));
                m.alternatives().stream().filter(a -> !a.isEstimate()).forEach(a -> pickedOrAlt.add(idOf(a)));
            }
        }
        return new Call(variant, c, 0, 0, 0, 0, picked, pickedOrAlt, slot, null);
    }

    /** Per-line: over every (rerun, picked id) of a photo, the share of that photo's reruns that also picked the id. */
    private static double[] lineConsistency(List<Call> calls) {
        Map<String, List<Set<String>>> byPhoto = new LinkedHashMap<>();
        calls.stream().filter(c -> c.c().kind().equals("photo"))
                .forEach(c -> byPhoto.computeIfAbsent(c.c().caseId(), k -> new ArrayList<>()).add(c.picked()));
        double sum = 0;
        double n = 0;
        for (List<Set<String>> sets : byPhoto.values()) {
            for (Set<String> set : sets) {
                for (String id : set) {
                    sum += sets.stream().filter(x -> x.contains(id)).count() / (double) sets.size();
                    n++;
                }
            }
        }
        return new double[] {sum, n};
    }
}
