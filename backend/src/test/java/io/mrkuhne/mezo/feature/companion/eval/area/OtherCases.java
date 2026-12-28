package io.mrkuhne.mezo.feature.companion.eval.area;

import io.mrkuhne.mezo.api.dto.MesoPlanGenerateRequest;
import io.mrkuhne.mezo.api.dto.RecipeBreakdownResponse;
import io.mrkuhne.mezo.api.dto.RecipeImportDraft;
import io.mrkuhne.mezo.api.dto.RecipeImportLine;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.api.dto.SportSessionCreateRequest;
import io.mrkuhne.mezo.api.dto.WorkshopTurnRequest;
import io.mrkuhne.mezo.feature.character.entity.TeamChatThreadEntity;
import io.mrkuhne.mezo.feature.character.repository.TeamChatLineRepository;
import io.mrkuhne.mezo.feature.character.repository.TeamChatThreadRepository;
import io.mrkuhne.mezo.feature.character.service.edition.TeamCharacter;
import io.mrkuhne.mezo.feature.character.service.chat.TeamChatCast;
import io.mrkuhne.mezo.feature.character.service.chat.TeamChatService;
import io.mrkuhne.mezo.feature.character.service.edition.EditionCandidate;
import io.mrkuhne.mezo.feature.character.service.edition.EditionGenre;
import io.mrkuhne.mezo.feature.character.service.edition.EditionVoiceWriter;
import io.mrkuhne.mezo.feature.character.service.edition.GuestSeed;
import io.mrkuhne.mezo.feature.companion.eval.AreaCases;
import io.mrkuhne.mezo.feature.companion.eval.EvalCase;
import io.mrkuhne.mezo.feature.companion.flags.entity.FlagPayloadEnvelope;
import io.mrkuhne.mezo.feature.companion.flags.service.FlagVerdict;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.companion.service.MesoReviewGenerator;
import io.mrkuhne.mezo.feature.pantry.entity.PantryCatalogEntity;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.feature.pantry.repository.PantryCatalogRepository;
import io.mrkuhne.mezo.feature.pantry.service.PantryQuickAddService;
import io.mrkuhne.mezo.feature.people.repository.MentionRepository;
import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEntity;
import io.mrkuhne.mezo.feature.proactive.service.AdviceCandidate;
import io.mrkuhne.mezo.feature.proactive.service.AdviceCardService;
import io.mrkuhne.mezo.feature.proactive.service.CompanionMessageGenerator;
import io.mrkuhne.mezo.feature.recipe.entity.RecipeEntity;
import io.mrkuhne.mezo.feature.recipe.entity.RecipeIngredientEntity;
import io.mrkuhne.mezo.feature.recipe.repository.RecipeRepository;
import io.mrkuhne.mezo.feature.recipe.service.RecipeBreakdownService;
import io.mrkuhne.mezo.feature.recipe.service.RecipeCookedService;
import io.mrkuhne.mezo.feature.recipe.service.RecipeWorkshopService;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.MesoWeekProposalEntity;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseCatalogRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.MesoWeekProposalRepository;
import io.mrkuhne.mezo.feature.train.repository.MesocycleReportRepository;
import io.mrkuhne.mezo.feature.train.repository.MesocycleRepository;
import io.mrkuhne.mezo.feature.train.service.MesoPlanGeneratorService;
import io.mrkuhne.mezo.feature.train.service.MesocycleReportService;
import io.mrkuhne.mezo.feature.train.service.SportService;
import io.mrkuhne.mezo.feature.train.service.TechniqueAiRefiner;
import io.mrkuhne.mezo.feature.train.service.WeekProposalService;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.FlagLogPopulator;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.MentionPopulator;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.WaterLogPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.function.Supplier;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.ObjectMapper;

/**
 * The "other" area of the full measure (mezo-r36n9.534): the functions that run in production and belong to no other
 * area — the proactive feed, recipe and pantry helpers, the team wall, training helpers and the one-shot chat send.
 * Every case starts from a seeded persona, or an empty new user where the function reads no persona.
 *
 * <p>Case input, per key:
 * <ul>
 *   <li>feed, people, advice, meso review: {@code events}, applied in order on top of the persona. Types:
 *       {@code sleep}, {@code weight}, {@code water}, {@code checkin}, {@code journal}, {@code meal} (all on the case's
 *       day), {@code sport} (a logged session that day), {@code gym_slot} (a planned gym day), {@code forget} (the
 *       persona's last N days of one log are missing), {@code person} (a known person with this week's mentions);</li>
 *   <li>advice: also {@code flag}, {@code interventionKey}, {@code eyebrow}, {@code facts}, {@code suggestions},
 *       {@code fallback}: the card the rule engine would hand over;</li>
 *   <li>team chat: {@code flag} with its frozen {@code payload} (open), or the clearing evidence over an already open
 *       thread (resolve);</li>
 *   <li>edition voice: {@code candidates}, the evening's source records;</li>
 *   <li>technique: {@code days} (exercises by catalogue slug, {@code technique} + {@code source} = the owner's own
 *       pick), {@code priorities}, {@code style}, {@code week}.</li>
 * </ul>
 *
 * <p>The functions that speak at a fixed hour (midday, evening, hydration, morning) are run at that hour.
 */
public class OtherCases implements AreaCases {

    static final String MORNING = "proactive_feed/morning";
    static final String MIDDAY = "proactive_feed/midday";
    static final String EVENING = "proactive_feed/evening";
    static final String HYDRATION = "proactive_feed/hydration";
    static final String SLEEP = "proactive_feed/sleep";
    static final String WEIGHT = "proactive_feed/weight";
    static final String PEOPLE = "proactive_feed/people";
    static final String ADVICE = "proactive_feed/advice";
    static final String PROSE = "recipe_breakdown/prose";
    static final String VOICE = "character_edition/voice";
    static final String CHAT_OPEN = "team_chat/open";
    static final String CHAT_RESOLVE = "team_chat/resolve";
    static final String PANTRY = "pantry_quick_add/estimate";
    static final String COOKED = "recipe_cooked/extract";
    static final String COOKED_MATCH = "recipe_cooked/match";
    static final String WORKSHOP = "recipe_workshop/turn";
    static final String TECHNIQUE = "train_technique/refine";
    static final String MESO_REVIEW = "meso_review/generate";
    static final String MESO_PLAN = "train_meso_plan/generate";
    static final String SEND = "companion_chat/send";

    private static final ZoneId ZONE = ZoneId.of("Europe/Budapest");
    private static final String CLOCK_OFFSET = "mezo.eval.clock-offset-s";
    /** The harness pins the clock here. */
    private static final LocalTime PINNED = LocalTime.of(10, 0);
    private static final Duration PROSE_LIMIT = Duration.ofMinutes(3);
    private static final List<String> NO_DELOAD = List.of("MEV", "MEV", "MAV", "MAV", "MRV", "Deload");
    private static final List<String> DAY_LABELS = List.of("Hét", "Sze", "Pén");

    private final CompanionMessageGenerator feed;
    private final AdviceCardService advice;
    private final RecipeBreakdownService breakdown;
    private final ObjectProvider<EditionVoiceWriter> editionVoice;
    private final ObjectProvider<TeamChatService> teamChat;
    private final PantryQuickAddService quickAdd;
    private final RecipeCookedService cooked;
    private final RecipeWorkshopService workshop;
    private final TechniqueAiRefiner refiner;
    private final WeekProposalService proposals;
    private final MesoReviewGenerator mesoReview;
    private final MesocycleReportService reports;
    private final MesoPlanGeneratorService mesoPlan;
    private final ChatService chat;
    private final SportService sports;
    private final RecipeRepository recipes;
    private final PantryCatalogRepository catalog;
    private final ExerciseCatalogRepository exerciseCatalog;
    private final ExerciseRepository exercises;
    private final MesocycleRepository mesocycles;
    private final MesocycleReportRepository mesoReports;
    private final MesoWeekProposalRepository proposalRows;
    private final TeamChatThreadRepository threads;
    private final TeamChatLineRepository lines;
    private final MentionRepository mentions;
    private final SleepLogPopulator sleepLogs;
    private final WeightLogPopulator weights;
    private final WaterLogPopulator water;
    private final CheckInPopulator checkIns;
    private final JournalPopulator journal;
    private final MealPopulator meals;
    private final TrainPopulator train;
    private final PersonPopulator people;
    private final MentionPopulator mentionRows;
    private final FlagLogPopulator flagLog;
    private final PantryItemPopulator pantryItems;
    private final AiConversationPopulator conversations;
    private final JdbcTemplate jdbc;
    private final ObjectMapper json;
    private final TransactionTemplate tx;

    /** What prepare made and run needs, per case user. */
    private final Map<UUID, UUID> made = new ConcurrentHashMap<>();

    public OtherCases(CompanionMessageGenerator feed, AdviceCardService advice, RecipeBreakdownService breakdown,
                      ObjectProvider<EditionVoiceWriter> editionVoice, ObjectProvider<TeamChatService> teamChat,
                      PantryQuickAddService quickAdd, RecipeCookedService cooked, RecipeWorkshopService workshop,
                      TechniqueAiRefiner refiner, WeekProposalService proposals, MesoReviewGenerator mesoReview,
                      MesocycleReportService reports, MesoPlanGeneratorService mesoPlan, ChatService chat,
                      SportService sports, RecipeRepository recipes, PantryCatalogRepository catalog,
                      ExerciseCatalogRepository exerciseCatalog, ExerciseRepository exercises,
                      MesocycleRepository mesocycles, MesocycleReportRepository mesoReports,
                      MesoWeekProposalRepository proposalRows, TeamChatThreadRepository threads,
                      TeamChatLineRepository lines, MentionRepository mentions, SleepLogPopulator sleepLogs,
                      WeightLogPopulator weights, WaterLogPopulator water, CheckInPopulator checkIns,
                      JournalPopulator journal, MealPopulator meals, TrainPopulator train, PersonPopulator people,
                      MentionPopulator mentionRows, FlagLogPopulator flagLog, PantryItemPopulator pantryItems,
                      AiConversationPopulator conversations, JdbcTemplate jdbc, ObjectMapper json,
                      PlatformTransactionManager transactionManager) {
        this.feed = feed;
        this.advice = advice;
        this.breakdown = breakdown;
        this.editionVoice = editionVoice;
        this.teamChat = teamChat;
        this.quickAdd = quickAdd;
        this.cooked = cooked;
        this.workshop = workshop;
        this.refiner = refiner;
        this.proposals = proposals;
        this.mesoReview = mesoReview;
        this.reports = reports;
        this.mesoPlan = mesoPlan;
        this.chat = chat;
        this.sports = sports;
        this.recipes = recipes;
        this.catalog = catalog;
        this.exerciseCatalog = exerciseCatalog;
        this.exercises = exercises;
        this.mesocycles = mesocycles;
        this.mesoReports = mesoReports;
        this.proposalRows = proposalRows;
        this.threads = threads;
        this.lines = lines;
        this.mentions = mentions;
        this.sleepLogs = sleepLogs;
        this.weights = weights;
        this.water = water;
        this.checkIns = checkIns;
        this.journal = journal;
        this.meals = meals;
        this.train = train;
        this.people = people;
        this.mentionRows = mentionRows;
        this.flagLog = flagLog;
        this.pantryItems = pantryItems;
        this.conversations = conversations;
        this.jdbc = jdbc;
        this.json = json;
        this.tx = new TransactionTemplate(transactionManager);
    }

    @Override
    public String area() {
        return "other";
    }

    @Override
    public Set<String> features() {
        return Set.of(MORNING, MIDDAY, EVENING, HYDRATION, SLEEP, WEIGHT, PEOPLE, ADVICE, PROSE, VOICE, CHAT_OPEN,
            CHAT_RESOLVE, PANTRY, COOKED, WORKSHOP, TECHNIQUE, MESO_REVIEW, MESO_PLAN, SEND);
    }

    @Override
    public Set<String> stages() {
        return Set.of(COOKED_MATCH);
    }

    /** A sent turn's follow-ups and attribution run on their own pools, each inside a 15 second time box. */
    @Override
    public Duration quiet(EvalCase c) {
        return SEND.equals(c.feature()) ? Duration.ofSeconds(16) : AreaCases.super.quiet(c);
    }

    // --- prepare ----------------------------------------------------------------------------

    @Override
    public void prepare(EvalCase c, UUID user) {
        switch (c.feature()) {
            case MORNING, MIDDAY, EVENING, HYDRATION, SLEEP, WEIGHT, PEOPLE, ADVICE -> apply(c, user);
            case PROSE -> made.put(user, recipe(c, user));
            case CHAT_OPEN -> {
                apply(c, user);
                flagLog.raise(user, str(c.input(), "flag"), "write",
                    json.convertValue(c.input().get("payload"), FlagPayloadEnvelope.class));
            }
            case CHAT_RESOLVE -> {
                apply(c, user);
                openThread(c, user);
            }
            case COOKED -> list(c.input(), "pantry").forEach(name -> ownFood(user, (String) name));
            case WORKSHOP -> list(c.input(), "pantry").forEach(name -> ownFood(user, (String) name));
            case TECHNIQUE -> made.put(user, proposal(c, user));
            case MESO_REVIEW -> made.put(user, endedRun(c, user));
            case SEND -> made.put(user, conversations.conversation(user).getId());
            default -> {
                // voice, pantry estimate, meso plan: the input alone.
            }
        }
    }

    private void apply(EvalCase c, UUID user) {
        LocalDate day = c.asOf();
        for (Map<String, Object> e : maps(c.input(), "events")) {
            switch (str(e, "type")) {
                case "sleep" -> {
                    forget(user, "sleep_log", "date", day);
                    sleepLogs.createSleepLog(user, day, decimal(e, "hours"), integer(e, "quality"));
                }
                case "weight" -> weights.createWeightLog(user, day, decimal(e, "kg"));
                case "water" -> water.createWaterLog(user, day, integer(e, "ml"));
                case "checkin" -> checkIns.createCheckIn(user, day, str(e, "slot"), integer(e, "energy"),
                    integer(e, "stress"), null, null, str(e, "note"));
                case "journal" -> journal.createEntry(user, day, str(e, "text"), "quickinput");
                case "meal" -> meal(user, day, e);
                case "sport" -> sports.logSportSession(user, SportSessionCreateRequest.builder()
                    .sport(str(e, "sport")).date(day).time(str(e, "time")).duration(integer(e, "minutes")).build());
                case "gym_slot" -> train.createGymSlot(user, day.getDayOfWeek().getValue() - 1, str(e, "time"));
                case "forget" -> forget(user, e, day);
                case "person" -> person(user, day, e);
                default -> throw new IllegalArgumentException("unknown event " + e + " in " + c.id());
            }
        }
    }

    private void meal(UUID user, LocalDate day, Map<String, Object> e) {
        String slot = str(e, "slot");
        LocalTime at = switch (slot) {
            case "breakfast" -> LocalTime.of(7, 30);
            case "lunch" -> LocalTime.of(12, 15);
            case "snack" -> LocalTime.of(16, 0);
            default -> LocalTime.of(19, 30);
        };
        meals.createMealWithItems(user, day, slot, day.atTime(at).atZone(ZONE).toInstant(),
            List.of(new MealPopulator.Line(str(e, "name"), integer(e, "kcal").toString(),
                integer(e, "proteinG").toString(), integer(e, "carbsG").toString(), integer(e, "fatG").toString(),
                (short) 2)));
    }

    /** The persona's logs of the last N days (the case's day included) are missing. */
    private void forget(UUID user, Map<String, Object> e, LocalDate day) {
        LocalDate from = day.minusDays(integer(e, "days"));
        switch (str(e, "what")) {
            case "sleep" -> forget(user, "sleep_log", "date", from);
            case "weight" -> forget(user, "weight_log", "date", from);
            case "checkin" -> forget(user, "check_in", "date", from);
            case "meals" -> forget(user, "meal", "meal_date", from);
            case "water" -> forget(user, "water_log", "log_date", from);
            default -> throw new IllegalArgumentException("unknown forget " + e);
        }
    }

    private void forget(UUID user, String table, String dateColumn, LocalDate from) {
        jdbc.update("update " + table + " set is_deleted = true where created_by = ? and " + dateColumn + " >= ?",
            user, java.sql.Date.valueOf(from));
    }

    private void person(UUID user, LocalDate day, Map<String, Object> e) {
        var person = people.createPerson(user, str(e, "name"), str(e, "relationship"), str(e, "affect"));
        for (Map<String, Object> m : maps(e, "mentions")) {
            var row = mentionRows.createMention(user, person.getId(),
                day.minusDays(integer(m, "daysAgo")).atTime(8, 0).atZone(ZONE).toInstant(), str(m, "tone"));
            row.setExcerpt(str(m, "excerpt"));
            mentions.saveAndFlush(row);
        }
    }

    private UUID recipe(EvalCase c, UUID user) {
        RecipeEntity recipe = new RecipeEntity();
        recipe.setCreatedBy(user);
        recipe.setName(str(c.input(), "name"));
        recipe.setCategory(str(c.input(), "category"));
        recipe.setServings(1);
        recipe.setPrepMins(15);
        recipe.setTags(List.of());
        recipe.setStarred(false);
        recipe.setNovaDominant((short) 1);
        int order = 0;
        for (Map<String, Object> l : maps(c.input(), "lines")) {
            RecipeIngredientEntity line = new RecipeIngredientEntity();
            line.setRecipe(recipe);
            line.setCreatedBy(user);
            line.setPantryItemId(ownFood(user, str(l, "name")).getId());
            line.setAmount(decimal(l, "grams"));
            line.setUnit("g");
            line.setLineOrder(order++);
            line.setSnapshotName(str(l, "name"));
            line.setSnapshotPer(new BigDecimal("100"));
            line.setSnapshotBasisUnit("g");
            line.setSnapshotKcal(decimal(l, "kcal"));
            line.setSnapshotProteinG(decimal(l, "proteinG"));
            line.setSnapshotCarbsG(decimal(l, "carbsG"));
            line.setSnapshotFatG(decimal(l, "fatG"));
            line.setSnapshotFiberG(decimal(l, "fiberG"));
            line.setSnapshotSugarG(decimal(l, "sugarG"));
            line.setSnapshotSaltG(decimal(l, "saltG"));
            line.setSnapshotSaturatedFatG(decimal(l, "saturatedFatG"));
            recipe.getLines().add(line);
        }
        return recipes.saveAndFlush(recipe).getId();
    }

    /**
     * A food of the case user's own. A name another case user already owns as a draft would be invisible to this one
     * (the catalogue's name is unique), so the draft changes owner first.
     */
    private PantryItemEntity ownFood(UUID user, String name) {
        jdbc.update("update pantry_catalog set created_by = ? where lower(trim(name)) = lower(trim(?)) "
            + "and coalesce(brand, '') = '' and created_by is not null and status <> ?",
            user, name, PantryCatalogEntity.STATUS_VERIFIED);
        return pantryItems.createPricedFood(user, name, null, null, null, null);
    }

    private void openThread(EvalCase c, UUID user) {
        String flag = str(c.input(), "flag");
        TeamChatThreadEntity thread = new TeamChatThreadEntity();
        thread.setCreatedBy(user);
        thread.setFlagKey(flag);
        thread.setOwnerCharacter(TeamChatCast.ownerOf(flag).orElseThrow().key());
        thread.setGuestCharacter(TeamChatCast.guestOf(flag).map(TeamCharacter::key).orElse(null));
        thread.setStatus("OPEN");
        thread.setOpenedAt(at(c, PINNED).minus(1, ChronoUnit.DAYS));
        threads.saveAndFlush(thread);
    }

    /** A week's template days of a styled, technique-opted run, and its waiting manual review. */
    private UUID proposal(EvalCase c, UUID user) {
        int week = integer(c.input(), "week");
        MesocycleEntity meso = train.activeMesoStartedWeeksAgo(user, week - 1, NO_DELOAD.size(), NO_DELOAD);
        @SuppressWarnings("unchecked")
        Map<String, String> priorities = (Map<String, String>) c.input().get("priorities");
        meso.setMusclePriorities(priorities);
        meso.setTrainingStyle(str(c.input(), "style"));
        meso.setTechniquesEnabled(true);
        meso.setWeeklyReviewMode("manual");
        meso = mesocycles.saveAndFlush(meso);
        List<?> days = list(c.input(), "days");
        for (int d = 0; d < days.size(); d++) {
            WorkoutSessionEntity day = train.createWorkoutSession(user, meso.getId(), DAY_LABELS.get(d), "gym", d,
                "active");
            int order = 0;
            for (Object raw : (List<?>) days.get(d)) {
                @SuppressWarnings("unchecked")
                Map<String, Object> row = (Map<String, Object>) raw;
                UUID entry = exerciseCatalog.findBySlug(str(row, "slug")).orElseThrow().getId();
                ExerciseEntity exercise = train.createExercise(user, day.getId(), str(row, "name"), order++,
                    str(row, "muscle"), "isolation", entry);
                exercise.setWorkingSets(integer(row, "sets"));
                if (row.containsKey("technique")) {
                    exercise.setTechnique(str(row, "technique"));
                    exercise.setTechniqueSource(str(row, "source"));
                }
                train.save(day);
                exercises.saveAndFlush(exercise);
            }
        }
        // The review is built as production builds it, then copied out of a rolled-back transaction: a committed
        // one would start the refinement in the background, and that call belongs to run().
        MesocycleEntity run = meso;
        MesoWeekProposalEntity built = tx.execute(status -> {
            proposals.generateIfDue(user, mesocycles.findById(run.getId()).orElseThrow());
            MesoWeekProposalEntity p = proposalRows.findWeekly(user, run.getId(), week).orElseThrow();
            MesoWeekProposalEntity copy = new MesoWeekProposalEntity();
            copy.setCreatedBy(user);
            copy.setMesocycleId(p.getMesocycleId());
            copy.setWeek(p.getWeek());
            copy.setKind(p.getKind());
            copy.setStatus(p.getStatus());
            copy.setLines(new ArrayList<>(p.getLines()));
            copy.setPlanAfter(p.getPlanAfter());
            copy.setRestore(p.getRestore());
            copy.setGroups(p.getGroups());
            status.setRollbackOnly();
            return copy;
        });
        return proposalRows.saveAndFlush(built).getId();
    }

    /** The persona's run, ended today, with its pending report. */
    private UUID endedRun(EvalCase c, UUID user) {
        apply(c, user);
        int weeks = integer(c.input(), "weeks");
        UUID id = jdbc.queryForObject("select id from mesocycle where created_by = ? and is_deleted = false", UUID.class,
            user);
        MesocycleEntity run = mesocycles.findById(id).orElseThrow();
        run.setTitle(str(c.input(), "title"));
        run.setShortTitle(str(c.input(), "title"));
        run.setStartDate(c.asOf().minusWeeks(weeks));
        run.setEndDate(c.asOf().minusDays(1));
        run.setWeeks(weeks);
        run.setCurrentWeek(weeks);
        run.setPhaseCurve(new ArrayList<>(NO_DELOAD.subList(0, weeks)));
        reports.computeAndStore(mesocycles.saveAndFlush(run));
        return id;
    }

    // --- run --------------------------------------------------------------------------------

    @Override
    public Object run(EvalCase c, UUID user) {
        LocalDate day = c.asOf();
        return switch (c.feature()) {
            case MORNING -> atHour(LocalTime.of(6, 0), () -> text(feed.generateMorning(user, day)));
            case MIDDAY -> atHour(LocalTime.of(12, 30), () -> text(feed.generateWindow(user, day, "midday")));
            case EVENING -> atHour(LocalTime.of(20, 30), () -> text(feed.generateWindow(user, day, "evening")));
            case HYDRATION -> atHour(LocalTime.of(15, 0), () -> text(feed.generateHydrationCheckpoint(user, day)));
            case SLEEP -> text(feed.generateSleepReaction(user, day));
            case WEIGHT -> text(feed.generateWeightReaction(user, day));
            case PEOPLE -> text(feed.generatePeopleObservation(user, day));
            case ADVICE -> text(advice.deliver(user, candidate(c)).orElse(null));
            case PROSE -> prose(user);
            case VOICE -> required(editionVoice, "mezo.feature.team-edition.enabled").write(user, candidates(c));
            case CHAT_OPEN -> openChat(c, user);
            case CHAT_RESOLVE -> resolveChat(c, user);
            case PANTRY -> estimate(c, user);
            case COOKED -> cooked.fromCapture(user, str(c.input(), "text"), List.of());
            case WORKSHOP -> workshop.turn(user,
                json.convertValue(c.input().get("request"), WorkshopTurnRequest.class));
            case TECHNIQUE -> refine(user);
            case MESO_REVIEW -> review(user);
            case MESO_PLAN -> mesoPlan.generate(user,
                json.convertValue(c.input().get("request"), MesoPlanGenerateRequest.class));
            case SEND -> chat.sendMessage(user, made.get(user),
                new SendMessageRequest().content(str(c.input(), "message"))).getContent();
            default -> throw new IllegalArgumentException("unknown feature " + c.feature());
        };
    }

    /** Runs at the hour production runs it, by shifting the pinned clock; does nothing when no clock is pinned. */
    private static <T> T atHour(LocalTime hour, Supplier<T> body) {
        String pinned = System.getProperty(CLOCK_OFFSET);
        if (pinned == null) {
            return body.get();
        }
        System.setProperty(CLOCK_OFFSET,
            Long.toString(Long.parseLong(pinned) + Duration.between(PINNED, hour).toSeconds()));
        try {
            return body.get();
        } finally {
            System.setProperty(CLOCK_OFFSET, pinned);
        }
    }

    private static String text(CompanionMessageEntity message) {
        if (message == null) {
            return null;
        }
        return message.getContent().eyebrow() + "\n" + String.join("\n", message.getContent().body());
    }

    private static AdviceCandidate candidate(EvalCase c) {
        return AdviceCandidate.fromFlag(str(c.input(), "flag"), str(c.input(), "interventionKey"),
            str(c.input(), "eyebrow"), strings(c.input(), "facts"), strings(c.input(), "suggestions"),
            str(c.input(), "fallback"));
    }

    /** The card's own read path: the first call starts the prose in the background, the later ones poll it. */
    private RecipeBreakdownResponse prose(UUID user) {
        UUID id = made.get(user);
        Instant deadline = Instant.ofEpochMilli(System.currentTimeMillis()).plus(PROSE_LIMIT);
        RecipeBreakdownResponse response = breakdown.getOrGenerate(user, id);
        while (Boolean.TRUE.equals(response.getProsePending())
            && System.currentTimeMillis() < deadline.toEpochMilli()) {
            pause();
            response = breakdown.getOrGenerate(user, id);
        }
        return response;
    }

    private static void pause() {
        try {
            Thread.sleep(250);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new IllegalStateException(e);
        }
    }

    private static List<EditionCandidate> candidates(EvalCase c) {
        List<EditionCandidate> out = new ArrayList<>();
        for (Map<String, Object> raw : maps(c.input(), "candidates")) {
            String id = c.id() + "-" + out.size();
            List<GuestSeed> guests = maps(raw, "guests").stream()
                .map(g -> new GuestSeed(TeamCharacter.valueOf(str(g, "character")),
                    str(g, "fallback")))
                .toList();
            out.add(new EditionCandidate("pattern", id, TeamCharacter.valueOf(str(raw, "character")),
                EditionGenre.valueOf(str(raw, "genre")), str(raw, "title"), str(raw, "record"),
                strings(raw, "facts"), List.of(), false, false, null, null, guests));
        }
        return out;
    }

    private Object openChat(EvalCase c, UUID user) {
        return required(teamChat, "mezo.feature.team-chat.enabled")
            .open(user, str(c.input(), "flag"), at(c, PINNED), false)
            .map(thread -> threadLines(thread.getId())).orElse(null);
    }

    private Object resolveChat(EvalCase c, UUID user) {
        Map<String, Object> in = c.input();
        var evidence = new FlagVerdict.ClearEvidence(str(in, "metric"), number(in, "observed"),
            number(in, "threshold"), str(in, "detail"));
        return required(teamChat, "mezo.feature.team-chat.enabled")
            .resolve(user, str(in, "flag"), evidence, at(c, PINNED))
            .map(line -> threadLines(line.getThreadId())).orElse(null);
    }

    private List<Map<String, Object>> threadLines(UUID thread) {
        return lines.findByThreadIdAndDeletedFalseOrderByOccurredAtAsc(thread).stream()
            .map(line -> {
                Map<String, Object> out = new LinkedHashMap<>();
                out.put("kind", line.getKind());
                out.put("character", line.getCharacter());
                out.put("body", line.getBody());
                out.put("voiced", line.getVoiced());
                return out;
            })
            .toList();
    }

    private static <T> T required(ObjectProvider<T> provider, String property) {
        T bean = provider.getIfAvailable();
        if (bean == null) {
            throw new IllegalStateException("This case needs " + property + "=true (mezo.eval.overrides-file)");
        }
        return bean;
    }

    /** A refused name (not a food) is an answer too; anything else that fails stays a failure. */
    private Object estimate(EvalCase c, UUID user) {
        try {
            return quickAdd.look(user, str(c.input(), "name"));
        } catch (RuntimeException e) {
            if (String.valueOf(e.getMessage()).contains("PANTRY_QUICK_ADD_ESTIMATE_FAILED")) {
                return Map.of("rejected", true);
            }
            throw e;
        }
    }

    private Object refine(UUID user) {
        UUID id = made.get(user);
        refiner.refine(user, id);
        return tx.execute(status -> proposalRows.findById(id).orElseThrow().getLines().stream()
            .filter(line -> "technique".equals(line.kind()))
            .map(line -> {
                Map<String, Object> out = new LinkedHashMap<>();
                out.put("exercise", exercises.findById(line.exerciseId()).map(ExerciseEntity::getName).orElse(null));
                out.put("technique", line.toTechnique());
                out.put("challenge", line.challenge());
                out.put("reasons", line.reasons());
                out.put("note", line.note());
                return out;
            })
            .toList());
    }

    private String review(UUID user) {
        UUID run = made.get(user);
        mesoReview.generate(user, run);
        return mesoReports.findByMesocycleIdAndCreatedByAndDeletedFalse(run, user).orElseThrow().getAiEval();
    }

    // --- right ------------------------------------------------------------------------------

    @Override
    public Boolean right(EvalCase c, Object output) {
        if (c.expected() == null) {
            return null;
        }
        return switch (c.feature()) {
            case PANTRY -> rightEstimate(c, output);
            case COOKED -> rightMatches(c, output);
            default -> null;
        };
    }

    /** A non-food must be refused; a food's per-100 values must all sit inside the case's bands. */
    private static boolean rightEstimate(EvalCase c, Object output) {
        boolean rejected = output instanceof Map<?, ?> m && Boolean.TRUE.equals(m.get("rejected"));
        if (c.expected().has("rejected")) {
            return rejected;
        }
        if (!(output instanceof PantryQuickAddService.Found found)) {
            return false;
        }
        var facts = found.facts();
        return c.expected().get("basisUnit").asString().equals(facts.basisUnit())
            && inside(c, "kcal", facts.kcal()) && inside(c, "proteinG", facts.proteinG())
            && inside(c, "carbsG", facts.carbsG()) && inside(c, "fatG", facts.fatG());
    }

    private static boolean inside(EvalCase c, String field, Number value) {
        var band = c.expected().get(field);
        return value != null && value.doubleValue() >= band.get(0).asDouble()
            && value.doubleValue() <= band.get(1).asDouble();
    }

    /**
     * For every ingredient the case names by a word of the cook's own text: the row matched exactly that pantry food,
     * or nothing where the pantry holds no such food. A row left out altogether is wrong.
     */
    private static boolean rightMatches(EvalCase c, Object output) {
        if (!(output instanceof RecipeImportDraft draft)) {
            return false;
        }
        for (var expected : c.expected().get("matches").properties()) {
            String word = expected.getKey().toLowerCase(java.util.Locale.ROOT);
            RecipeImportLine line = draft.getLines().stream()
                .filter(l -> said(l).contains(word))
                .findFirst().orElse(null);
            if (line == null) {
                return false;
            }
            boolean matched = line.getMatch().getCatalogId() != null;
            if (expected.getValue().isNull() ? matched
                : !matched || !expected.getValue().asString().equalsIgnoreCase(line.getName())) {
                return false;
            }
        }
        return true;
    }

    private static String said(RecipeImportLine line) {
        return (line.getSourceText() + " " + line.getName()).toLowerCase(java.util.Locale.ROOT);
    }

    // --- input readers ----------------------------------------------------------------------

    private static Instant at(EvalCase c, LocalTime time) {
        return c.asOf().atTime(time).atZone(ZONE).toInstant();
    }

    private static String str(Map<String, Object> m, String key) {
        Object v = m.get(key);
        return v == null ? null : v.toString();
    }

    private static Integer integer(Map<String, Object> m, String key) {
        Object v = m.get(key);
        return v == null ? null : ((Number) v).intValue();
    }

    private static Double number(Map<String, Object> m, String key) {
        Object v = m.get(key);
        return v == null ? null : ((Number) v).doubleValue();
    }

    private static BigDecimal decimal(Map<String, Object> m, String key) {
        Object v = m.get(key);
        return v == null ? null : new BigDecimal(v.toString());
    }

    private static List<?> list(Map<String, Object> m, String key) {
        Object v = m.get(key);
        return v == null ? List.of() : (List<?>) v;
    }

    private static List<String> strings(Map<String, Object> m, String key) {
        return list(m, key).stream().map(Object::toString).toList();
    }

    @SuppressWarnings("unchecked")
    private static List<Map<String, Object>> maps(Map<String, Object> m, String key) {
        return (List<Map<String, Object>>) list(m, key);
    }
}
