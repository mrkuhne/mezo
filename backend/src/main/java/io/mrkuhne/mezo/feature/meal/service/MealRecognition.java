package io.mrkuhne.mezo.feature.meal.service;

import com.fasterxml.jackson.databind.DeserializationFeature;
import com.fasterxml.jackson.databind.ObjectMapper;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.math.BigDecimal;
import java.util.List;
import org.springframework.http.HttpStatus;

/**
 * Stage 1 of the meal draft (mezo-r36n9.303): the catalog-free RECOGNITION call. The model only says what is on
 * the plate / in the text and how much — it never sees the owner's pantry, so it cannot pick (or invent) an id.
 * Matching against his shelf is the deterministic stage 2 ({@link MealLineMatcher}). Pure and Spring-free.
 */
public final class MealRecognition {

    /** Whether the amount came from the owner's words or from the model's own look at the photo. */
    public enum AmountSource { STATED, ESTIMATED }

    /** One recognized food. Macros are the model's estimate for {@code amount} — a fallback, never used for a matched line. */
    public record RecognizedItem(String name, List<String> searchTerms, BigDecimal amount, String unit,
            AmountSource amountSource, BigDecimal kcal, BigDecimal proteinG, BigDecimal carbsG,
            BigDecimal fatG, BigDecimal fiberG, BigDecimal sugarG, BigDecimal saltG, BigDecimal saturatedFatG,
            Integer code, String pantryItemId, String recipeId) {

        /** Without a catalog id / recipe id claim. */
        public RecognizedItem(String name, List<String> searchTerms, BigDecimal amount, String unit,
                AmountSource amountSource, BigDecimal kcal, BigDecimal proteinG, BigDecimal carbsG,
                BigDecimal fatG, BigDecimal fiberG, BigDecimal sugarG, BigDecimal saltG, BigDecimal saturatedFatG,
                Integer code) {
            this(name, searchTerms, amount, unit, amountSource, kcal, proteinG, carbsG, fatG, fiberG, sugarG, saltG,
                saturatedFatG, code, null, null);
        }

        /** Without a personal-list code. */
        public RecognizedItem(String name, List<String> searchTerms, BigDecimal amount, String unit,
                AmountSource amountSource, BigDecimal kcal, BigDecimal proteinG, BigDecimal carbsG,
                BigDecimal fatG, BigDecimal fiberG, BigDecimal sugarG, BigDecimal saltG, BigDecimal saturatedFatG) {
            this(name, searchTerms, amount, unit, amountSource, kcal, proteinG, carbsG, fatG, fiberG, sugarG, saltG,
                saturatedFatG, null, null, null);
        }
    }

    public record Recognition(String slot, String title, String note, List<RecognizedItem> items) {
    }

    static final int MAX_SEARCH_TERMS = 4;

    static final String SYSTEM_PROMPT = """
        You recognize ONE meal from Hungarian free text and/or a food photo. You do not know the user's
        pantry: you only say what the foods are and how much of each there is.
        Answer with ONE JSON object and nothing else, exactly these keys:
        {"slot":"breakfast"|"lunch"|"dinner"|"snack","title":string|null,"note":string|null,
         "items":[{"name":string,"searchTerms":[string],"amount":number,"unit":string,
                   "amountSource":"stated"|"estimated",
                   "kcal":number,"proteinG":number,"carbsG":number,"fatG":number,
                   "fiberG":number|null,"sugarG":number|null,"saltG":number|null,
                   "saturatedFatG":number|null,"code":integer|null}]}
        Rules:
        - name: the food in plain Hungarian, as the user would say it ("alma", "rozskenyér", "protein müzli").
        - searchTerms: 0-4 short Hungarian synonyms, generic names and brand words read from the packaging
          or the text, to look the food up on the user's shelf ("protein müzli", "Paldy"). Empty when the
          name says it all.
        - amountSource: "stated" when the user's text gives the quantity (or a count such as "2 tojás"),
          "estimated" when you judged it from the photo.
        - amount + unit: a realistic quantity in a common unit (g, ml, db, szelet, ...). Convert spoken
          measures (dl, bögre, marék, szelet) into g, ml or db yourself.
        - ALWAYS fill name + kcal/proteinG/carbsG/fatG as your estimate for the stated amount (a fallback only).
        - ALSO estimate fiberG/sugarG/saltG/saturatedFatG in GRAMS for the stated amount — these
          drive the fiber, WHO and fat-quality scores. saturatedFatG especially: for eggs, bacon,
          cheese, butter, coconut and fatty meat it is a large share of fatG, and omitting it
          made those meals score as if they had none. Use null ONLY when you genuinely cannot
          estimate the value; never write 0 to mean "unknown".
        - code: the number of the matching line of the PERSONAL LIST (the user's own foods, given below the rules)
          when the food is plausibly that item (the same food in the user's usual brand or form); otherwise null.
          A whole plate that looks like a listed recipe is ONE item carrying that recipe's code. Always null when
          no personal list is given. Never invent a number.
        - Nothing edible recognized: "items":[].
        - title: short Hungarian meal title; note: only genuinely useful remarks, else null.
        """;

    private static final String SYSTEM_PROMPT_NEUTRAL = SYSTEM_PROMPT
        .replace("from Hungarian free text", "from free text")
        .replace("in plain Hungarian", "in plain language")
        .replace("short Hungarian synonyms", "short synonyms")
        .replace("short Hungarian meal title", "short meal title");

    private static final ObjectMapper MAPPER = new ObjectMapper()
        .configure(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES, false);

    private MealRecognition() {
    }

    /** The catalog-free prompt (Hungarian account). */
    public static String systemPrompt() {
        return SYSTEM_PROMPT;
    }

    /** Same prompt with nothing asking for Hungarian, so the appended output-language directive cannot fight it. */
    public static String systemPromptNeutral() {
        return SYSTEM_PROMPT_NEUTRAL;
    }

    private static final String HYBRID_PROMPT = SYSTEM_PROMPT
        .replace("\"saturatedFatG\":number|null,\"code\":integer|null}]}",
            "\"saturatedFatG\":number|null,\"code\":integer|null,\"pantryItemId\":string|null,\"recipeId\":string|null}]}")
        .replace("- Nothing edible recognized", """
        - pantryItemId / recipeId: when the food is clearly the same item as a line of the PANTRY CATALOG or the
          RECIPES below, copy its EXACT id; otherwise null. NEVER invent or alter an id. When the food is also on
          the PERSONAL LIST, give the code as well. The server checks every id and code.
        - Nothing edible recognized""");

    private static final String HYBRID_PROMPT_NEUTRAL = HYBRID_PROMPT
        .replace("from Hungarian free text", "from free text")
        .replace("in plain Hungarian", "in plain language")
        .replace("short Hungarian synonyms", "short synonyms")
        .replace("short Hungarian meal title", "short meal title");

    /**
     * The hybrid prompt: rules, then the owner's catalog (his shelf + recipes, with ids; stable, so cacheable), then
     * the personal list (codes; changes with his habits, so last). Sections are pre-rendered; blank = omitted.
     */
    public static String hybridPrompt(String catalogSection, String personalSection, boolean hungarian) {
        StringBuilder sb = new StringBuilder(hungarian ? HYBRID_PROMPT : HYBRID_PROMPT_NEUTRAL);
        if (catalogSection != null && !catalogSection.isBlank()) {
            sb.append('\n').append(catalogSection);
        }
        if (personalSection != null && !personalSection.isBlank()) {
            sb.append('\n').append(personalSection);
        }
        return sb.toString();
    }

    /** The prompt followed by the owner's personal list ({@link MealPersonalList#promptSection}); blank list = plain prompt. */
    public static String systemPrompt(String personalSection, boolean hungarian) {
        String base = hungarian ? SYSTEM_PROMPT : SYSTEM_PROMPT_NEUTRAL;
        return personalSection == null || personalSection.isBlank() ? base : base + "\n" + personalSection;
    }

    /** Raw answer shape: the enum and the search-term list are normalised after reading. */
    private record RawItem(String name, List<String> searchTerms, BigDecimal amount, String unit,
            String amountSource, BigDecimal kcal, BigDecimal proteinG, BigDecimal carbsG, BigDecimal fatG,
            BigDecimal fiberG, BigDecimal sugarG, BigDecimal saltG, BigDecimal saturatedFatG, Integer code,
            String pantryItemId, String recipeId) {
    }

    private record Raw(String slot, String title, String note, List<RawItem> items) {
    }

    /** @throws SystemRuntimeErrorException (502 MEAL_AI_EXTRACT_FAILED) when the answer holds no readable JSON object */
    public static Recognition parse(String answer) {
        try {
            String json = answer.substring(answer.indexOf('{'), answer.lastIndexOf('}') + 1);
            Raw raw = MAPPER.readValue(json, Raw.class);
            List<RecognizedItem> items = raw.items() == null ? List.of() : raw.items().stream()
                .map(MealRecognition::toItem).toList();
            return new Recognition(raw.slot(), raw.title(), raw.note(), items);
        } catch (Exception e) {
            throw new SystemRuntimeErrorException(
                SystemMessage.error("MEAL_AI_EXTRACT_FAILED").build(), HttpStatus.BAD_GATEWAY);
        }
    }

    private static String blankToNull(String s) {
        return s == null || s.isBlank() ? null : s.strip();
    }

    private static RecognizedItem toItem(RawItem r) {
        List<String> terms = r.searchTerms() == null ? List.of() : r.searchTerms().stream()
            .filter(t -> t != null && !t.isBlank()).map(String::strip).limit(MAX_SEARCH_TERMS).toList();
        AmountSource source = "stated".equalsIgnoreCase(r.amountSource()) ? AmountSource.STATED : AmountSource.ESTIMATED;
        return new RecognizedItem(r.name(), terms, r.amount(), r.unit(), source, r.kcal(), r.proteinG(),
            r.carbsG(), r.fatG(), r.fiberG(), r.sugarG(), r.saltG(), r.saturatedFatG(), r.code(),
            blankToNull(r.pantryItemId()), blankToNull(r.recipeId()));
    }
}
