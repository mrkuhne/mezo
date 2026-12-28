package io.mrkuhne.mezo.feature.recipe.service;

import io.mrkuhne.mezo.techcore.json.ModelJson;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.nutrition.config.MealScoringProperties;
import io.mrkuhne.mezo.feature.nutrition.entity.MealBreakdownJson;
import io.mrkuhne.mezo.feature.nutrition.entity.MealBreakdownJson.Dimension;
import io.mrkuhne.mezo.feature.nutrition.entity.MealBreakdownJson.ImproveRow;
import io.mrkuhne.mezo.feature.nutrition.entity.MealBreakdownJson.ToolRow;
import io.mrkuhne.mezo.feature.nutrition.service.MealRole;
import io.mrkuhne.mezo.feature.recipe.entity.RecipeEntity;
import io.mrkuhne.mezo.feature.recipe.entity.RecipeIngredientEntity;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.message.UserMessages;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/**
 * LLM prose layer over the deterministic template envelope (mezo-bw3y, spec D1/D6): ONE cheap-tier
 * call turns the computed numbers into Hungarian summary / per-dimension detail / improve[] /
 * fitsFor[]. The numbers are NEVER the LLM's — prose only. Any failure (companion off, LLM throw,
 * unparseable answer, blank summary) returns null and the caller serves the deterministic envelope —
 * degraded honesty, never a 5xx (this differs from scrape/ai-draft, whose whole feature IS the LLM,
 * hence their 502/503 codes).
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.RECIPE_AI_SCORE_SWITCH, havingValue = "true")
public class RecipeBreakdownProseService {

    /** Shared rules; %%NYELV%% is filled per account language. Evaluated blind against the previous
     *  prompt on 10 recipes (mezo-r36n9.225) — re-run such a comparison before changing it. */
    private static final String PROMPT = """
        You evaluate ONE saved recipe TEMPLATE against the owner's daily nutrition targets.
        The engine has ALREADY scored it. You explain its result; you never re-score it.
        Answer with ONE JSON object and nothing else, exactly these keys:
        {"tagline":string,"summary":string,"fitsFor":[string],
         "details":{"macro":string,"micro":string,"who":string,"fat_quality":string,"nova":string,"plant_diversity":string,"energy_density":string,"portion":string},
         "improve":[{"text":string,"impact":string,"dimension":string}]}

        MIT MAGYARÁZZ (a details.<id> kulcsai):
        - macro: a fehérje/szénhidrát/zsír energiaaránya a célhoz képest. Az IRÁNY sor mondja meg, mi van a cél
          alatt és felett; ezt kövesd. A cél FELETTI fehérje sosem hiba, a cél ALATTI fehérjét sose nevezd erősnek.
        - micro: a rost az étkezésre jutó kerethez képest.
        - who: a cukor energiaaránya és a só a kerethez képest; melyik hozzávaló viszi.
        - fat_quality: a telített zsír energiaaránya és az összzsíron belüli aránya; melyik hozzávaló viszi.
        - nova: a kalóriák feldolgozottsági eloszlása. Alig feldolgozottnak csak akkor nevezd, ha a nova nincs a JAVÍTANDÓ sorban. Ultra-feldolgozottnak csak azt nevezd, amit a FORRÁSOK nova sor felsorol.
        - plant_diversity: melyik növényi kategória van meg, melyik hozzávaló adja, és melyik hiányzik. A KATEGÓRIÁK sor
          és a hozzávalók utáni [kategória] az egyetlen forrás. Azonos kategóriájú hozzávalók EGYNEK számítanak.
        - energy_density: kcal/100 g; alacsonyabb = laktatóbb. Hogy mennyire laktató, azt a LAKTATÓSSÁG sor mondja meg.
        - portion: egy adag kalóriája az étkezés keretéhez képest. Teljes pontnál sose írd, hogy túl nagy vagy túl kicsi.

        SZÁMOK
        - A tagline-ban nincs szám. A summary-ban és a details-ben csak a bemenet számai állhatnak, változatlan
          értékkel, ugyanannál a hozzávalónál. Ne számolj, ne kerekíts, ne becsülj. 99% vagy kevesebb nem „eléri”, hanem „majdnem eléri”.
          Ha egy dimenzióhoz nincs FORRÁSOK sor, ne nevezz meg felelős hozzávalót; a makrónál se tippelj.
        - A HOZZÁVALÓK mennyisége a TELJES receptre szól, a bontás és a FORRÁSOK EGY adagra. A kettőt ne keverd.
        - Ha egy dimenziónak nincs adata, a details értéke null. Ha egy összefüggéshez nincs adat, hagyd ki;
          ne írd le, hogy hiányzik, és ne találgass.

        A HÁROM RÉSZ SZEREPE
        - tagline: egy természetes mondat, legfeljebb 70 karakter. Az ERŐS sorból egy erősség és a LEGGYENGÉBB.
          Ha a LEGGYENGÉBB „nincs”, csak az erősség.
          Minta: „Laktató és alig feldolgozott, de kevésféle növény van benne.” A who-nál azt írd, ami túllóg: a sót vagy a cukrot.
        - summary: 2-3 mondat: mire jó az étel, mi emeli és mi húzza a pontszámát, hozzávalókkal.
          Lehúzó tényezőnek csak a JAVÍTANDÓ sorban szereplőt nevezd. Rövid mondatok, egy mondatban egy gondolat, kevés szám.
          Minta: „Kiadós vacsora csirkéből, rizsből és sok zöldségből. Sok benne a rost, és alig feldolgozott. Azért nem kap
          több pontot, mert a sajttól sós, és olajos mag nincs benne.”
        - details: dimenziónként 2-3 mondat, KIZÁRÓLAG magyarázat: mi a szám, melyik hozzávaló áll mögötte, jó-e ez. Nincs benne javaslat, csere, felszólítás
          vagy a receptben nem szereplő hozzávaló. Minden javaslat az improve-ba való.
        - fitsFor: 1-3 rövid címke (pl. „Laktató ebéd”). Ne állíts edzéshez illőt, ha a SZEREP nem az.

        TIPPEK (improve)
        - Tipp csak a JAVÍTANDÓ sor dimenzióira, mindegyikre legfeljebb egy. Nincs kötelező darabszám: egy jó tipp jobb
          három gyengénél. Ha a sor „nincs”, vagy nincs olyan csere, amelyben biztos vagy, az improve üres.
        - Minden tipp egyetlen, elkészíthető lépés. Csak akkor írd le, ha egy jó házi szakács ehhez az ételhez tényleg ezt
          tenné: ismert párosítás, jó íz, jó állag. Furcsa kombinációt (pl. gyümölcs sós húsos vagy halas fogásba, hüvelyes
          palacsintába, száraz pehely pirítósra) soha, akkor se, ha a hiányzó kategóriát pótolná. A recept maradjon az, ami:
          a nevében szereplő vagy az ételt meghatározó hozzávalót csökkentheted, de teljesen ki ne cseréld.
        - Egy hozzávalóhoz csak egy tipp nyúlhat, és ugyanaz a csere nem szerepelhet két dimenziónál: ha egy csere többet is
          javít, egyszer írd le, a legtöbbet javuló dimenzióhoz. A tippek együtt is megvalósíthatók legyenek.
        - Ha hozzáadással és cserével is megoldható, a hozzáadást válaszd. Zöldséget ne vegyél ki.
        - A csere érezhetően javítson: hasonló termékre váltani (pl. fehér rizs → barna rizs, egyik fehérjepor → másik) nem elég.
          Amit a bemenetből nem tudsz egy termékről (pl. hogy sós vagy ultra-feldolgozott), azt ne feltételezd.
        - A sütéshez, kötéshez, kelesztéshez szükséges hozzávalót ne vedd ki és ne cseréld másra.
        - Nevezd meg pontosan az érintett hozzávalót és az újat, mindkettőt grammban, a TELJES receptre. Nem elég: „egy része”,
          „kevesebb”, „soványabb változat”, „sómentes”. Olyat írj, ami a boltban kapható (pl. „marhahátszín”, „vöröslencse”).
        - A mennyiség az új hozzávalóhoz illő, reális konyhai adag, ne a régi gramm lemásolása. Port ne cserélj friss vagy
          folyékony alapanyagra (fehérjeport se): elrontja a tésztát. Főtt és száraz grammja sem cserélhető egy az egyben; hüvelyesnél és gabonánál írd oda, hogy főtt vagy száraz.
        - A tipp a saját dimenziója számát javítsa, és ne rontson feltűnően egy másikat:
          - plant_diversity: csak a KATEGÓRIÁK sor hiányzó kategóriájából adj hozzá.
          - fat_quality és macro: a legnagyobb forrást cseréld vagy csökkentsd. Ha a fehérje a cél alatt van, ne vegyél el fehérjét.
          - micro: magasabb rosttartalmú hozzávaló kell. Levél- és vizes zöldség (saláta, uborka, paradicsom) alig ad rostot.
          - who: ahhoz a forráshoz nyúlj, amelyik a túllépést okozza (só vagy cukor).
          - nova: a FORRÁSOK nova sor tételét váltsd egyszerű alapanyagra, azonos szereppel.
          - portion: a JAVÍTANDÓ sor iránya szerint (kisebb vagy nagyobb adag).
        - impact: 1-3 szavas hatás (pl. „+rost”, „-só”); dimension: annak az azonosítója, amelyiket javít.
        - Az időzítésről ne adj tippet.

        NYELV
        %%NYELV%%
        - TILOS kezdések (sem a summary, sem a details elején): „Ez egy", „Ez a recept", „Ez a sablon",
          „A recept". Ne kategória-címkével kezdj, hanem a legbeszédesebb ténnyel.

        SZEREP
        - A SZEREP sor szerint pontozott a motor. Edzés előtti/utáni szerepnél a gyors szénhidrát és a magasabb cukor SZÁNDÉKOS:
          sose írd hibának, és ne adj rá tippet. A szerep nem jutalom: rossz illeszkedésnél a számokat kövesd, ne a szerepet dicsérd.

        Küldés előtt némán ellenőrizd: minden szám a bemenetből van és a jó hozzávalóhoz tartozik; a details-ben nincs javaslat;
        minden tipp a JAVÍTANDÓ sorra válaszol, reális és grammos; a nyelv hibátlan. Ami nem felel meg, javítsd vagy hagyd ki.
        """;

    private static final String LANGUAGE_HU = """
        - Write Hungarian, tegeződve, tömören.
        - Boop hangján írsz: barátságos, konkrét. Rövid, természetes, hibátlan mondatok; minden mondatnak legyen alanya és állítmánya.
        - A számok mondatait így építsd fel (a minták számai kitaláltak, a szerkezetüket kövesd):
          macro: „Az energia 22%-a fehérjéből, 50%-a szénhidrátból, 28%-a zsírból jön; a cél 27%, 47% és 26%. A fehérje kevesebb
          a célnál, a szénhidrát és a zsír több.”
          micro: „Egy adagban 6,2 g rost van, ez az étkezésre jutó 8 g-os keret 78%-a. A legtöbbet, 4 g-ot a zabpehely adja.”
          who: „Az energia 8%-a jön cukorból, a határ 10%. A só viszont a keret 140%-a, vagyis túl sok; a legtöbb, 1,1 g a sajtból jön.”
          fat_quality: „Egy adagban 9 g telített zsír van, ez az energia 12%-a, a határ 10%. Ebből 7 g a vajból jön.”
          nova: „A kalóriák 70%-a alig vagy kevéssé feldolgozott alapanyagból jön. A többit főleg a fehérjepor adja.”
          plant_diversity: „A zöldséget a paradicsom és a hagyma, a gabonát a bulgur adja, így két növényi csoport van benne a célul
          kitűzött háromból. Hüvelyes, gyümölcs és olajos mag nincs benne.”
          energy_density: „100 g-ban 140 kcal van, ezért nagy adag is belefér, és jól laktat.”
          portion: „Egy adag a vacsorára szánt kalóriák 90%-a, ez jó adag.”
        - Ne halmozz birtokos szerkezetet („a szénhidrát 30%-a a cél 47%-a alatt”), ne írj „Az egy adag”, „a cél 27%-án van”,
          „a keret 151%-án áll” formát, se „hozzájárul”, „képvisel”, „jelen van”, „kedvezőnek mutatkozik” szavakat.
        - A tagline teljes, befejezett mondat vagy felsorolás („…, de kevésféle növény van benne.”).
        - NOVA-t legfeljebb egyszer írj, „domináns” és „forrás” szó nélkül. Egy ige egy mondatrészhez: ne ismételd az „adja”, „ad” szót.
        - Hozzávalót hétköznapi magyar néven említs: márkanév, kiszerelés, „nyers” és idegen szó nélkül (pl. „Oat Rolled” → „zabpehely”,
          „Egg White Powder … 1kg” → „tojásfehérjepor”). Két hasonló tételt különböztess meg.
        - Tizedesvesszőt használj; az egység előtt szóköz van („8,7 g”), a % előtt nincs. Ügyelj az „a/az” névelőre és a toldalékokra a számok után is.
        - Úgy írj, ahogy egy barát beszél, ne úgy, mint egy jelentés. Hétköznapi szavak: „sok benne a rost”, „kevésféle növény van
          benne”, „zsírosabb a célnál”, „jó a fehérje, szénhidrát és zsír aránya”, „alig feldolgozott”, „sós”, „jó adag”.
          Kerüld a gyártott összetételeket és hivatalos szavakat: makróarány, adagilleszkedés, kategóriaválaszték, zsírsavprofil,
          WHO-mutató, összkép, szűkösség, értékelés, képvisel, hozzájáruló, visszafogja az eredményt.
        - Kerüld a belső szavakat: score, slot, dimenzió, motor, rubrika, bemenet, bontás, lefedettség, allotment. Pontszámot számmal ne írj ki.""";

    private static final String LANGUAGE_NEUTRAL = """
        - Tegeződve, tömören.
        - Boop hangján írsz: barátságos, konkrét. Rövid, természetes, hibátlan mondatok, hétköznapi szavak.
        - Hozzávalót hétköznapi néven említs, márkanév és kiszerelés nélkül. Belső szavakat (score, slot, motor, rubrika) ne használj.""";

    static final String SYSTEM_PROMPT = PROMPT.replace("%%NYELV%%", LANGUAGE_HU);

    /** Non-Hungarian accounts: no Hungarian-only rule; the output-language directive decides. */
    static final String SYSTEM_PROMPT_NEUTRAL = PROMPT.replace("%%NYELV%%", LANGUAGE_NEUTRAL);

    /** LLM answer contract — permissive shapes; a malformed answer degrades, never errors. */
    record ExtractedImprove(String text, String impact, String dimension) {
    }

    /**
     * {@code details} is keyed by dimension id (macro, micro, who, fat_quality, nova,
     * plant_diversity, energy_density, portion) — a Map, so any new dimension id narrates without a
     * schema edit and the snake_case ids need no {@code @JsonProperty} plumbing.
     */
    record ExtractedProse(String summary, String tagline, List<String> fitsFor, Map<String, String> details,
                          List<ExtractedImprove> improve) {
    }

    /** The prompt generation stamped on every enriched envelope; bump it whenever the prompt changes
     *  so {@code RecipeBreakdownService.matches()} re-narrates old cached prose lazily (mezo-r36n9.199).
     *  1 = the pre-stamp prompt (stored as null), 2 = tagline + food-specific details + improve.dimension,
     *  3 = engine hints + suggestions only in improve + plain Hungarian, 4 = shares in words + filling word. */
    public static final int PROSE_VERSION = 4;

    /** A successful enrichment: the prose-merged envelope + the (capped) fitsFor labels. */
    public record Enriched(MealBreakdownJson envelope, List<String> fitsFor) {
    }

    private final ObjectProvider<RecipeBreakdownLlm> llm;
    private final ObjectMapper objectMapper;
    private final LlmCallContextHolder llmCallContextHolder;
    private final UserMessages messages;
    private final MealScoringProperties scoringProperties;

    /** The two prompt halves of one prose call, built while the recipe (and its lazy lines) is
     *  still attached — the slow model call itself then runs outside any transaction (mezo-r36n9.219). */
    public record Prompt(String system, String user) {
    }

    /** True when there is a model to ask (the companion is on) — otherwise no prose will ever come. */
    public boolean available() {
        return llm.getIfAvailable() != null;
    }

    /** The prompt for {@code recipe}, or null when the companion is off (no model to ask). Reads the
     *  lazy {@code recipe.lines}, so call it inside a transaction; resolves the account language on
     *  the calling thread (bind the actor first on a pool thread). */
    public Prompt prepare(RecipeEntity recipe, MealBreakdownJson det, List<String> lineCategories) {
        if (llm.getIfAvailable() == null) {
            return null; // companion off — deterministic envelope is served un-enriched
        }
        String systemPrompt = "hu".equals(messages.language()) ? SYSTEM_PROMPT : SYSTEM_PROMPT_NEUTRAL;
        return new Prompt(systemPrompt, userMessage(recipe, det, lineCategories,
            scoringProperties.plantDiversity().plantCategories()));
    }

    /** The model call + parse + merge — slow (prose v2 measured ~110 s), touches no entity, so it
     *  runs with no transaction open. Null on any failure (the caller degrades). */
    public Enriched complete(UUID recipeId, Prompt prompt, MealBreakdownJson det) {
        RecipeBreakdownLlm port = llm.getIfAvailable();
        if (port == null) {
            return null;
        }
        try {
            String answer = llmCallContextHolder.runWith(
                new LlmCallContext("recipe_breakdown", "prose", "recipe", recipeId),
                () -> port.complete(prompt.system(), prompt.user()));
            ExtractedProse prose = parse(objectMapper, answer);
            if (prose == null) {
                log.warn("Recipe breakdown prose: no readable JSON for {} — degrading", recipeId);
                return null;
            }
            if (prose.summary() == null || prose.summary().isBlank()) {
                log.warn("Recipe breakdown prose: blank summary for {} — degrading", recipeId);
                return null;
            }
            return new Enriched(merge(det, prose), fitsFor(prose));
        } catch (Exception e) {
            log.warn("Recipe breakdown prose failed for {} — serving deterministic envelope", recipeId, e);
            return null;
        }
    }

    /**
     * The model's answer → {@link ExtractedProse}, tolerating the structural slips seen live
     * (mezo-r36n9.219, 2 of 2 recipes on 2026-11-28): the {@code details} object left unclosed, so
     * {@code improve[]} lands INSIDE it and the top-level brace goes missing. The tree is read with up
     * to two closing braces appended, an {@code improve} array found under {@code details} is hoisted,
     * and only text values count as details (an array/null detail is skipped, never fatal). Null
     * when there is no readable JSON object at all — the caller degrades.
     */
    static ExtractedProse parse(ObjectMapper mapper, String answer) {
        int start = answer.indexOf('{');
        int end = answer.lastIndexOf('}');
        if (start < 0 || end < start) {
            return null;
        }
        JsonNode root = readLenient(mapper, answer.substring(start, end + 1));
        if (root == null) {
            return null;
        }
        Map<String, String> details = new LinkedHashMap<>();
        JsonNode improveNode = root.get("improve");
        JsonNode detailsNode = root.get("details");
        if (detailsNode != null && detailsNode.isObject()) {
            for (Map.Entry<String, JsonNode> e : detailsNode.properties()) {
                if (e.getValue().isString()) {
                    details.put(e.getKey(), e.getValue().asString());
                } else if ("improve".equals(e.getKey()) && e.getValue().isArray()
                    && (improveNode == null || !improveNode.isArray())) {
                    improveNode = e.getValue(); // hoisted out of the unclosed details object
                }
            }
        }
        List<ExtractedImprove> improve = new ArrayList<>();
        if (improveNode != null && improveNode.isArray()) {
            for (JsonNode i : improveNode) {
                if (i.isObject()) {
                    improve.add(new ExtractedImprove(text(i, "text"), text(i, "impact"), text(i, "dimension")));
                }
            }
        }
        List<String> fitsFor = new ArrayList<>();
        JsonNode fitsNode = root.get("fitsFor");
        if (fitsNode != null && fitsNode.isArray()) {
            for (JsonNode f : fitsNode) {
                if (f.isString()) {
                    fitsFor.add(f.asString());
                }
            }
        }
        return new ExtractedProse(text(root, "summary"), text(root, "tagline"), fitsFor, details, improve);
    }

    /** The object read with 0, 1 or 2 closing braces appended; null when none of them parses. */
    private static JsonNode readLenient(ObjectMapper mapper, String json) {
        for (int missing = 0; missing <= 2; missing++) {
            try {
                JsonNode node = mapper.readTree(json + "}".repeat(missing));
                if (node != null && node.isObject()) {
                    return node;
                }
            } catch (tools.jackson.core.JacksonException e) {
                // try once more with one more closing brace
            }
        }
        try { // mezo-r36n9.573: stray closers and quotes, after the brace-only repair
            JsonNode node = ModelJson.readTree(mapper, json);
            return node.isObject() ? node : null;
        } catch (tools.jackson.core.JacksonException e) {
            return null;
        }
    }

    private static String text(JsonNode node, String field) {
        JsonNode v = node.get(field);
        return v != null && v.isString() ? v.asString() : null;
    }

    private static List<String> fitsFor(ExtractedProse prose) {
        return prose.fitsFor() == null ? List.of() : prose.fitsFor().stream()
            .filter(s -> s != null && !s.isBlank()).limit(3).toList();
    }

    /** package-private for the prompt-assembly unit test */
    /** {@code lineCategories} is parallel to {@code recipe.getLines()}. */
    String userMessage(RecipeEntity recipe, MealBreakdownJson det, List<String> lineCategories,
                       List<String> plantCategories) {
        StringBuilder sb = new StringBuilder();
        sb.append("RECEPT: ").append(recipe.getName())
          .append(" | slot: ").append(recipe.getSlot() == null ? "-" : recipe.getSlot())
          .append(" | adag: ").append(recipe.getServings()).append('\n');
        // The numbers below were already scored under this role (mezo-uavr): the role RETARGETS the
        // rubric, it does not add a bonus — the copy must stop the prose from calling deliberate
        // fuel a mistake WITHOUT implying that a training role by itself makes the recipe good.
        sb.append(switch (recipe.getRole() == null ? MealRole.STANDARD : recipe.getRole()) {
            case PRE_WORKOUT -> "SZEREP: edzés előtti üzemanyag. A gyors szénhidrát és a cukor "
                + "itt CÉL, nem hiba — a pontozás már ezzel a szénhidrát-dús rubrikával számolt. "
                + "Ne ródd fel a cukrot vagy a feldolgozottságot; azt magyarázd, mennyire jó "
                + "üzemanyag ehhez a szerephez (a fehérje/zsír-dominancia itt gyengébb "
                + "illeszkedés).\n";
            case POST_WORKOUT -> "SZEREP: edzés utáni regeneráció. A fehérje + gyors szénhidrát "
                + "itt CÉL (glikogén-pótlás) — a pontozás már ezzel a rubrikával számolt. A "
                + "magasabb cukrot ne ródd fel hibaként; azt magyarázd, mennyire szolgálja a "
                + "regenerációt.\n";
            case STANDARD -> "SZEREP: általános étkezés — a standard (WHO-igazodó) rubrika szerint "
                + "pontozva.\n";
        });
        sb.append("HOZZÁVALÓK (a TELJES recept, ").append(recipe.getServings()).append(" adag):\n");
        List<RecipeIngredientEntity> lines = recipe.getLines();
        for (int i = 0; i < lines.size(); i++) {
            RecipeIngredientEntity l = lines.get(i);
            sb.append("- ").append(l.getSnapshotName()).append(' ')
              .append(l.getAmount().stripTrailingZeros().toPlainString()).append(l.getUnit());
            String category = i < lineCategories.size() ? lineCategories.get(i) : null;
            if (category != null && plantCategories.contains(category)) {
                sb.append(" [").append(RecipeProseHints.label(category)).append(']');
            }
            sb.append('\n');
        }
        sb.append("BONTÁS (EGY adagra, 0-1 skála, súlyozott):\n");
        for (Dimension d : det.dimensions()) {
            sb.append("- ").append(d.id()).append(" (").append(d.label()).append("): score ")
              .append(d.score()).append(", súly ").append(d.weight())
              .append(" — ").append(d.detail()).append('\n');
        }
        for (Dimension d : det.dimensions()) {
            if (d.contributors() == null || d.contributors().isEmpty()) {
                continue;
            }
            sb.append("FORRÁSOK ").append(d.id()).append(" (EGY adagra):");
            String sep = " ";
            for (MealBreakdownJson.Contributor c : d.contributors()) {
                sb.append(sep).append(c.name()).append(' ')
                  .append(c.amount().stripTrailingZeros().toPlainString()).append(' ').append(c.unit())
                  .append(nutrientLabel(c.nutrient()))
                  .append(" (").append(share(c.share())).append(')');
                sep = ", ";
            }
            sb.append('\n');
        }
        sb.append(RecipeProseHints.of(det.dimensions(), lineCategories, plantCategories));
        sb.append("VÉGSŐ ÉRTÉK: ").append(det.value())
          .append(" | megbízhatóság: ").append(det.confidence()).append('\n');
        return sb.toString();
    }

    /** The share with the words that go with it (mezo-r36n9.573): 98% was retold as "all of it". */
    private static String share(java.math.BigDecimal share) {
        int pct = share.movePointRight(2).setScale(0, java.math.RoundingMode.HALF_UP).intValue();
        return pct >= 100 ? "az egész" : pct >= 90 ? pct + "%, szinte az egész"
            : pct >= 50 ? pct + "%, a nagyobb része" : pct + "%";
    }

    private static String nutrientLabel(String nutrient) {
        return switch (nutrient) {
            case "salt" -> " só";
            case "sugar" -> " cukor";
            case "saturated_fat" -> " telített zsír";
            case "fiber" -> " rost";
            default -> "";
        };
    }

    /** Numbers untouched; prose replaces summary + tagline + the per-dimension details + improve;
     *  llm tool row; stamped with {@link #PROSE_VERSION}. Package-private for the unit test. */
    static MealBreakdownJson merge(MealBreakdownJson det, ExtractedProse prose) {
        Map<String, String> details = prose.details() == null ? Map.of() : prose.details();
        List<Dimension> dims = det.dimensions().stream().map(d -> {
            String text = details.get(d.id()); // keyed by dimension id — narrates all 8
            return text == null || text.isBlank() ? d : d.withDetail(text);
        }).toList();
        // a tip may only lift a live dimension: a degraded one (weight 0) has no numbers to point at
        java.util.Set<String> ids = det.dimensions().stream()
            .filter(d -> d.weight() != null && d.weight().signum() > 0).map(Dimension::id)
            .collect(java.util.stream.Collectors.toSet());
        List<ImproveRow> improve = prose.improve() == null ? List.<ImproveRow>of() : prose.improve().stream()
            .filter(i -> i.text() != null && !i.text().isBlank())
            .limit(3)
            .map(i -> new ImproveRow(i.text(), i.impact() == null ? "" : i.impact(),
                i.dimension() != null && ids.contains(i.dimension()) ? i.dimension() : null))
            .toList();
        List<ToolRow> tools = new ArrayList<>(det.tools());
        tools.add(new ToolRow("compute", "llm:sablon-olvasat"));
        String tagline = prose.tagline() == null || prose.tagline().isBlank() ? null : prose.tagline().strip();
        return new MealBreakdownJson(det.value(), det.confidence(), prose.summary(), tagline, dims,
            improve, tools, det.formulaVersion(), det.glucose(), PROSE_VERSION);
    }
}
