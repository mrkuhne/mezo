package io.mrkuhne.mezo.feature.recipe.service;

import io.mrkuhne.mezo.api.dto.WorkshopChatMessage;
import io.mrkuhne.mezo.api.dto.WorkshopDraft;
import io.mrkuhne.mezo.api.dto.WorkshopTurnRequest;
import io.mrkuhne.mezo.api.dto.WorkshopTurnResponse;
import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.nutrition.service.Sensitivity;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityService;
import io.mrkuhne.mezo.feature.pantry.entity.PantryCatalogEntity;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.feature.pantry.repository.PantryCatalogRepository;
import io.mrkuhne.mezo.feature.pantry.repository.PantryItemRepository;
import io.mrkuhne.mezo.feature.pantry.service.PantryCatalogService;
import io.mrkuhne.mezo.feature.pantry.service.PantryNameIndex;
import io.mrkuhne.mezo.feature.recipe.config.RecipeWorkshopProperties;
import io.mrkuhne.mezo.feature.recipe.service.RecipeWorkshopValidator.RawDraft;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import io.mrkuhne.mezo.techcore.logging.AnswerLog;
import io.mrkuhne.mezo.techcore.message.UserMessages;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.ObjectMapper;

/**
 * Stateless Receptműhely AI turn (mezo-92pb): the client sends the chat history + current draft,
 * ONE cheap-tier LLM call answers with prose + a FULL updated draft (the manual edits arrive in
 * the input draft, so returning full state preserves them — the FE renders the diff). The draft
 * is sanitized deterministically ({@link RecipeWorkshopValidator}); nothing is persisted here —
 * saving goes through the existing recipe CRUD.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.RECIPE_WORKSHOP_SWITCH, havingValue = "true")
public class RecipeWorkshopService {

    private static final Map<String, String> GOAL_DIRECTIVES = Map.of(
            "high_protein", "Cél: HIGH PROTEIN — maximalizáld az adagonkénti fehérjét, a kcal maradjon hasonló.",
            "pre_workout", "Cél: PRE-WORKOUT — gyors szénhidrát hangsúly, alacsony zsír, könnyen emészthető.",
            "post_workout", "Cél: POST-WORKOUT — fehérje + gyors szénhidrát a regenerációhoz.",
            "before_bed", "Cél: LEFEKVÉS ELŐTT — lassú fehérje (kazein), alacsony szénhidrát, könnyű étel.",
            "breakfast", "Cél: REGGELI — könnyű indítás, magas fehérje, reggelihez illő alapanyagok.");

    static final String SYSTEM_PROMPT_HEAD = """
        Te a Receptműhely vagy: magyar nyelvű, iteratív recept-tervező társ.
        Válaszolj EGYETLEN JSON objektummal, pontosan ezekkel a kulcsokkal:
        {"reply":string,"draft":{"name":string,"category":"breakfast"|"lunch"|"dinner"|"snack",
         "servings":number,"steps":[string],
         "lines":[{"pantryItemId":string|null,"name":string,"amount":number,"unit":string,
                   "kcal":number|null,"proteinG":number|null,"carbsG":number|null,"fatG":number|null}]}}
        Szabályok:
        - MINDIG a TELJES frissített vázlatot add vissza. A felhasználó által kézzel állított
          sorokhoz és értékekhez NE nyúlj, csak ha kifejezetten kéri.
        - Ha egy hozzávaló egyértelműen megvan a lenti KAMRA katalógusban, másold be az id-ját
          a pantryItemId-be és hagyd null-on a makrókat (a rendszer számolja). SOHA ne találj ki id-t.
        - Kamrán kívüli hozzávalónál pantryItemId=null és add meg a becsült kcal/proteinG/carbsG/fatG
          értékeket a MEGADOTT mennyiségre.
        - amount grammban (g), ahol értelmes; a mennyiségek az EGÉSZ receptre vonatkoznak.
        - reply: rövid magyar indoklás, mit és miért változtattál (makró-hatással).
        """;

    /** For an English account: no demand for Hungarian that would fight the appended
     *  output-language directive (mezo-n4wf5.5). Hungarian accounts keep the head byte for byte. */
    static final String SYSTEM_PROMPT_HEAD_NEUTRAL = SYSTEM_PROMPT_HEAD
        .replace("magyar nyelvű, iteratív", "iteratív")
        .replace("rövid magyar indoklás", "rövid indoklás");

    private final ObjectProvider<RecipeWorkshopLlm> llm;
    private final PantryItemRepository pantryItemRepository;
    private final PantryCatalogRepository pantryCatalogRepository;
    private final PantryCatalogService pantryCatalogService;
    private final RecipeWorkshopProperties props;
    private final RecipeWorkshopValidator validator;
    private final ObjectMapper objectMapper;
    private final LlmCallContextHolder llmCallContextHolder;
    private final UserMessages messages;
    private final SensitivityService sensitivities;
    private final PlatformTransactionManager transactionManager;

    record LlmAnswer(String reply, RawDraft draft) {
    }

    public RecipeWorkshopLlm requireAvailable() {
        RecipeWorkshopLlm port = llm.getIfAvailable();
        if (port == null) {
            throw new SystemRuntimeErrorException(
                    SystemMessage.error("RECIPE_WORKSHOP_LLM_UNAVAILABLE").build(), HttpStatus.SERVICE_UNAVAILABLE);
        }
        return port;
    }

    /**
     * One step of the conversation. The save is opened only after the answer is here (mezo-r36n9.585): the helper reads
     * the common source first, and a source that fails must not take the save with it; no database connection waits for
     * the model either. It saves since S4: a catalog name-match creates the user's shelf row ({@code ensureItem}).
     */
    public WorkshopTurnResponse turn(UUID userId, WorkshopTurnRequest req) {
        RecipeWorkshopLlm port = requireAvailable();

        String systemPrompt = reading().execute(tx -> buildSystemPrompt(userId, req.getGoal()) + forbidden(userId));
        String userMessage = buildUserMessage(req);

        String answer = llmCallContextHolder.runWith(
                LlmCallContext.of(AiFeature.RECIPE_WORKSHOP),
                () -> port.complete(AiFeature.RECIPE_WORKSHOP, userId, systemPrompt, userMessage));

        LlmAnswer parsed = parse(answer);
        WorkshopDraft draft = new TransactionTemplate(transactionManager).execute(tx -> {
            PantryNameIndex nameIndex = PantryNameIndex.of(pantryCatalogRepository
                .findByDeletedFalseAndStatusOrderByNameAsc(PantryCatalogEntity.STATUS_VERIFIED));
            return validator.sanitize(parsed.draft(),
                id -> pantryItemRepository.findByIdAndCreatedByAndDeletedFalse(id, userId),
                (name, unit) -> nameIndex.match(name, unit).map(c -> pantryCatalogService.ensureItem(userId, c.getId())));
        });

        WorkshopTurnResponse res = new WorkshopTurnResponse();
        res.setReply(parsed.reply() == null || parsed.reply().isBlank()
                ? messages.text("RECIPE_WORKSHOP_REPLY_FALLBACK") : parsed.reply());
        res.setDraft(draft);
        return res;
    }

    /**
     * The draft of a chat card (mezo-r36n9.414): nothing at all is written, and no database connection is held during
     * the model call. A catalog food he does not have on his shelf yet carries its CATALOG id as {@code pantryItemId};
     * saving the card puts it on the shelf first (like {@code MealAiDraftService.preview}).
     */
    public WorkshopDraft preview(UUID userId, String message, WorkshopDraft previous) {
        RecipeWorkshopLlm port = requireAvailable();
        TransactionTemplate read = reading();
        String systemPrompt = read.execute(tx -> buildSystemPrompt(userId, null) + forbidden(userId));
        WorkshopTurnRequest req = new WorkshopTurnRequest();
        req.setMessage(message);
        req.setDraft(previous);
        String userMessage = buildUserMessage(req);
        String answer = llmCallContextHolder.runWith(
                LlmCallContext.of(AiFeature.RECIPE_CARD),
                () -> port.complete(AiFeature.RECIPE_CARD, userId, systemPrompt, userMessage));
        LlmAnswer parsed = parse(answer);
        if (parsed.draft() == null) {
            throw new SystemRuntimeErrorException(
                    SystemMessage.error("RECIPE_WORKSHOP_EXTRACT_FAILED").build(), HttpStatus.BAD_GATEWAY);
        }
        return read.execute(tx -> {
            PantryNameIndex nameIndex = PantryNameIndex.of(pantryCatalogRepository
                .findByDeletedFalseAndStatusOrderByNameAsc(PantryCatalogEntity.STATUS_VERIFIED));
            return validator.sanitize(parsed.draft(),
                id -> pantryItemRepository.findByIdAndCreatedByAndDeletedFalse(id, userId),
                (name, unit) -> nameIndex.match(name, unit).map(c -> {
                    PantryItemEntity unsaved = new PantryItemEntity();
                    unsaved.setId(c.getId());
                    unsaved.setCatalog(c);
                    return unsaved;
                }));
        });
    }

    private TransactionTemplate reading() {
        TransactionTemplate read = new TransactionTemplate(transactionManager);
        read.setReadOnly(true);
        return read;
    }

    /** What he does not eat, so the first draft already leaves it out (the card checks it again). */
    private String forbidden(UUID userId) {
        List<String> keys = sensitivities.profile(userId).items().stream().map(Sensitivity::key).toList();
        return keys.isEmpty() ? "" : "\nTILOS HOZZÁVALÓK (soha ne tedd bele, és olyat se, ami ezt tartalmazza): "
            + String.join(", ", keys) + "\n";
    }

    private String buildSystemPrompt(UUID userId, String goal) {
        StringBuilder sb = new StringBuilder(
            "hu".equals(messages.language()) ? SYSTEM_PROMPT_HEAD : SYSTEM_PROMPT_HEAD_NEUTRAL);
        if (goal != null && GOAL_DIRECTIVES.containsKey(goal)) {
            sb.append('\n').append(GOAL_DIRECTIVES.get(goal)).append('\n');
        }
        sb.append("\nKAMRA KATALÓGUS (id | név | márka | alap):\n");
        for (PantryItemEntity p : pantryItemRepository.findByCreatedByAndDeletedFalseOrderByNameAsc(userId)) {
            var c = p.getCatalog();
            sb.append(p.getId()).append(" | ").append(c.getName()).append(" | ")
              .append(c.getBrand() == null ? "-" : c.getBrand()).append(" | ")
              .append(c.getServingAmount() == null ? "100" : c.getServingAmount())
              .append(' ').append(c.getServingUnit() == null ? "g" : c.getServingUnit()).append('\n');
        }
        return sb.toString();
    }

    private String buildUserMessage(WorkshopTurnRequest req) {
        StringBuilder sb = new StringBuilder();
        List<WorkshopChatMessage> history = req.getHistory() == null ? List.of() : req.getHistory();
        int from = Math.max(0, history.size() - props.maxHistoryTurns());
        if (from < history.size()) {
            sb.append("KORÁBBI BESZÉLGETÉS:\n");
            for (WorkshopChatMessage m : history.subList(from, history.size())) {
                sb.append("user".equals(m.getRole()) ? PromptPersona.USER_TURN_LABEL : "Műhely: ").append(m.getText()).append('\n');
            }
        }
        if (req.getDraft() != null) {
            sb.append("\nAKTUÁLIS VÁZLAT (JSON):\n").append(toJson(req.getDraft())).append('\n');
        }
        sb.append("\nMOSTANI ÜZENET:\n").append(req.getMessage());
        return sb.toString();
    }

    private String toJson(WorkshopDraft draft) {
        try {
            return objectMapper.writeValueAsString(draft);
        } catch (Exception e) {
            log.warn("Workshop draft serialization failed", e);
            throw new SystemRuntimeErrorException(
                    SystemMessage.error("RECIPE_WORKSHOP_DRAFT_SERIALIZE_FAILED").build(),
                    HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }

    private LlmAnswer parse(String answer) {
        try {
            String json = answer.substring(answer.indexOf('{'), answer.lastIndexOf('}') + 1);
            return objectMapper.readValue(json, LlmAnswer.class);
        } catch (Exception e) {
            log.warn("Workshop turn unparseable: {}", AnswerLog.describe(answer, e));
            throw new SystemRuntimeErrorException(
                    SystemMessage.error("RECIPE_WORKSHOP_EXTRACT_FAILED").build(), HttpStatus.BAD_GATEWAY);
        }
    }
}
