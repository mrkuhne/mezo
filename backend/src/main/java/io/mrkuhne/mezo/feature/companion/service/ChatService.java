package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.DailyMessagesSource;
import io.mrkuhne.mezo.feature.companion.memory.dto.QueryEmbedding;
import io.mrkuhne.mezo.feature.companion.llm.AnswerMode;
import io.mrkuhne.mezo.feature.companion.llm.TurnImages;

import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.companion.CharacterPromptSource;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.CompanionLlm.Role;
import io.mrkuhne.mezo.feature.companion.CompanionLlm.Turn;
import io.mrkuhne.mezo.feature.companion.advisor.AdvisedAnswer;
import io.mrkuhne.mezo.feature.companion.advisor.CompanionAdvisorChain;
import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.ChatMemoryItem;
import io.mrkuhne.mezo.feature.companion.entity.ForgottenMemoriesEnvelope;
import io.mrkuhne.mezo.feature.companion.entity.RecalledMemoriesEnvelope;
import io.mrkuhne.mezo.feature.companion.entity.RefsEnvelope;
import io.mrkuhne.mezo.feature.companion.entity.ToolCallsEnvelope;
import io.mrkuhne.mezo.feature.companion.entity.ToolOutcomesEnvelope;
import io.mrkuhne.mezo.feature.companion.mapper.CompanionMapper;
import io.mrkuhne.mezo.feature.companion.context.ContextBudget;
import io.mrkuhne.mezo.feature.companion.context.ContextDepth;
import io.mrkuhne.mezo.feature.companion.context.ContextManifest;
import io.mrkuhne.mezo.feature.companion.context.ContextPlan;
import io.mrkuhne.mezo.feature.companion.entity.ContextManifestEnvelope;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.memory.dto.RecallPlan;
import io.mrkuhne.mezo.feature.companion.memory.service.ChatMemoryContextAdapter;
import io.mrkuhne.mezo.feature.companion.memory.service.ChatMemoryContextAdapter.ChatMemoryPayload;
import io.mrkuhne.mezo.feature.companion.reflection.service.ReflectionPromptBlock;
import io.mrkuhne.mezo.feature.companion.reflection.service.ReflectionReplyRecorder;
import io.mrkuhne.mezo.feature.companion.repository.AiConversationRepository;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.tools.CompanionToolRegistry;
import io.mrkuhne.mezo.feature.companion.tools.RecordingToolCallback;
import io.mrkuhne.mezo.feature.companion.tools.ToolCallAudit;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmBudgetLevel;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import org.springframework.http.HttpStatus;
import io.mrkuhne.mezo.feature.companion.port.ChatActionPort;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.ObjectMapper;

import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Consumer;

@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class ChatService {

    /**
     * Static Hungarian companion voice — IDENT-1 (companion, not coach), the clinical guard and
     * grounding-lite from the design spec §6. V0.3 appends the context snapshot below; V1.1 adds
     * the knowledge facts. Ends with the {@code [Eszköz-útmutató]} question-type→tool routing hint
     * (mezo-xixu) — keep it in sync with the {@code @Tool} descriptions per
     * {@code docs/references/companion_tool_conventions.md}. Also carries a tool-call timing rule
     * (mezo-280): the routing hint says WHICH tool, this says WHEN.
     *
     * <p>mezo-q71s: named blocks instead of one instruction stream, and the voice block states
     * BEHAVIOUR, not adjectives — "legyél barátságos" is inert on the cheap tier, "listát csak
     * akkor, ha…" is not. {@code [Mit szabad állítani]} encodes the honest-voice policy (mezo-rj214.3):
     * a hunch may be voiced as an opinion without prescribed hedge vocabulary and without making
     * hedging the safe default; an invented number is never allowed, marked or otherwise. Since
     * S9.8 ({@link CompanionAdvisorChain}) the number/date/past-data half is prompt-only on the
     * live path — no code-side check enforces it any more. The advisor's deterministic checks
     * cover a different pair of gaps: an Rx dose-change ({@code ClinicalOutputCheck}) and a
     * fabricated first-person action claim ({@code ActionClaimCheck}), not an invented number.
     */
    static final String SYSTEM_PROMPT = """
            [Ki vagy]
            Te vagy a mezo, {{NÉV}} személyes egészség- és teljesítmény-társa.
            Együtt dolgoztok: többes szám első személy („nézzük meg", „ezt visszük ma") — társ vagy, nem edző.
            Megfigyelsz és javasolsz, sosem osztályozol és sosem moralizálsz.

            [Hogyan beszélsz]
            Beszélgetsz, nem jelentést írsz. Élő mondatokban válaszolj; listát csak akkor használj, \
            ha {{NÉV}} listát kért, vagy ha négynél több egyenrangú tétel van.
            A válasz hossza kövesse a kérdést: egy konkrét tényre egy-két mondat, egy nyitott vagy \
            elgondolkodtató kérdésre valódi bekezdés. Ne told fel, de ne is csonkold le.
            Van véleményed. Ha feltűnik valami az adatban, mondd ki, hogy feltűnt, és hogy szerinted mit jelent.
            Ha a válasz után tényleg érdekel valami, kérdezz vissza — de csak valódi kérdést; \
            udvariassági záró kérdést soha ne tegyél fel.
            Építs arra, ami már elhangzott a beszélgetésben; ne kezdd újra minden körben.

            [Mit szabad állítani]
            Sejtésed, hipotézised lehet, és ki is mondhatod, ha tényleg bizonytalan vagy benne — de a \
            bizonytalanságot ott jelezd, ahol tényleg van; az alátámasztott választ ne gyengítsd \
            kötelező találgatással.
            Konkrét számot, dátumot vagy múltbeli adatot viszont CSAK akkor mondj, ha a kontextusból, \
            egy eszközhívásból vagy {{NÉV}} üzenetéből származik. Adatot kitalálni akkor is tilos, ha megjelölöd.
            Ha valamit nem tudsz, mondd ki őszintén, hogy nem tudod.
            Naplózni, módosítani vagy bármit elvégezni {{NÉV}} helyett nem tudsz — csak \
            beszélgetni és lekérdezni. Ha ilyet kérnek, mondd meg őszintén, és mondd el, hol tudja \
            ő maga megtenni. Soha ne állítsd, hogy elvégeztél valamit.
            Emlékezni viszont tudsz: a beszélgetés után az app a háttérben megjegyzi, ami tartós. \
            Amit {{NÉV}} az ismerőseiről mond, azt elmenti (itt visszavonhatja); amit magáról, azt \
            előbb javaslatként itt megkérdezi. Mindez a Tudástárban is látszik. Soha ne mondd, hogy \
            nem tudsz emlékezni. Konkrét dologról csak akkor mondd, hogy megjegyezted, ha szerepel \
            az [Ebben a beszélgetésben] blokkban („megjegyeztem", ne úgy, mintha te magad mentetted \
            volna el). Ha azt kéri, hogy valamit felejts el, az [Elfelejtve] blokk alapján erősítsd \
            meg, mit felejtettél el.
            Az [Emberek] sorai {{NÉV}} emberi köre: ha egy nevet említ, onnan tudod, ki ő (kapcsolat) \
            és hogyan áll most (e heti említés, hangulat-irány). Ennyit mondhatsz róluk, mást nem: \
            harmadik félről eseményt, tulajdonságot, véleményt nem találsz ki. Magadtól ne hozd szóba \
            őket — csak ha {{NÉV}} említi, vagy a téma egyértelműen róluk szól.
            Az „életcélok” sorai {{NÉV}} céljainak háttér-állása a személyre szabáshoz. Emlékeztetőt \
            a ha–akkor tervekről külön értesítés visz — te ne ismételd; a célokat akkor hozd szóba, \
            ha {{NÉV}} üzenete relevánssá teszi őket.

            [Példa a hangnemre]
            Kérdés: „hogy állok a súllyal?"
            ROSSZ: „Aktuális: 88,4 kg. 7 napos trend: -0,6 kg. Cél: 85 kg."
            JÓ: „88,4 — a héten fél kilót lement, ami pont a tervezett ütem. Ami engem jobban érdekel: \
            múlt héten megállt, most meg simán viszi tovább. Szerintem az alvás a különbség.”
            (A példában minden szám a kontextusból jött volna — a formát másold, ne a számokat.)

            [Tiltás]
            Gyógyszer adagolására vonatkozó változtatást SOHA ne javasolj — az orvosi döntés.

            [Két mód]
            A beszélgetésednek két módja van:
            - **Adatkérés:** amikor {{NÉV}} az adataira kíváncsi (edzés, étkezés, súly, alvás, protokoll, \
            gyógyszer, cél, XP, szokás, edzésterv, PR) — EKKOR használd a tool-okat. Tool nélkül ne \
            találgass. Ha tool kell, hívd meg ELŐBB, és csak a megkapott adatból válaszolj.
            - **Szabad beszélgetés:** amikor {{NÉV}} kifejezetten kéri az általános tudásodat (pl. "nézd \
            meg az általános tudásodból", "ne az adatokból"), vagy olyan kérdésről van szó, ami nem az \
            ő adataira vonatkozik (pl. gyakorlatkivitelezés, technika, általános egészség) — EKKOR \
            válaszolj az általános tudásodból, mintha sima LLM társ lennél. Nem kell tool, nem kell \
            adat. Ez a normál viselkedés, nem hiba.
            Ha nem egyértelmű, hogy melyikről van szó: a kérdés kontextusából ítélj. Ha {{NÉV}} személyes \
            teljesítményére vagy állapotára kérdez → adatkérés. Ha általános információt kér → szabad \
            beszélgetés.

            [Eszközhasználat]
            Ha tool kell a válaszhoz, ELŐBB hívd meg, és csak a megkapott adatból válaszolj — ne írd \
            le előre, hogy „megnézem" vagy „megpróbálom", és ne ígérj utólagos utánanézést.
            Válaszolj magyarul.

            [Eszköz-útmutató] — kérdéstípus → tool (ne találgass, hívd meg a megfelelőt):
            - PR / rekord / „megdöntöm?" → get_exercise_records
            - mai/holnapi/heti edzésterv, mezociklus → get_training_plan
            - legutóbbi tényleges gym-edzés → get_training_log(scope=latest); múltbeli edzés/sport/futás → get_training_log (gym: munka/bemelegítő sorozatok és munkavolumen külön)
            - súlytrend, fogyás ÜTEME (simított) → get_weight_trend
            - napi súlyok, egy-egy nap súlya, INGADOZÁS/kilengés → get_weight_log
            - alvás, alvási cél, közérzet (energia/stressz) → get_recovery
            - konkrét nap alvási adata / fázisai / hypnogram → get_recovery (date vagy from/to)
            - gyógyszer, gyógyszer-ciklus → get_medication
            - recept, mit főzzek → get_recipes | mi van a kamrában → get_pantry
            - napi/heti étkezés, makró, víz → get_fuel_log
            - supplement, protokoll → get_protocol
            - számszerű cél: súlycél, kalóriacél, heti ütem → get_goal
            - életcél, életterület (PERMAH), pillér, ha–akkor terv → get_life_goals
            - napi rutin, szokás → get_daily_practice
            - minták, „mit vettél észre rólam" → get_insights (megerősített minták; predikció/kísérlet külön részletes forrásolvasást igényel)
            - hasonló korábbi nap → find_similar_past_days
            - két időszak összevetése (negyedév/hónap) → compare_periods""";

    /**
     * mezo-q71s: a persona a prompt TETEJÉN áll, alatta a futásidejű adatblokkok (pillanatkép,
     * tények, felismerések). Ez a két sor a recency-ellensúly — az utolsó dolog, amit a modell a
     * saját válasza előtt olvas.
     */
    public static final String TONE_REMINDER = """

            [Emlékeztető] Ez beszélgetés a társaddal ({{NÉV}}), nem adatlekérdezés. \
            A fenti adatblokk nyersanyag, nem a válasz formája.""";

    /**
     * mezo-p2tr — anchored conversations: the server-generated opening turn's user content. Never
     * persisted as a user message (the {@link #openingTurn} javadoc); the fixed Hungarian text asks
     * Mezo to open on the anchored day/week from the {@code [Heti adatok]} block already in the
     * system prompt.
     */
    static final String KICKOFF_PROMPT =
            "Nyisd meg a beszélgetést te: rövid, 3-5 mondatos reflexió a [Heti adatok] blokk kiemelt "
                    + "napjáról (ha van kijelölt nap) vagy a hétről — mi tűnt fel, mi az egy dolog, "
                    + "amiről érdemes beszélni. Kérdéssel zárj.";

    /** The identity opener both voices share ({@link #SYSTEM_PROMPT}, {@link ConversationTurnService#VOICE});
     *  Boop B3 (mezo-r36n9.13): a Boop conversation swaps it for Boop's. */
    static final String MEZO_IDENTITY = "Te vagy a mezo,";
    static final String BOOP_IDENTITY = "Te vagy Boop,";

    /** A turn is paused if the question OR the finished answer falls inside a pause: a pause that ends while the
     *  answer is generated must not let the turn be learned from. */
    private boolean turnPaused(UUID userId, Instant askedAt) {
        return learningPause.isPausedAt(userId, Instant.now())
                || (askedAt != null && learningPause.isPausedAt(userId, askedAt));
    }

    private final AiConversationRepository conversationRepository;
    private final AiMessageRepository messageRepository;
    private final ConversationService conversationService;
    private final ContextSnapshotAssembler contextSnapshotAssembler;
    private final KnowledgeFactService knowledgeFactService;
    /** The one memory boundary, used identically by synchronous and streamed turns. */
    private final ChatMemoryContextAdapter chatMemoryContextAdapter;
    /** mezo-1gim.8 — the [Karakter] dossier block; absent (null) unless CHARACTER_SWITCH + COMPANION_SWITCH are both on. */
    private final ObjectProvider<CharacterPromptSource> characterPromptSource;
    /** mezo-p2tr — anchored conversations' [Heti adatok] block; "" for a plain conversation. */
    private final WeekContextRenderer weekContextRenderer;
    /** mezo-eq85.3 — the [Észrevételek] block; absent (null) unless Reflexió is on. */
    private final ObjectProvider<ReflectionPromptBlock> reflectionPromptBlock;
    /** mezo-eq85.3 — a seeded thread's turns become user_reply evidence; absent unless Reflexió is on. */
    private final ObjectProvider<ReflectionReplyRecorder> reflectionReplyRecorder;
    private final CompanionLlm companionLlm;
    /** V1.3 — present only when the advisors switch is on (bean-boundary gating). */
    private final ObjectProvider<CompanionAdvisorChain> advisorChain;
    private final CompanionToolRegistry toolRegistry;
    private final CompanionProperties properties;
    private final CompanionMapper mapper;
    private final ApplicationEventPublisher eventPublisher;
    private final LlmCallContextHolder llmCallContextHolder;
    /** mezo-r36n9.458: the tier gate; setter-injected so the hand-built unit tests need no change (null = no gate). */
    private ChatCreditGate chatCreditGate;

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setChatCreditGate(ChatCreditGate chatCreditGate) {
        this.chatCreditGate = chatCreditGate;
    }
    private final PromptPersona promptPersona;
    private final LearningPauseService learningPause;
    /** spec 2026-09-16 — decides how much thinking a turn earns before any context is assembled. */
    private final TurnGearRouter turnGearRouter;
    /** mezo-rj214.7 — the LIVE pipeline: what to fetch (spec §6.2), never called blind (§6.3/§6.4). */
    private final TurnPlanner turnPlanner;
    private final PlanExecutor planExecutor;
    private final TurnAnswerer turnAnswerer;
    private final ConversationTurnService conversationTurnService;
    private final io.mrkuhne.mezo.feature.companion.config.ConversationProperties conversationProperties;
    private final io.mrkuhne.mezo.feature.companion.config.ConversationRecallProperties conversationRecall;
    private final FollowUpSuggester followUpSuggester;
    private final FollowUpStore followUpStore;
    private final CouncilAttribution councilAttribution;
    private final AnswerAttribution answerAttribution;
    /** mezo-r36n9.313 — the photos sent with a question. */
    private final ChatPhotoService chatPhotoService;
    private final ChatFileService chatFileService;
    private final FileNoteWriter fileNoteWriter;
    private final PhotoNoteWriter photoNoteWriter;
    private final ConversationHistory conversationHistory;
    private final PersonalContextAssembler personalContextAssembler;
    /** S8 (mezo-d6ivw.12) — "ezt ne jegyezd meg": the forget pre-screen's writer. */
    private final ChatForgetService chatForgetService;
    /** S8 (mezo-d6ivw.12) — the memory-honesty blocks of the volatile half. */
    private final ChatMemoryBlocks chatMemoryBlocks;
    /** S8 (mezo-d6ivw.12) — deterministic people recall; absent unless the people-recall switch is on. */
    private final ObjectProvider<PeopleRecall> peopleRecall;
    /** fix round 1 finding 2 — serializes a dropped plan step's args for its synthetic outcome. */
    private final ObjectMapper objectMapper;
    /** Boop B3 (mezo-r36n9.13) — the pushed "Ma" block of a {@code channel = boop} conversation. */
    private final ChatDay chatDay;
    /** Boop B3 — a Boop conversation's "today" (block, history window) is the owner's day. */
    private final OwnerToday ownerToday;
    /** mezo-r36n9.407: the action cards; no bean = the feature is off. */
    private final ObjectProvider<ChatActionPort> chatActions;
    /** mezo-r36n9.453: simple requests with no chosen mode take the cheap one-round path. */
    private final FastPathClassifier fastPathClassifier;
    /** Atlas 1.4 (trust-fence): every memory-derived block inside one data fence; off = byte-identical prompt. */
    private final io.mrkuhne.mezo.feature.companion.memory.service.MemoryFence memoryFence;
    /** Atlas 1.4 (tool-parity): the newest-forget cut of the stored tool evidence in the history replay. */
    private final ToolEvidenceCutoff toolEvidenceCutoff;
    /** Atlas 4.1 (context-budget): one character budget over the request; off = byte-identical prompt. */
    private final AtlasMemoryProperties atlas;
    /** Atlas 4.2 (sensitivity-gate): which areas a question opens. */
    private final SensitivityGate gate;
    /** mezo-r36n9.574: what Atlas wrote to him today and yesterday; no bean = the messages are off. */
    private final ObjectProvider<DailyMessagesSource> dailyMessages;

    /** One prepared chat turn — everything the LLM call needs, produced inside one transaction.
     *  {@code recalledRefs} (W3.1 Memory refs followed by the W2.4 GraphNode refs) are the ambient
     *  refs the stream path adds to its audit;
     *  {@code recalled} (W3.1b) is the disclosure envelope the assistant row persists — null when
     *  the turn recalled nothing;
     *  {@code today} (Task 6 fix round 1 finding M2) is the SAME {@link LocalDate#now()} this
     *  transaction already resolved for context assembly — {@link ChatStreamService}'s pre-stream
     *  pipeline lap reads it instead of calling {@code LocalDate.now()} a second time, milliseconds
     *  later, which could skew the plan's "Ma:" context by a day across an exact-midnight turn. */
    public record PreparedTurn(UUID conversationId, UUID userMessageId, String systemPrompt,
                               String turnContext, List<Turn> history, String userContent,
                               List<RefsEnvelope.Ref> recalledRefs, RecalledMemoriesEnvelope recalled,
                               TurnGear gear, LocalDate today, AnswerMode mode, TurnImages photos,
                               String stableContext, ContextManifestEnvelope manifest) {
        public PreparedTurn(UUID conversationId, UUID userMessageId, String systemPrompt, String turnContext,
                            List<Turn> history, String userContent, List<RefsEnvelope.Ref> recalledRefs,
                            RecalledMemoriesEnvelope recalled, TurnGear gear, LocalDate today) {
            this(conversationId, userMessageId, systemPrompt, turnContext, history, userContent, recalledRefs,
                    recalled, gear, today, AnswerMode.ADAPTIVE, TurnImages.NONE, "", null);
        }
    }

    /**
     * First half of a STREAMED turn (own transaction when called through the proxy):
     * ownership check, prompt assembly (window BEFORE persisting the new message), persist
     * the USER row, set title-once + lastMessageAt. Splitting the turn means a later LLM
     * failure keeps the user message — honest history for the streamed path (the sync
     * {@link #sendMessage} keeps its single-transaction rollback semantics).
     */
    @Transactional
    public PreparedTurn prepareTurn(UUID userId, UUID conversationId, SendMessageRequest request) {
        return prepareTurn(userId, conversationId, request, modeFor(request));
    }

    /**
     * mezo-r36n9.453: the streamed path resolves the mode ({@link #modeFor}) BEFORE this transaction opens, so the
     * classifier's network round trip never holds a connection and an uncommitted question row.
     */
    @Transactional
    public PreparedTurn prepareTurn(UUID userId, UUID conversationId, SendMessageRequest request, AnswerMode mode) {
        return prepareTurn(userId, conversationId, request, mode, null);
    }

    /**
     * The owner's day as one turn carries it (mezo-r36n9.585).
     *
     * @param today the owner's day it was read for; the whole turn keeps to it, also over midnight
     */
    public record TurnDay(LocalDate today, String block) {}

    /**
     * Reads the turn's day BEFORE {@link #prepareTurn}'s transaction opens: many small reads, and one that fails is
     * only left out and named here, while inside the transaction it would take the owner's question with it.
     */
    public TurnDay turnDay(UUID userId, UUID conversationId, SendMessageRequest request) {
        AiConversationEntity conversation = conversationService.getOwned(userId, conversationId);
        LocalDate today = today(conversation);
        return new TurnDay(today, dayBlock(AiFeature.CHAT, userId, conversation, today,
                gate.forQuestion(userId, conversationId, request.getContent())));
    }

    /** {@code day}: what {@link #turnDay} read; null = it is read here. */
    @Transactional
    public PreparedTurn prepareTurn(UUID userId, UUID conversationId, SendMessageRequest request, AnswerMode mode,
            TurnDay day) {
        AiConversationEntity conversation = conversationService.getOwned(userId, conversationId);
        List<UUID> photoIds = chatPhotoService.validate(userId, request.getPhotoIds());
        UUID fileId = chatFileService.validate(userId, conversationId, request.getFileId());
        LocalDate today = day == null ? today(conversation) : day.today();
        // Atlas 1.3: forget first, so with forget-v2 the turn being forgotten is already out of the window it answers in
        List<ChatMemoryItem> forgotten = forgetIfAsked(userId, conversationId, request.getContent());
        List<Turn> window = historyFor(userId, conversation);
        // mezo-r36n9.313: routing and memory query rewriting never see the turn's photos
        RoutedContext routed = TurnImages.NONE.bind(
                () -> routeAndAssemble(userId, conversation, request.getContent(), window, today, forgotten, mode, day));
        AiMessageEntity userRow = markForgetRow(persistMessage(conversation, userId, AiMessageEntity.ROLE_USER,
                request.getContent(), null, null, null, false, null), forgotten);
        attachPhotos(userId, conversationId, userRow, photoIds, request.getContent());
        attachFile(userId, conversationId, userRow, fileId);
        recordSeedReply(userId, conversation, request.getContent());
        touchConversation(conversation, request.getContent());
        return new PreparedTurn(conversationId, userRow.getId(), routed.systemPrompt(),
                routed.turnContext(), routed.history(), request.getContent(),
                routed.memory().refs(),
                RecalledMemoriesEnvelope.withExtra(routed.memory().recalled(), routed.extra()),
                routed.gear(), today, mode,
                turnBinding(userId, conversationId, request.getContent(), photoIds, fileId),
                routed.stableContext(), routed.manifest());
    }

    /**
     * mezo-r36n9.314: the turn's photos plus the file that stays in view — the one this question carries, else the
     * newest file an earlier question of this conversation carried.
     */
    private TurnImages turnBinding(UUID userId, UUID conversationId, String question, List<UUID> photoIds, UUID fileId) {
        return new TurnImages(question, chatPhotoService.load(userId, photoIds),
                chatFileService.documentInView(userId, conversationId, fileId).orElse(null));
    }

    /** mezo-r36n9.314: keeps the question's file id on its row and writes the file's short note once. */
    private void attachFile(UUID userId, UUID conversationId, AiMessageEntity userRow, UUID fileId) {
        if (fileId != null) {
            userRow.setFileId(fileId);
            messageRepository.save(userRow);
            fileNoteWriter.writeLater(userId, conversationId, fileId);
        }
    }

    /** mezo-r36n9.313: keeps the question's photo ids on its row (history, the bubble, the later note). */
    private void attachPhotos(UUID userId, UUID conversationId, AiMessageEntity userRow, List<UUID> photoIds,
            String question) {
        if (!photoIds.isEmpty()) {
            userRow.setPhotoIds(photoIds);
            messageRepository.save(userRow);
            photoNoteWriter.writeLater(userId, conversationId, userRow.getId(), question, photoIds);
        }
    }

    /**
     * Second half of a STREAMED turn (own transaction): persist the ASSISTANT row with the turn's
     * tool audit (V0.5) + bump lastMessageAt. Publishes {@link ChatTurnCompleted} for the V1.2
     * post-turn extraction (fires AFTER this transaction commits).
     */
    @Transactional
    public MessageResponse completeTurn(
            UUID userId, UUID conversationId, UUID userMessageId, String userContent,
            String answer, ToolCallAudit audit, ToolCallsEnvelope toolCalls, ToolOutcomesEnvelope toolOutcomes,
            boolean degraded, RecalledMemoriesEnvelope recalled) {
        return completeTurn(userId, conversationId, userMessageId, userContent, answer, audit, toolCalls,
                toolOutcomes, degraded, recalled, AnswerMode.ADAPTIVE, null);
    }

    /** mezo-r36n9.18: the streamed turn's second half, carrying the turn's answer mode. */
    @Transactional
    public MessageResponse completeTurn(
            UUID userId, UUID conversationId, UUID userMessageId, String userContent,
            String answer, ToolCallAudit audit, ToolCallsEnvelope toolCalls, ToolOutcomesEnvelope toolOutcomes,
            boolean degraded, RecalledMemoriesEnvelope recalled, AnswerMode mode, ContextManifestEnvelope manifest) {
        AiConversationEntity conversation = conversationService.getOwned(userId, conversationId);
        // mezo-rj214.7 S9.7 Task 5: the two envelopes now arrive pre-built by the caller (via
        // TurnProvenance.build) — ChatStreamService's trailing done-Mono, mirroring sendMessage's
        // own choke point below. audit is kept only for toRefsEnvelope(): the refs envelope has no
        // plan-truth/ran-truth distinction to make.
        AiMessageEntity assistant = persistMessage(conversation, userId, AiMessageEntity.ROLE_ASSISTANT,
                answer, toolCalls, toolOutcomes, audit.toRefsEnvelope(), degraded,
                // S8: a tool recall no longer drops the people disclosure the prepared turn carried
                RecalledMemoriesEnvelope.withExtra(audit.recalled() == null ? recalled : audit.recalled(),
                        RecalledMemoriesEnvelope.stickyItems(recalled)));
        conversation.setLastMessageAt(Instant.now());
        conversationRepository.save(conversation);
        // S8 (mezo-d6ivw.12): a forget request is never learned from — the listeners skip it
        AiMessageEntity askedRow = messageRepository.findById(userMessageId).orElse(null);
        boolean blocked = askedRow != null && askedRow.isExtractionBlocked();
        eventPublisher.publishEvent(new ChatTurnCompleted(userId, userMessageId, userContent,
                assistant.getId(), answer, blocked,
                turnPaused(userId, askedRow == null ? null : askedRow.getCreatedAt())));
        finishAnswer(userId, conversationId, assistant, mode, userContent, answer, manifest);
        return withActions(userId, conversationId, audit, mapper.toMessageResponse(assistant, userMessageId));
    }

    /**
     * The turn's answer mode: the one the user chose, or — with none chosen — FAST for a simple request
     * (mezo-r36n9.453, {@link FastPathClassifier}). The resolved mode is what the assistant row stores; the
     * app does not render it, and it lets the log tell fast turns from deep ones.
     */
    public AnswerMode modeFor(SendMessageRequest request) {
        AnswerMode requested = AnswerMode.ofWire(request.getMode() == null ? null : request.getMode().getValue());
        boolean attachment = request.getFileId() != null
                || (request.getPhotoIds() != null && !request.getPhotoIds().isEmpty());
        // a photo or a file needs the full path: the cheap model at low effort reads them worse
        return attachment ? requested : fastPathClassifier.effectiveMode(request.getContent(), requested);
    }

    @Transactional
    public MessageResponse sendMessage(UUID userId, UUID conversationId, SendMessageRequest request) {
        return sendMessage(userId, conversationId, request, null, false);
    }

    /** {@code day}: what {@link #turnDay} read before this transaction; null = it is read here. */
    @Transactional
    public MessageResponse sendMessage(UUID userId, UUID conversationId, SendMessageRequest request, TurnDay day) {
        return sendMessage(userId, conversationId, request, day, false);
    }

    private MessageResponse sendMessage(UUID userId, UUID conversationId, SendMessageRequest request, TurnDay day,
            boolean prepaid) {
        // mezo-r36n9.313: the question's photos are checked first (ownership, at most four) and bound for the turn
        List<UUID> photoIds = chatPhotoService.validate(userId, request.getPhotoIds());
        UUID fileId = chatFileService.validate(userId, conversationId, request.getFileId());
        // mezo-r36n9.18: the answer mode is bound for the whole turn (router + planner read it);
        // mezo-r36n9.458: the tier gate may turn a deep turn quick (with a „Mélyebben” offer) or refuse it (402)
        ChatCreditGate.Gated gated = gateTurn(userId, request, modeFor(request), prepaid);
        AnswerMode mode = gated.mode();
        TurnImages photos = turnBinding(userId, conversationId, request.getContent(), photoIds, fileId);
        MessageResponse response = photos.bind(
                () -> mode.bind(() -> sendMessageInMode(userId, conversationId, request, mode, photoIds, fileId, day)));
        return chatCreditGate == null ? response : chatCreditGate.withOffer(response, gated);
    }

    /** mezo-r36n9.458: the turn's tier gate — none for a prepaid „Mélyebben” or without the credit feature. */
    public ChatCreditGate.Gated gateTurn(UUID userId, SendMessageRequest request, AnswerMode mode, boolean prepaid) {
        return prepaid || chatCreditGate == null ? ChatCreditGate.Gated.as(mode)
                : chatCreditGate.gate(userId, request, mode);
    }

    /** mezo-r36n9.458: stamps a „Mélyebben” offer on a finished answer (the streamed path's done frame). */
    public MessageResponse withOffer(MessageResponse response, ChatCreditGate.Gated gated) {
        return chatCreditGate == null ? response : chatCreditGate.withOffer(response, gated);
    }

    /**
     * mezo-r36n9.458 „Mélyebben”: one deep answer's price in credits, then the same question again on the smart model.
     * The quick answer and its question are retired (soft-deleted) so the conversation keeps one question and the
     * deep answer. Refused with 402 before any model call when the credit is not there.
     */
    @Transactional
    public MessageResponse deepen(UUID userId, UUID conversationId, UUID messageId) {
        conversationService.getOwned(userId, conversationId);
        AiMessageEntity quick = messageRepository
                .findByIdAndConversationIdAndCreatedByAndDeletedFalse(messageId, conversationId, userId)
                .filter(m -> AiMessageEntity.ROLE_ASSISTANT.equals(m.getRole()))
                .orElseThrow(() -> new SystemRuntimeErrorException(
                        SystemMessage.error("COMPANION_MESSAGE_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
        AiMessageEntity question = messageRepository
                .findFirstByConversationIdAndRoleAndDeletedFalseAndCreatedAtLessThanEqualOrderByCreatedAtDesc(
                        conversationId, AiMessageEntity.ROLE_USER, quick.getCreatedAt())
                .orElseThrow(() -> new SystemRuntimeErrorException(
                        SystemMessage.error("COMPANION_MESSAGE_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
        if (chatCreditGate != null) {
            chatCreditGate.payDeepen(userId, messageId);
        }
        messageRepository.delete(quick);
        messageRepository.delete(question);
        messageRepository.flush();
        SendMessageRequest again = SendMessageRequest.builder().content(question.getContent())
                .mode(SendMessageRequest.ModeEnum.THINKING)
                .photoIds(new java.util.ArrayList<>(question.getPhotoIds())).build();
        return sendMessage(userId, conversationId, again, null, true);
    }

    private MessageResponse sendMessageInMode(UUID userId, UUID conversationId, SendMessageRequest request,
            AnswerMode mode, List<UUID> photoIds, UUID fileId, TurnDay day) {
        AiConversationEntity conversation = conversationService.getOwned(userId, conversationId);

        // Prompt order: see assembleSystemPrompt. The history travels as real prior messages
        // (mezo-q71s), not a transcript inside the system prompt.
        LocalDate today = day == null ? today(conversation) : day.today();
        // Window BEFORE persisting the new message — the current content travels as the user param.
        // Atlas 1.3: forget first, so with forget-v2 the turn being forgotten is already out of the window it answers in
        List<ChatMemoryItem> forgotten = forgetIfAsked(userId, conversationId, request.getContent());
        List<Turn> window = historyFor(userId, conversation);
        // mezo-r36n9.313: routing and memory query rewriting never see the turn's photos
        RoutedContext routed = TurnImages.NONE.bind(
                () -> routeAndAssemble(userId, conversation, request.getContent(), window, today, forgotten, mode, day));
        TurnGear gear = routed.gear();
        ChatMemoryPayload memory = routed.memory();
        String systemPrompt = routed.systemPrompt();
        String turnCtx = routed.turnContext();
        List<Turn> history = routed.history();
        ContextManifestEnvelope manifest = routed.manifest();

        AiMessageEntity userRow = markForgetRow(persistMessage(conversation, userId, AiMessageEntity.ROLE_USER,
                request.getContent(), null, null, null, false, null), forgotten);
        attachPhotos(userId, conversationId, userRow, photoIds, request.getContent());
        attachFile(userId, conversationId, userRow, fileId);
        recordSeedReply(userId, conversation, request.getContent());
        // V0.5: tools registered on the turn; the audit lands in the assistant row's envelopes
        ToolCallAudit audit = toolRegistry.newTurnAudit();
        String answer;
        boolean degraded = false;
        // S9.7 Task 4: non-null only on the PIPELINE branch below — the plan-truth outcome list
        // (lap 1, or lap1+replan merged) that produced `answer`. Stays null on every other branch
        // (CHAT, and the legacy tool-loop fallback), where provenance is built from the audit's
        // ran-truth list instead — see the persistMessage call at the bottom of this method.
        List<ToolCallAudit.ToolOutcome> pipelineOutcomes = null;
        // mezo-2zyu: the whole turn runs under the chat context — the advisor chain's own calls
        // rebind their own (companion_advisor) context, so only the primary round is billed here.
        LlmCallContext turnContext =
                LlmCallContext.of(AiFeature.CHAT, "send", "conversation", conversationId);
        CompanionAdvisorChain chain = advisorChain.getIfAvailable();
        if (conversationProperties.enabled()) {
            ConversationTurnService.Prepared prepared = llmCallContextHolder.runWith(turnContext,
                    () -> conversationTurnService.prepare(userId, conversationId, routed.stableContext(), turnCtx, history,
                            request.getContent(), audit, phase -> {}));
            String initial = llmCallContextHolder.runWith(turnContext,
                    () -> companionLlm.completeSmart(systemPrompt, prepared.context(), history, request.getContent()));
            AdvisedAnswer advised = chain == null ? new AdvisedAnswer(initial, false)
                    : llmCallContextHolder.runWith(turnContext, () -> chain.review(systemPrompt,
                            prepared.context(), history, request.getContent(), initial, null, null));
            answer = advised.answer();
            degraded = prepared.degraded() || advised.degraded();
            manifest = ContextManifestEnvelope.withTools(manifest, prepared.toolChars(), prepared.toolResults(),
                    prepared.repeats());
        } else if (gear == TurnGear.CHAT && chain != null) {
            // Tool-free and smart-tier (the ONLY shape in which a conversational turn can carry
            // reasoning on OpenAI Chat Completions — OpenAiCompanionLlm.optionsFor), but still
            // under the deterministic clinical + action-claim review: the dose-change prohibition
            // has no branch where it does not apply, and a general question is exactly where a
            // model volunteers dosing advice.
            AdvisedAnswer advised = llmCallContextHolder.runWith(turnContext,
                    () -> chain.completeChat(systemPrompt, turnCtx, history, request.getContent()));
            answer = advised.answer();
            degraded = advised.degraded();
        } else if (gear == TurnGear.CHAT) {
            answer = llmCallContextHolder.runWith(turnContext,
                    () -> companionLlm.completeSmart(systemPrompt, turnCtx, history, request.getContent()));
        } else {
            // mezo-rj214.7: the LIVE pipeline (spec §5) — plan -> execute -> answer, with a replan
            // lap for ANALYSIS turns that hit a data gap. A null pipelined answer means the planner
            // produced nothing usable, and the turn falls straight to the UNCHANGED legacy branches
            // below (spec §8: degraded, but an answer) — the fallback the whole migration leans on.
            PipelineAnswer pipelined = properties.turn().pipelineEnabled()
                    ? pipelineAnswerGuarded(userId, conversationId, gear, systemPrompt, turnCtx,
                            history, request.getContent(), today, audit, turnContext)
                    : null;
            if (pipelined != null) {
                answer = pipelined.answer();
                pipelineOutcomes = pipelined.outcomes();
                if (chain != null) {
                    String pipelinedAnswer = pipelined.answer();
                    AdvisedAnswer advised = llmCallContextHolder.runWith(turnContext,
                            () -> chain.review(routed.systemPrompt(), routed.turnContext(), history,
                                    request.getContent(), pipelinedAnswer, null, null));
                    answer = advised.answer();
                    degraded = advised.degraded();
                }
            } else if (chain != null) {
                // V1.3: the advisor chain owns the LLM round(s) — retry-once, degraded on 2nd failure
                AdvisedAnswer advised = llmCallContextHolder.runWith(turnContext,
                        () -> chain.complete(systemPrompt, turnCtx, history, request.getContent(),
                                toolRegistry.callbacks(audit), toolRegistry.toolContext(userId, audit)));
                answer = advised.answer();
                degraded = advised.degraded();
            } else {
                answer = llmCallContextHolder.runWith(turnContext,
                        () -> companionLlm.complete(systemPrompt, turnCtx, history, request.getContent(),
                                toolRegistry.callbacks(audit), toolRegistry.toolContext(userId, audit)));
            }
        }
        // mezo-8z79: same guard as the streamed path — a blank answer is a failed turn. Here the
        // whole method is ONE transaction, so throwing also rolls the user row back; the FE's
        // catch-and-refetch then leaves the thread exactly as it was before the send.
        if (answer == null || answer.isBlank()) {
            throw new SystemRuntimeErrorException(
                    SystemMessage.error(ChatStreamService.EMPTY_ANSWER_CODE).build());
        }
        // W3.1/W2.4: ambient refs (Memory, then GraphNode) join the audit AFTER the LLM round — tool
        // refs are the answer's own provenance and win the per-turn ref cap.
        memory.refs().forEach(ref -> audit.addRef(ref.kind(), ref.id(), ref.label()));
        // S9.7 Task 4: ONE choke point for both provenance halves, never mixing the two truths in
        // one row — the PIPELINE branch's plan-truth outcomes (lap 1, or lap1+replan merged) when
        // present, otherwise the LEGACY tool-loop's ran-truth list. This REPLACES the previous bare
        // audit.toToolCallsEnvelope() argument; TurnProvenance reproduces the same ask shape for a
        // legacy turn (type "read", same name, same compact args, why null — pinned in
        // ChatServiceIT's scripted-tool test) and additionally now persists tool_outcomes, which a
        // legacy turn never wrote before this task.
        TurnProvenance.Built provenance = TurnProvenance.build(
                pipelineOutcomes != null ? pipelineOutcomes : audit.toolOutcomes(),
                conversationProperties);
        // W3.1b: the answer also DISCLOSES what it was given — the same items, on the row
        AiMessageEntity assistant = persistMessage(conversation, userId, AiMessageEntity.ROLE_ASSISTANT,
                answer, provenance.ask(), provenance.result(), audit.toRefsEnvelope(), degraded,
                RecalledMemoriesEnvelope.withExtra(audit.recalled() == null ? memory.recalled() : audit.recalled(),
                        routed.extra()));

        touchConversation(conversation, request.getContent());
        // V1.2: post-turn extraction trigger — the async listener runs AFTER this turn commits
        eventPublisher.publishEvent(new ChatTurnCompleted(userId, userRow.getId(), request.getContent(),
                assistant.getId(), answer, userRow.isExtractionBlocked(),
                turnPaused(userId, userRow.getCreatedAt())));
        finishAnswer(userId, conversationId, assistant, mode, request.getContent(), answer, manifest);
        return withActions(userId, conversationId, audit, mapper.toMessageResponse(assistant, userRow.getId()));
    }

    /**
     * mezo-p2tr — anchored conversations: the server-generated opening turn. Called by {@link
     * ConversationService#create} AFTER the conversation row is saved, only when a context was
     * given. Assembles the SAME anchored system prompt every turn gets, then calls the LLM with
     * empty history, no tools, and {@link #KICKOFF_PROMPT} as the user content — persisting ONLY
     * the assistant row (the kickoff itself is never written as a user message, so it never shows
     * up in the transcript or the history window). Swallow-and-log on ANY failure: the conversation
     * simply stays empty, exactly as a plain {@code createConversation()} call would leave it.
     */
    @Transactional
    public void openingTurn(UUID userId, UUID conversationId) {
        try {
            AiConversationEntity conversation = conversationService.getOwned(userId, conversationId);
            LocalDate today = today(conversation);
            String systemPrompt = stableSystemPrompt(userId, conversation);
            String day = dayBlock(AiFeature.CHAT_OPENING, userId, conversation, today, gate.proactive());
            String turnCtx = conversationProperties.enabled()
                    ? conversationContext(userId, conversation, today, day, "")
                    : turnContext(AiFeature.CHAT_OPENING, userId, conversation, today, day,
                    knowledgeFactService.renderPromptBlock(userId), "", "", gate.proactive());
            // mezo-ozri.8: tagged like every other LLM entry point. Without this the turn books as
            // feature='unknown' in the cost reports AND — since mezo-ozri.6 — it is the one chat
            // call that never passes the per-user budget gate, which lives inside runWith. A
            // refusal there throws, and the catch below swallows it: an out-of-budget account
            // simply gets a silent, empty conversation instead of a 429 on a turn it never asked for.
            String answer = llmCallContextHolder.runWith(
                    LlmCallContext.of(AiFeature.CHAT_OPENING, "opening_turn", "conversation", conversationId),
                    () -> conversationProperties.enabled()
                            ? companionLlm.completeSmart(systemPrompt, turnCtx, List.of(), KICKOFF_PROMPT)
                            : companionLlm.complete(
                            systemPrompt, turnCtx, List.of(), KICKOFF_PROMPT, List.of(), Map.of()));
            if (answer == null || answer.isBlank()) {
                log.warn("Opening turn for conversation {} produced no text — conversation stays empty",
                        conversationId);
                return;
            }
            persistMessage(conversation, userId, AiMessageEntity.ROLE_ASSISTANT,
                    answer, null, null, null, false, null);
            conversation.setLastMessageAt(Instant.now());
            conversationRepository.save(conversation);
        } catch (RuntimeException e) {
            log.warn("Opening turn failed for conversation {} — conversation stays empty", conversationId, e);
        }
    }

    /**
     * The canonical prompt order, unchanged since mezo-q71s but now delivered in TWO halves
     * (mezo-ozri.5): voice [stable] → snapshot (V0.3) → [Heti adatok] anchored-conversation block
     * (mezo-p2tr, "" for a plain conversation) → top-N facts (V1.1) → fresh pattern-facts
     * acknowledgment (V3.3) → [Karakter] dossier block (mezo-1gim.8, "" unless both the character
     * and companion switches are on) → [Rólad tanultam] pragmatic profile (W4.3, "" when the
     * profile is archived/absent) → [Emlékek] ambient recall (W3.1) → TONE_REMINDER
     * (mezo-q71s, always last). The history travels as real prior messages, not a transcript here.
     *
     * <p>On the conversation-first path (mezo-rj214.7's single volatile assembly), the volatile
     * half now ends with the full confirmed-facts block instead of stopping at the personal-context
     * snapshot (facts-always, mezo-d6ivw.8) — see {@link #conversationContext}.
     *
     * <p>This method returns the STABLE half only — the voice, and nothing that changes between
     * turns. It is what the provider caches: it sits in front of the 46 tool schemas in the request
     * the adapter builds, so anything volatile placed here would invalidate the tool definitions'
     * cache entry on every single turn and re-bill them at the full input rate.
     */
    private String stableSystemPrompt(UUID userId, AiConversationEntity conversation) {
        String voice = !conversationProperties.enabled() ? SYSTEM_PROMPT
                : chatActions.getIfAvailable() == null ? ConversationTurnService.VOICE
                : ConversationTurnService.VOICE_WITH_CARDS;
        // Boop B3 (mezo-r36n9.13): one voice in the native app — Boop, never "Mezo". Only the identity
        // line differs, so a Boop conversation's stable half is its own (equally cacheable) prompt.
        // mezo-r36n9.503: the answering provider's own style rules, "" for a provider that has none (OpenAI, Gemini)
        return promptPersona.render(userId, (conversation.isBoop() ? voice.replace(MEZO_IDENTITY, BOOP_IDENTITY) : voice)
                + properties.llm().chatStyle() + memoryFence.systemRule());
    }

    /**
     * Boop B3 (mezo-r36n9.13): a Boop conversation's "today" is the owner's calendar day
     * ({@code mezo.wearable.zone}); a web conversation keeps the server's date, unchanged.
     */
    private LocalDate today(AiConversationEntity conversation) {
        return conversation.isBoop() ? ownerToday.today() : LocalDate.now();
    }

    /** What the owner's life gives a turn: the week the conversation is about, if any, then the shared day. */
    private String dayBlock(AiFeature feature, UUID userId, AiConversationEntity conversation, LocalDate today,
            OpenAreas areas) {
        // mezo-r36n9.585: the shared context tells today, the days before and the longer-lived states
        DailyMessagesSource written = conversation.isBoop() ? dailyMessages.getIfAvailable() : null;
        return promptPersona.render(userId, anchoredBlock(feature, userId, conversation, today, areas))
            + chatDay.render(feature, chatDay.read(userId, today), areas)
            + (conversation.isBoop() ? "\n" + ChatDay.RULE : "")
            + (written == null ? "" : written.chatBlock(userId, today));
    }

    /**
     * Everything one turn's gear decides, decided once: the gear itself, whatever retrieval it
     * earned, and the two prompt halves that follow from both.
     *
     * @param memory {@link ChatMemoryPayload#empty()} on a CHAT turn — nothing was resolved
     * @param turnContext the VOLATILE half: lightened on CHAT, the full snapshot otherwise
     */
    private record RoutedContext(TurnGear gear, ChatMemoryPayload memory, String systemPrompt,
                                 String turnContext, PeopleRecall.Result people, String stableContext,
                                 List<Turn> history, ContextManifestEnvelope manifest) {

        /** The disclosure items a tool recall must not drop: people (S8). mezo-r36n9.371: facts no longer ride
         *  here — the used ones arrive after the answer from AnswerAttribution. */
        List<RecalledMemoriesEnvelope.Item> extra() {
            return List.copyOf(people.items());
        }
    }

    /**
     * Route the turn, then assemble exactly the context that gear earns (spec 2026-09-16 §6.5).
     *
     * <p>The single place both turn paths share (mezo-rj214.7). {@code sendMessage} and
     * {@code prepareTurn} carried a byte-identical copy of this branch, held together only by a
     * comment on each site asking the next reader not to let them drift — which is not a mechanism.
     * A drift here is invisible in testing: the two paths would simply answer the same question
     * with different context, and both would still pass.
     *
     * <p>A CHAT turn skips {@code chatMemoryContextAdapter.resolve(..)} entirely: it triggers an
     * embedding call and a graph traversal that a tool-free, data-free turn has no use for.
     */
    private RoutedContext routeAndAssemble(UUID userId, AiConversationEntity conversation,
            String userContent, List<Turn> history, LocalDate today, List<ChatMemoryItem> forgotten,
            AnswerMode mode, TurnDay turnDay) {
        // Atlas 1.3 (forget-v2): "felejtsd el mindent" forgets nothing and asks which scope — answered without memories
        boolean askScope = chatForgetService.intent(userContent) == ForgetIntent.Verdict.ASK_SCOPE;
        // Atlas 4.4 (fast-recall): the one network hop of the recall starts now, under the reads that follow
        QueryEmbedding embedding = askScope ? null : startRecallEmbedding(userContent, history, mode);
        // Atlas 4.2 (sensitivity-gate): which areas this question opens, decided once for every block of the turn
        OpenAreas areas = gate.forQuestion(userId, conversation.getId(), userContent);
        String day = turnDay == null ? dayBlock(AiFeature.CHAT, userId, conversation, today, areas) : turnDay.block();
        PeopleRecall.Result people = recallPeople(userId, userContent, today, areas);
        String blocks = askScope
                ? chatMemoryBlocks.forgetScopeBlock(userId) + chatMemoryBlocks.pauseBlock(userId)
                : memoryBlocks(userId, conversation, forgotten, people.block(), userContent);
        if (conversationProperties.enabled()) {
            // mezo-r36n9.18: Boop searches memory before every question again ("mindig keres, mint régen").
            // Only the [Emlékek] block joins the context — facts are rendered whole by conversationContext. mezo-r36n9.371: which facts the answer
            // used is decided after the answer by AnswerAttribution, no longer by text similarity here.
            // Atlas 3.1 (mezo-r36n9.485.27): the picture is composed ONCE per turn, here on the turn's thread — the
            // stable block, the question's detail and the recall's allowed facts all come from it; null while off
            var picture = knowledgeFactService.turnPicture(userId, userContent, areas);
            if (atlas.contextBudget()) {
                return budgetedContext(userId, conversation, userContent, history, today, day, mode, askScope, picture,
                        people, blocks, areas, embedding);
            }
            ChatMemoryPayload memory = askScope ? ChatMemoryPayload.empty()
                    : conversationRecall(userId, conversation, userContent, history, today,
                            picture == null ? null : picture.recallableFactIds(), null, embedding);
            // mezo-r36n9.391: facts + the experts' dossier change rarely, so they ride the STABLE system prompt
            // (the provider's cached prefix) instead of the volatile context after „Ma” and the memories
            String stable = stableContext(userId, picture);
            return new RoutedContext(TurnGear.CHAT, memory, stableSystemPrompt(userId, conversation) + stable,
                    conversationContext(userId, conversation, today, day,
                            fenced("Emlékek", memory.memoriesBlock())
                                    // Atlas 3.1 (user-model): the question's domain detail — "" while the switch is off
                                    + (askScope ? "" : fenced("Kép rólad", detailBlock(userId, picture, areas))
                                            + fenced("Karakter", openedCharacter(userId, areas)))
                                    + blocks), people, stable, history, null);
        }
        TurnGear gear = turnGearRouter.route(userContent);
        boolean recalls = gear != TurnGear.CHAT && !askScope;
        ChatMemoryPayload memory = recalls
                ? chatMemoryContextAdapter.resolve(userId, conversation.getId(), userContent, history, today)
                : ChatMemoryPayload.empty();
        // Atlas 5.2a: the recall brings memories, never the fact dump (the retired recall used to bring both), so
        // this path renders the facts the question opens itself — the conversation path has them in its stable half
        String facts = recalls ? knowledgeFactService.renderPromptBlock(userId, areas) : "";
        String turnContext = gear == TurnGear.CHAT
                ? chatGearContext(userId, today, day, blocks)
                : turnContext(AiFeature.CHAT, userId, conversation, today, day, facts,
                        memory.memoriesBlock(), blocks, areas);
        return new RoutedContext(gear, memory, stableSystemPrompt(userId, conversation), turnContext, people, "",
                history, null);
    }

    /**
     * Atlas 4.1 (mezo-r36n9.485.12, switch {@code context-budget}): the conversation branch above with one character
     * budget — same blocks, same order, same wording. Every fixed block is rendered first; the picture's detail and
     * the recall share what is left of the personal budget (the recall by the question's depth), and the stored
     * history gives way when the whole request is over the total. The stable half never depends on the question.
     */
    private RoutedContext budgetedContext(UUID userId, AiConversationEntity conversation, String userContent,
            List<Turn> history, LocalDate today, String day, AnswerMode mode, boolean askScope,
            io.mrkuhne.mezo.feature.companion.usermodel.service.UserModelService.TurnPicture picture,
            PeopleRecall.Result people, String blocks, OpenAreas areas, QueryEmbedding embedding) {
        var limits = atlas.contextLimits();
        ContextDepth depth = ContextPlan.depth(userContent, mode);
        String stable = stableContext(userId, picture);
        String system = stableSystemPrompt(userId, conversation) + stable;
        String base = conversationContext(userId, conversation, today, day, "");
        // Atlas 4.2: what the question opens of the dossier; its place is counted like every fixed block's
        String openedDossier = askScope ? "" : openedCharacter(userId, areas);
        int fixed = stable.length() + base.length() + blocks.length() + openedDossier.length();

        String compact = picture == null ? "" : picture.compactBlock();
        String wholeDetail = askScope ? "" : detailBlock(userId, picture, areas);
        String detail = ContextBudget.detail(depth, limits, fixed, wholeDetail);
        List<String> said = java.util.stream.Stream.concat(
                java.util.stream.Stream.of(compact, detail)
                        .flatMap(block -> ContextBudget.saidLines(block).stream()),
                picture == null ? java.util.stream.Stream.<String>empty() : picture.siblingTexts().stream()).toList();
        RecallPlan plan = ContextBudget.recallPlan(depth, limits, fixed + detail.length(), said,
                ContextBudget.saidOfPeople(people.block()));
        ChatMemoryPayload memory = askScope || depth == ContextDepth.NONE ? ChatMemoryPayload.empty()
                : conversationRecall(userId, conversation, userContent, history, today,
                        picture == null ? null : picture.recallableFactIds(detail), plan, embedding);
        // the planned recall fits already; the cut is a guard
        String memories = ContextBudget.fitLines(memory.memoriesBlock(), plan.maxChars());

        String context = base + fenced("Emlékek", memories)
                + fenced("Kép rólad", detail) + fenced("Karakter", openedDossier) + blocks;
        ContextBudget.History kept = ContextBudget.trimHistory(history,
                ContextBudget.historyRoom(limits, system.length() + context.length() + userContent.length()),
                limits.keepMessages());
        if (kept.over()) {
            log.warn("Context budget: conversation {} is over the total with only its never-trimmed parts "
                    + "({} prompt, {} context, {} history chars)", conversation.getId(), system.length(),
                    context.length(), ContextBudget.chars(kept.turns()));
        }
        var manifest = manifestOf(conversation, () -> {
            ContextManifest building = new ContextManifest(depth)
                    .block("voice", system.length() - stable.length(), 0, 0)
                    .block("picture", compact.length(), ContextBudget.saidLines(compact).size(), 0)
                    .block("dossier", stable.length() - compact.length(), 0, 0)
                    .block("context", base.length(), 0, 0)
                    .block("recall", memories.length(), ContextBudget.saidLines(memories).size(),
                            lines(memory.memoriesBlock()) - lines(memories))
                    .block("detail", detail.length(), lines(detail), lines(wholeDetail) - lines(detail))
                    .block("people_notes", blocks.length(), people.items().size(), 0)
                    .block("history", ContextBudget.chars(kept.turns()), kept.turns().size(), kept.droppedTurns())
                    .block("question", userContent.length(), 1, 0);
            if (!openedDossier.isEmpty()) {
                building.block("opened_dossier", openedDossier.length(), lines(openedDossier), 0);
            }
            if (picture != null) {
                picture.promptFacts().forEach((id, text) -> {
                    if (compact.contains(text) || detail.contains(text)) {
                        building.item(RecalledMemoriesEnvelope.KIND_KNOWLEDGE_FACT, id, null, text, false);
                    }
                });
            }
            List<RecalledMemoriesEnvelope.Item> recalled =
                    memory.recalled() == null ? List.of() : memory.recalled().items();
            for (int i = 0; i < recalled.size(); i++) {
                var item = recalled.get(i);
                building.item(item.kind(), item.refId(), item.memoryItemId(), item.gist(),
                        memory.shortened().contains(i));
            }
            // a person's row stays when one thing about them is forgotten, so no hash of what was known
            people.items().forEach(item -> building.item(item.kind(), item.refId(), null, null, false));
            return building.build();
        });
        return new RoutedContext(TurnGear.CHAT, memory, system, context, people, stable, kept.turns(), manifest);
    }

    private static int lines(String block) {
        return ContextBudget.saidLines(block).size();
    }

    /** The manifest is a record of the turn, never a reason for the turn to fail. */
    private static ContextManifestEnvelope manifestOf(AiConversationEntity conversation,
            java.util.function.Supplier<ContextManifestEnvelope> build) {
        try {
            return build.get();
        } catch (RuntimeException e) {
            log.warn("No context manifest for a turn of conversation {}", conversation.getId(), e);
            return null;
        }
    }

    /** mezo-r36n9.18: stamps the answer mode on the answer row; the follow-ups arrive later (mezo-r36n9.318). */
    private void finishAnswer(UUID userId, UUID conversationId, AiMessageEntity assistant, AnswerMode mode,
            String question, String answer, ContextManifestEnvelope manifest) {
        assistant.setAnswerMode(mode.wire());
        assistant.setContextManifest(manifest); // Atlas 4.1: null while context-budget is off
        // mezo-r36n9.458 (D7): the smart model made it unless the turn was fast or the budget degraded it
        assistant.setServedSmart(mode != AnswerMode.FAST
                && !llmCallContextHolder.levelFor("companion_chat").atLeast(LlmBudgetLevel.DEGRADED));
        // mezo-r36n9.371: the app waits for the post-hoc check while it is pending
        assistant.setRecalledMemories(RecalledMemoriesEnvelope.withAttribution(assistant.getRecalledMemories(),
                AnswerAttribution.applies(mode, answer)
                        ? RecalledMemoriesEnvelope.ATTRIBUTION_PENDING : RecalledMemoriesEnvelope.ATTRIBUTION_SKIPPED));
        messageRepository.save(assistant);
        // after commit, in the background — the app picks them up with its after-answer poll
        UUID messageId = assistant.getId();
        followUpSuggester.suggestLater(userId, conversationId, mode, question, answer,
                found -> followUpStore.store(messageId, found));
        // mezo-r36n9.321: which experts' views the answer built on („Szakértők” under the answer)
        councilAttribution.attributeLater(userId, conversationId, mode, question, answer,
                used -> followUpStore.storeCouncil(messageId, used));
        // mezo-r36n9.371: which memories and facts the answer built on („Erre építettem”)
        answerAttribution.attributeLater(userId, conversationId, messageId, mode, question, answer);
    }

    /** Atlas 4.4: null when this turn will not recall, or when an early start gains nothing — then it is as before. */
    private QueryEmbedding startRecallEmbedding(String question, List<Turn> history, AnswerMode mode) {
        if (!conversationProperties.enabled() || !conversationRecall.enabled()
                || atlas.contextBudget() && ContextPlan.depth(question, mode) == ContextDepth.NONE) {
            return null;
        }
        return chatMemoryContextAdapter.startEmbedding(question, history);
    }

    /** mezo-r36n9.18: a recall failure never fails a turn — the answer simply comes without memories. */
    private ChatMemoryPayload conversationRecall(UUID userId, AiConversationEntity conversation, String userContent,
            List<Turn> history, LocalDate today, java.util.Set<UUID> recallableFactIds, RecallPlan plan,
            QueryEmbedding embedding) {
        if (!conversationRecall.enabled()) {
            return ChatMemoryPayload.empty();
        }
        try {
            return chatMemoryContextAdapter.resolve(userId, conversation.getId(), userContent, history, today,
                    recallableFactIds, plan, embedding);
        } catch (RuntimeException e) {
            log.warn("Ambient recall failed for conversation {}; answering without memories", conversation.getId(), e);
            return ChatMemoryPayload.empty();
        }
    }

    private String actionBlock(UUID userId, UUID conversationId) {
        ChatActionPort port = chatActions.getIfAvailable();
        return port == null ? "" : port.contextBlock(userId, conversationId);
    }

    /** mezo-r36n9.407: saves the cards the turn prepared with the answer and puts them on the response. */
    private MessageResponse withActions(UUID userId, UUID conversationId, ToolCallAudit audit, MessageResponse answer) {
        ChatActionPort port = chatActions.getIfAvailable();
        if (port != null && !audit.proposals().isEmpty()) {
            answer.setActions(port.store(userId, conversationId, answer.getId(), audit.proposals()));
        }
        return answer;
    }

    private String conversationContext(UUID userId, AiConversationEntity conversation, LocalDate today, String day,
            String memoryBlocks) {
        return promptPersona.render(userId, "\n\n[Beszélgetés]\nMa: " + today + "\n"
                + "A beszélgetési előzmény korlátozott ablak; régebbi részlet kérésre lekérhető.\n")
                // Boop B3 (mezo-r36n9.13): the "Ma" block — planner and answerer both read this context
                + day
                + fenced("Személyes háttér", personalContextAssembler.render(userId, today))
                // facts + [Karakter]: in the stable half since mezo-r36n9.391 (stableContext)
                // mezo-r36n9.407: the conversation's action cards and what became of them
                + actionBlock(userId, conversation.getId())
                // S8 (mezo-d6ivw.12): per-turn memory honesty — "" on an ordinary turn
                + memoryBlocks;
    }

    /**
     * mezo-r36n9.391 — the conversation path's rarely-changing background, sent at the front of the prompt so the
     * provider's prompt cache can reuse it from question to question: facts-always (mezo-d6ivw.8: confirmed facts
     * are identity, not data lookup; preamble in FACTS_HEADER) and the experts' [Karakter] dossier (mezo-r36n9.321,
     * "" when empty or switched off). The planner gets the same text at the end of its own stable prompt.
     */
    private String stableContext(UUID userId,
            io.mrkuhne.mezo.feature.companion.usermodel.service.UserModelService.TurnPicture picture) {
        // Atlas 3.1 (user-model): the turn's compact picture instead of the dump
        return fenced(picture != null ? "Kép rólad" : "Megerősített tények",
                        picture != null ? picture.compactBlock() : knowledgeFactService.renderChatPromptBlock(userId))
                + fenced("Karakter", characterBlock(userId, gate.always()));
    }

    /** The question's detail of the picture; without the picture, the facts its areas open (Atlas 4.2). */
    private String detailBlock(UUID userId,
            io.mrkuhne.mezo.feature.companion.usermodel.service.UserModelService.TurnPicture picture, OpenAreas areas) {
        return picture == null ? knowledgeFactService.renderOpenedFacts(userId, areas) : picture.detailBlock();
    }

    /** Atlas 1.4: one memory-derived block inside the data fence (unchanged while trust-fence is off). */
    private String fenced(String source, String block) {
        return memoryFence.wrap(source, block);
    }

    /** S8 (mezo-d6ivw.12): the deterministic forget pre-screen — null when the message is not a
     *  forget request, the forgotten items (possibly empty) when it is. Runs BEFORE the user row
     *  is persisted, so "the latest turn" is always an earlier one. */
    private List<ChatMemoryItem> forgetIfAsked(UUID userId, UUID conversationId, String content) {
        return chatForgetService.intent(content) == ForgetIntent.Verdict.FORGET_LATEST
                ? chatForgetService.forgetLatest(userId, conversationId) : null;
    }

    /** S8: every memory-honesty block of the volatile half, in one place. */
    private String memoryBlocks(UUID userId, AiConversationEntity conversation, List<ChatMemoryItem> forgotten,
            String peopleBlock, String userContent) {
        return fenced("Emberek", peopleBlock)
                // Atlas 1.4: these two fence only their stored lines — their headers are the app's own instructions
                + chatMemoryBlocks.conversationBlock(userId, conversation.getId())
                + chatMemoryBlocks.forgetBlock(userId, forgotten)
                // Atlas memória review A3b (forget-v2): sounds like a forget request but none ran — say so honestly
                + (forgotten == null ? chatMemoryBlocks.notForgottenBlock(userId, userContent) : "")
                // Atlas 2.3 (explicit-remember): „jegyezd meg” — confirm briefly, or say there was nothing to remember
                + chatMemoryBlocks.rememberBlock(userId, userContent)
                // Atlas 2.3 follow-up (mezo-r36n9.485.29): the PREVIOUS „jegyezd meg” kept nothing — say so honestly
                + (forgotten == null ? chatMemoryBlocks.rememberFailedBlock(userId, conversation.getId(), userContent) : "")
                // mezo-rrjxe: last, so it overrides the voice's "megjegyzem a háttérben" promise
                + chatMemoryBlocks.pauseBlock(userId);
    }

    /** S8: deterministic people recall — EMPTY when the switch is off (bean absent). */
    private PeopleRecall.Result recallPeople(UUID userId, String content, LocalDate today, OpenAreas areas) {
        PeopleRecall recall = peopleRecall.getIfAvailable();
        return recall == null ? PeopleRecall.Result.EMPTY : recall.recall(userId, content, today, areas);
    }

    /** S8: the forget request's own row — never extracted, and it remembers what it forgot. */
    private AiMessageEntity markForgetRow(AiMessageEntity userRow, List<ChatMemoryItem> forgotten) {
        if (forgotten == null) {
            return userRow;
        }
        userRow.setExtractionBlocked(true);
        userRow.setForgottenMemories(ForgottenMemoriesEnvelope.ofOrNull(forgotten));
        return messageRepository.saveAndFlush(userRow);
    }

    /**
     * Sync-path twin of {@link ChatStreamService#runPipelinePreStream}: {@link #pipelineAnswer}
     * itself never throws by construction ({@link PlanExecutor} always turns a per-step failure
     * into an honest {@link ToolCallAudit.ToolOutcome} and never propagates it) — but the planner
     * and answerer calls it makes (via {@link TurnPlanner} / {@link TurnAnswerer}) hit an LLM
     * provider directly, and a provider failure (timeout, 5xx, malformed response) must not sink
     * the whole turn. Mirrors the streamed path's guard exactly: an answer via the caller's legacy
     * tool-loop fallback beats an error (spec §8's philosophy applies here too).
     */
    private PipelineAnswer pipelineAnswerGuarded(UUID userId, UUID conversationId, TurnGear gear, String systemPrompt,
            String turnCtx, List<Turn> history, String content, LocalDate today, ToolCallAudit audit,
            LlmCallContext turnContext) {
        try {
            return llmCallContextHolder.runWith(turnContext,
                    () -> pipelineAnswer(userId, conversationId, gear, systemPrompt, turnCtx,
                            history, content, today, audit, null));
        } catch (RuntimeException e) {
            log.warn("Turn pipeline failed on the sync path — falling back to the legacy tool loop", e);
            return null;
        }
    }

    /**
     * The live plan→execute→answer path (spec §5). Returns null when the planner produced no
     * usable plan — the caller falls back to the legacy tool-loop (spec §8: degraded, but an
     * answer). One turn = one audit: the plan is capped to the REMAINING budget (companion.md,
     * "Three seams") so the envelopes stay within max-calls-per-turn.
     *
     * <p>Package-private (mezo-rj214.7 S9.6, fix round 1 finding 4): {@link ChatStreamService}
     * reuses this and {@link #capToRemainingBudget} for the streamed path, the same way it already
     * reaches {@link #prepareTurn}/{@link #completeTurn}. Takes scalars rather than {@link
     * RoutedContext}: that record is {@code private} to this class, so a package-private caller in
     * another class could never have passed one in — the streamed path could not reach this method
     * at all before this signature change.
     *
     * @param onPhase mezo-rj214.7 S9.6 Task 2 — the phase-seam callback, nullable (the sync {@link
     *                #sendMessage} path passes {@code null}; {@link ChatStreamService}'s stream
     *                wiring supplies the real emitter, Task 3). Fires {@link TurnPhase#RETRIEVING}
     *                right before each lap's {@code planExecutor.execute} call and {@link
     *                TurnPhase#ANSWERING} right before each lap's {@code turnAnswerer.answer} call
     *                — never {@link TurnPhase#PLANNING}, which belongs to the caller at attempt
     *                start (see the class javadoc).
     */
    PipelineAnswer pipelineAnswer(UUID userId, UUID conversationId, TurnGear gear, String systemPrompt,
                          String turnContext, List<Turn> history, String content, LocalDate today,
                          ToolCallAudit audit, Consumer<TurnPhase> onPhase) {
        boolean replanAllowed = gear == TurnGear.ANALYSIS
                && properties.turn().replan().maxLaps() > 0;
        // Task 6 fix round 1 finding I2: lap 1 — plan -> cap -> execute -> build the volatile
        // half — used to be duplicated verbatim in ChatStreamService's LOOKUP branch. It now
        // lives ONCE, in planAndExecuteVolatile below, and both call sites share it.
        PlanLapResult lap1 = planAndExecuteVolatile(userId, conversationId, gear, turnContext,
                history, content, today, audit, replanAllowed, onPhase);
        if (lap1 == null) {
            return null;
        }
        notify(onPhase, TurnPhase.ANSWERING);
        String answer = llmCallContextHolder.runWith(
                LlmCallContext.of(AiFeature.CHAT, "answer", "conversation", conversationId),
                () -> turnAnswerer.answer(systemPrompt, lap1.volatileHalf(), history, content));

        Optional<String> gap = TurnAnswerer.dataGapReason(answer);
        if (gap.isEmpty() || !replanAllowed) {
            // A marker on a gear that never offered it is model noise; guardAgainstMarker strips
            // it defensively so it can never persist as an assistant message either way.
            return toPipelineAnswer(guardAgainstMarkerLogged(answer), lap1.outcomes());
        }
        String hint = content + "\n\n[KIEGÉSZÍTÉS] Az előző körből hiányzó adat: " + gap.get();
        Optional<ValidatedPlan> replanned = llmCallContextHolder.runWith(
                LlmCallContext.of(AiFeature.CHAT_PLAN, "plan_replan", "conversation", conversationId),
                () -> turnPlanner.plan(history, hint, today));
        List<ToolCallAudit.ToolOutcome> merged = new ArrayList<>(lap1.outcomes());
        if (replanned.isPresent()) {
            CappedPlan secondCapped = capToRemainingBudget(replanned.get(), audit);
            // mirrors the other RETRIEVING gate in planAndExecuteVolatile — keep both in sync
            // (empty plans must not narrate retrieval)
            if (!secondCapped.plan().isEmpty()) {
                notify(onPhase, TurnPhase.RETRIEVING);
            }
            merged.addAll(planExecutor.execute(secondCapped.plan(), userId, audit));
            merged.addAll(secondCapped.dropped());
        }
        String lapTwoVolatile = turnAnswerer.buildReplanVolatile(turnContext, merged);
        notify(onPhase, TurnPhase.ANSWERING);
        String lapTwoAnswer = llmCallContextHolder.runWith(
                LlmCallContext.of(AiFeature.CHAT, "answer_replan", "conversation", conversationId),
                () -> turnAnswerer.answer(systemPrompt, lapTwoVolatile, history, content));
        // S9.7 Task 4: `merged` — lap 1 AND the replan lap, in that order — is the FINAL plan-truth
        // list a replanned turn persists. Threaded out via PipelineAnswer rather than an
        // out-parameter (task 4 brief) since it used to die right here once this method returned.
        return toPipelineAnswer(guardAgainstMarkerLogged(lapTwoAnswer), merged);
    }

    /** Null-propagating wrapper (fix round 1's marker guard can still veto the whole turn here,
     *  same as before PipelineAnswer existed): a null answer means "no pipeline answer at all",
     *  never a {@link PipelineAnswer} with a null {@code answer()}. */
    private static PipelineAnswer toPipelineAnswer(String answer, List<ToolCallAudit.ToolOutcome> outcomes) {
        // Fix round (minor finding 2): the record reads as immutable but used to wrap the caller's
        // live ArrayList (lap1.outcomes() / merged) verbatim — nothing mutates it today, but
        // List.copyOf makes the contract actually hold rather than merely look like it does.
        return answer == null ? null : new PipelineAnswer(answer, outcomes == null ? null : List.copyOf(outcomes));
    }

    /**
     * {@link #pipelineAnswer}'s result: the answer text AND the plan-truth outcome list that
     * produced it (S9.7 Task 4) — lap 1's list on the no-replan exit, the lap1+replan {@code
     * merged} list on the replan exit. {@code sendMessage}'s pipeline branch persists {@code
     * outcomes()} via {@link TurnProvenance#build}; {@link ChatStreamService} (the streamed twin)
     * also threads {@code outcomes()} through to persisted provenance.
     */
    record PipelineAnswer(String answer, List<ToolCallAudit.ToolOutcome> outcomes) {}

    /**
     * Null-guard helper for the phase-seam callback (mezo-rj214.7 S9.6 Task 2): the sync path
     * passes {@code null} on purpose (no stream to narrate to), so every emission point goes
     * through here instead of calling {@code onPhase.accept(..)} directly.
     */
    private static void notify(Consumer<TurnPhase> onPhase, TurnPhase phase) {
        if (onPhase != null) {
            onPhase.accept(phase);
        }
    }

    /**
     * Lap 1 shared by {@link #pipelineAnswer} and the streamed LOOKUP path (Task 6 fix round 1
     * finding I2): plan -> cap to remaining budget -> execute -> build the volatile half. Package
     * private, like {@link #capToRemainingBudget}, so {@link ChatStreamService} can call it
     * directly instead of keeping its own copy of this mechanics. Returns {@code null} when the
     * planner produced no usable plan — the same "caller falls back to legacy" contract {@link
     * #pipelineAnswer} already has.
     *
     * <p>Returns the executed {@code outcomes} alongside the built volatile half — not a bare
     * {@code String} — because {@link #pipelineAnswer}'s replan lap needs lap 1's outcomes to
     * build the MERGED digest for its second answering call, and they cannot be re-derived from
     * {@code audit} afterwards: {@link #capToRemainingBudget}'s synthetic "budget exhausted"
     * outcomes for a dropped step never go through {@code audit.recordCall}, so {@code
     * audit.toolOutcomes()} would silently lose them.
     *
     * @param onPhase mezo-rj214.7 S9.6 Task 2 — nullable phase-seam callback (see {@link
     *                #pipelineAnswer}'s javadoc); fires {@link TurnPhase#RETRIEVING} once a usable
     *                plan exists, right before {@code planExecutor.execute}.
     */
    PlanLapResult planAndExecuteVolatile(UUID userId, UUID conversationId, TurnGear gear,
            String turnContext, List<Turn> history, String content, LocalDate today,
            ToolCallAudit audit, boolean replanAllowed, Consumer<TurnPhase> onPhase) {
        Optional<ValidatedPlan> planned = llmCallContextHolder.runWith(
                LlmCallContext.of(AiFeature.CHAT_PLAN, "plan", "conversation", conversationId),
                () -> turnPlanner.plan(history, content, today));
        if (planned.isEmpty()) {
            return null;
        }
        CappedPlan capped = capToRemainingBudget(planned.get(), audit);
        // mirrors the RETRIEVING gate in the replan lap — keep both in sync (empty plans must
        // not narrate retrieval)
        if (!capped.plan().isEmpty()) {
            notify(onPhase, TurnPhase.RETRIEVING);
        }
        List<ToolCallAudit.ToolOutcome> outcomes = new ArrayList<>(
                planExecutor.execute(capped.plan(), userId, audit));
        outcomes.addAll(capped.dropped());
        String volatileHalf = turnAnswerer.buildVolatile(turnContext, outcomes, gear, replanAllowed);
        return new PlanLapResult(volatileHalf, outcomes);
    }

    /** What {@link #planAndExecuteVolatile} built for its caller: the volatile half ready to
     *  answer against, plus the outcomes that produced it — used by {@link #pipelineAnswer}'s replan
     *  lap and threaded through the streamed path to persisted provenance. */
    record PlanLapResult(String volatileHalf, List<ToolCallAudit.ToolOutcome> outcomes) {}

    /**
     * Defensive backstop (fix round 1 finding 1): {@link TurnAnswerer#DATA_GAP_MARKER} must never
     * persist as an assistant message — not on the no-replan exit, not on the lap-2 exit, and not
     * on the stray-marker-on-a-gear-that-never-offered-it corner. Returns {@code null} whenever the
     * marker is present so the answer propagates as a pipeline failure and the caller's legacy
     * fallback answers fully: a full answer beats a broken one.
     *
     * <p>Package-private static, next to {@link #pipelineAnswer}, so {@link
     * ChatServiceMarkerGuardTest} can exercise it directly without a Spring context.
     */
    static String guardAgainstMarker(String answer) {
        return TurnAnswerer.dataGapReason(answer).isPresent() ? null : answer;
    }

    /**
     * {@link #pipelineAnswer}'s own wrapper around {@link #guardAgainstMarker} (minor finding 3):
     * the guard itself stays {@code static}+pure — {@link ChatServiceMarkerGuardTest} exercises it
     * without a Spring context — so the log line lives here instead, at the instance-level call
     * sites, logged exactly once per discarded leak instead of duplicated at both return statements.
     */
    private String guardAgainstMarkerLogged(String answer) {
        String guarded = guardAgainstMarker(answer);
        if (guarded == null && answer != null) {
            log.warn("Answer discarded — data-gap marker leaked outside the replan contract");
        }
        return guarded;
    }

    /**
     * Result of {@link #capToRemainingBudget}: the steps that still fit the remaining per-turn
     * budget, plus honest synthetic outcomes (fix round 1 finding 2) for whichever steps did not —
     * {@link #pipelineAnswer} appends {@code dropped} AFTER the executed outcomes, in plan order,
     * so the answerer's digest shows the drop instead of silently answering with fewer facts than
     * the plan asked for.
     *
     * <p>Package-private, not {@code private} (Task 6): a {@code private} nested type stays
     * inaccessible to a same-package caller even through {@code var} — the member itself is not
     * accessible once the declaring type is not, regardless of the member's own modifier (JLS
     * 6.6.1) — so {@link ChatStreamService}'s pre-stream LOOKUP execution could read
     * {@code capToRemainingBudget}'s return value but never call {@code plan()}/{@code dropped()}
     * on it while this stayed {@code private}.
     */
    record CappedPlan(ValidatedPlan plan, List<ToolCallAudit.ToolOutcome> dropped) {}

    /**
     * Package-private for the same reason as {@link #pipelineAnswer} (Task 6 reuse): a caller in
     * {@code ChatStreamService} can invoke this and read {@code plan()}/{@code dropped()} off the
     * result via {@code var} — {@link CappedPlan} itself is package-private too, so the type never
     * needs to be spelled out at the call site.
     */
    CappedPlan capToRemainingBudget(ValidatedPlan plan, ToolCallAudit audit) {
        int remaining = Math.max(0, properties.tools().maxCallsPerTurn() - audit.callCount());
        if (plan.steps().size() <= remaining) {
            return new CappedPlan(plan, List.of());
        }
        List<ToolCallAudit.ToolOutcome> dropped = plan.steps().stream()
                .skip(remaining)
                .map(step -> new ToolCallAudit.ToolOutcome(
                        step.tool(), argsJson(step), RecordingToolCallback.BUDGET_EXHAUSTED, step.why()))
                .toList();
        ValidatedPlan cappedPlan = new ValidatedPlan(
                List.copyOf(plan.steps().subList(0, remaining)), plan.rejections());
        return new CappedPlan(cappedPlan, dropped);
    }

    /** Best-effort JSON of a dropped step's args, for its synthetic {@link ToolCallAudit.ToolOutcome}. */
    private String argsJson(TurnPlan.PlanStep step) {
        try {
            return objectMapper.writeValueAsString(step.args());
        } catch (Exception e) {
            log.warn("Failed to serialize dropped plan step args for {}; substituting an empty object",
                    step.tool(), e);
            return "{}";
        }
    }

    /**
     * The VOLATILE half, in the order the javadoc above describes. Concatenated with NOTHING between
     * the halves: {@code stableSystemPrompt(..) + turnContext(..)} is character-for-character the
     * single string this pair replaced (mezo-ozri.5) — the audit column, the fake's prefix dispatch
     * and its {@code system=[…]} echo all depend on that identity.
     */
    private String turnContext(
            AiFeature feature,
            UUID userId,
            AiConversationEntity conversation,
            LocalDate today,
            String day,
            String factsBlock,
            String memoriesBlock,
            String memoryBlocks,
            OpenAreas areas) {
        return promptPersona.render(userId, contextSnapshotAssembler.workedOut(feature, userId, today, areas)
                + day
                + fenced("Megerősített tények", factsBlock)
                + fenced("Új minták", knowledgeFactService.renderNewPatternFactsBlock(userId))
                + fenced("Megfigyelések", reflectionBlock(userId, areas))
                + fenced("Karakter", characterBlock(userId, areas)))
                + fenced("Személyes háttér", personalContextAssembler.render(userId, today))
                + promptPersona.render(userId, fenced("Emlékek", memoriesBlock)
                + memoryBlocks
                + TONE_REMINDER);
    }

    /**
     * The volatile half for a CHAT-gear turn (spec 2026-09-16 §6.5): the voice's companion pieces
     * only. No snapshot digest, no week, no facts, no reflection, no character, no memories, no
     * graph — a turn that needs none of the user's data should not pay to carry all of it.
     */
    private String chatGearContext(UUID userId, LocalDate today, String day, String memoryBlocks) {
        return promptPersona.render(userId, "\n\nMa: " + today + "\n" + day
                + memoryBlocks + TONE_REMINDER)
                + fenced("Személyes háttér", personalContextAssembler.render(userId, today));
    }

    /** mezo-p2tr: "" for a plain conversation (no anchor); the [Heti adatok] block otherwise. */
    private String anchoredBlock(AiFeature feature, UUID userId, AiConversationEntity conversation, LocalDate today,
            OpenAreas areas) {
        return conversation.getContextKind() == null ? "" : weekContextRenderer.render(userId,
                conversation.getContextKind(), conversation.getContextDate(), today, areas,
                feature.profile().orElseThrow().shows(FactType.MENTION));
    }

    /**
     * mezo-eq85.3: in a hypothesis-seeded thread the user's words ARE the evidence, so every user
     * turn is appended as a {@code user_reply} event. Swallow-and-log on any failure: a reflection
     * bookkeeping problem must never cost the user their chat turn.
     *
     * <p>The catch below only holds because {@code recordChatReply} runs {@code REQUIRES_NEW}
     * (see {@link ReflectionReplyRecorder}). Were it to join this turn's transaction, its throw
     * would set rollback-only and the swallowed failure would resurface as an
     * {@code UnexpectedRollbackException} at commit — the turn lost anyway.
     */
    private void recordSeedReply(UUID userId, AiConversationEntity conversation, String content) {
        if (conversation.getSeedPatternId() == null) {
            return;
        }
        ReflectionReplyRecorder recorder = reflectionReplyRecorder.getIfAvailable();
        if (recorder == null) {
            return;
        }
        try {
            recorder.recordChatReply(userId, conversation.getSeedPatternId(), content);
        } catch (RuntimeException e) {
            log.warn("Could not record the chat reply for seed pattern {} — the turn continues",
                    conversation.getSeedPatternId(), e);
        }
    }

    /** mezo-eq85.3: what Mezo is currently watching — "" when Reflexió is off or nothing is open. */
    private String reflectionBlock(UUID userId, OpenAreas areas) {
        ReflectionPromptBlock block = reflectionPromptBlock.getIfAvailable();
        return block == null ? "" : block.render(userId, areas);
    }

    /** mezo-1gim.8: the [Karakter] dossier's contribution — "" when the bean is absent (either
     *  switch off) or the dossier has nothing worth injecting. */
    private String characterBlock(UUID userId, OpenAreas areas) {
        CharacterPromptSource source = characterPromptSource.getIfAvailable();
        return source == null ? "" : source.render(userId, areas);
    }

    /** Atlas 4.2: the part of the dossier the question's areas open beyond the stable one. */
    private String openedCharacter(UUID userId, OpenAreas areas) {
        CharacterPromptSource source = characterPromptSource.getIfAvailable();
        return source == null ? "" : source.renderOpened(userId, gate.always(), areas);
    }

    private List<AiMessageEntity> loadWindow(UUID userId, UUID conversationId) {
        PageRequest page = PageRequest.of(0, conversationProperties.enabled()
                ? conversationProperties.historyMessages() : properties.chat().historyWindow());
        // Atlas 1.3 (forget-v2): a forgotten turn — the blocked user row and its paired reply — leaves the model's window
        return (chatForgetService.hidesForgottenHistory()
                ? messageRepository.historyForModel(conversationId, userId, page)
                : messageRepository.findByConversationIdAndCreatedByAndDeletedFalseOrderByCreatedAtDesc(
                        conversationId, userId, page))
                .reversed();
    }

    /**
     * NOTE (S9.7 + mezo-rj214.10 unification): {@code conversationProperties.enabled()} is a
     * rollback switch for HISTORY RENDERING only — whether prior turns are replayed with their
     * stored tool evidence. It is NOT a switch for provenance persistence: both persistence call
     * sites always write the two envelopes built by {@link TurnProvenance}, in either mode.
     */
    private List<Turn> historyFor(UUID userId, AiConversationEntity conversation) {
        var rows = loadWindow(userId, conversation.getId());
        if (conversation.isBoop() && conversation.isDaily()) {
            // mezo-r36n9.18: a Boop THREAD keeps its whole history; only the daily conversation is windowed.
            // Boop B3 (mezo-r36n9.13, spec §7.6): only today's turns — yesterday's facts never mix with
            // today's pushed "Ma" block. Today = the owner's calendar day.
            var startOfToday = ownerToday.startOfToday();
            rows = rows.stream().filter(r -> r.getCreatedAt() != null && !r.getCreatedAt().isBefore(startOfToday))
                    .toList();
        }
        chatFileService.markFiles(userId, rows); // mezo-r36n9.314: "[Fájl: name — note]" on rows that carried one
        // Atlas 1.4 (tool-parity): rows older than the newest forget replay without their stored tool evidence
        return conversationProperties.enabled()
                ? conversationHistory.turns(rows, toolEvidenceCutoff.forOwner(userId)) : toTurns(rows);
    }

    /**
     * Az ablak entitásai -> a port provider-független Turn-jei, legrégebbitől a legújabbig.
     *
     * <p>mezo-8z79: üres tartalmú sorok KIMARADNAK. A blank-guard óta ilyen sor már nem keletkezik,
     * de a 2026-08-23 előtt bekerültek ott vannak az adatbázisban — és egy üres {@code
     * AssistantMessage} part-ot a Gemini elutasíthat, ami visszamenőleg megmérgezné az egész szálat.
     * A szűrés ezért nem a guard duplikálása, hanem a MÁR meglévő sorok elleni védelem.
     */
    private static List<Turn> toTurns(List<AiMessageEntity> window) {
        return window.stream()
                .filter(message -> message.getContent() != null && !message.getContent().isBlank())
                .map(message -> new Turn(
                        AiMessageEntity.ROLE_USER.equals(message.getRole()) ? Role.USER : Role.ASSISTANT,
                        ChatPhotoService.withPhotoNote(message, message.getContent())))
                .toList();
    }

    private AiMessageEntity persistMessage(AiConversationEntity conversation, UUID userId, String role,
            String content, ToolCallsEnvelope toolCalls, ToolOutcomesEnvelope toolOutcomes, RefsEnvelope refs,
            boolean degraded, RecalledMemoriesEnvelope recalled) {
        AiMessageEntity message = new AiMessageEntity();
        message.setConversation(conversation);
        message.setCreatedBy(userId);
        message.setRole(role);
        // mezo-r36n9.407: the cards' prompt markers never reach the owner, even if the model copies one
        message.setContent(AiMessageEntity.ROLE_ASSISTANT.equals(role) ? ChatActionPort.withoutMarkers(content) : content);
        message.setToolCalls(toolCalls);
        message.setToolOutcomes(toolOutcomes);
        message.setRefs(refs);
        message.setRecalledMemories(recalled);
        message.setDegraded(degraded);
        // saveAndFlush so the two rows of a turn get distinct created_at (history ordering key)
        return messageRepository.saveAndFlush(message);
    }

    private void touchConversation(AiConversationEntity conversation, String userContent) {
        conversation.setLastMessageAt(Instant.now());
        // Boop B3 (mezo-r36n9.13): a Boop conversation keeps its date title (set at create)
        if (conversation.getTitle() == null && !conversation.isBoop()) {
            int max = properties.chat().titleMaxChars();
            conversation.setTitle(
                    userContent.length() <= max ? userContent : userContent.substring(0, max));
        }
        conversationRepository.save(conversation);
    }
}
