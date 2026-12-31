package io.mrkuhne.mezo.feature.meal.service;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.techcore.json.ModelJson;
import io.mrkuhne.mezo.api.dto.FuelDayResponse;
import io.mrkuhne.mezo.api.dto.MealCoachVerdict;
import io.mrkuhne.mezo.api.dto.MealGlucoseTip;
import io.mrkuhne.mezo.api.dto.MealImproveRow;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.meal.service.MealCoachStore.LoadedMeal;
import io.mrkuhne.mezo.feature.nutrition.config.MealScoringProperties;
import io.mrkuhne.mezo.feature.nutrition.entity.MealBreakdownJson;
import io.mrkuhne.mezo.feature.nutrition.service.MealRole;
import io.mrkuhne.mezo.feature.nutrition.service.MealScoringService;
import io.mrkuhne.mezo.feature.train.service.RecoveryFuelMode;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService.Window;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.message.UserMessages;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import tools.jackson.databind.ObjectMapper;

/**
 * The LLM coach layer over the deterministic meal score (mezo-mr4n, spec
 * {@code 2026-07-27-llm-meal-coach-design.md}): ONE cheap-tier call turns a day's already-computed
 * numbers into Hungarian prose — a card-sized {@code tagline}, a 2-3 sentence {@code summary}, and
 * up to three {@code improve} rows. The numbers are NEVER the LLM's; only the envelope's prose
 * sockets are written ({@link MealCoachStore#writeProse}).
 *
 * <p>Verdicts cache in the meal's own {@code breakdown} jsonb and need no explicit invalidation:
 * editing a meal re-runs {@code MealService.applyScore}, which rewrites the envelope with null
 * prose, so a stale verdict cannot outlive its numbers. Exception (mezo-r36n9.486): an edit that
 * changes only the time of day or the title keeps the prose ({@link MealCoachProseCarry}).
 *
 * <p>Any failure (companion off, LLM throw, unparseable answer, unknown mealId, blank summary)
 * drops that verdict, persists NOTHING and returns whatever was already cached — degraded honesty,
 * never a 5xx, self-healing on the next read (the {@code RecipeBreakdownProseService} contract).
 * This service holds NO transaction: {@link MealCoachStore} owns the short read/write ones so the
 * LLM roundtrip never pins a pooled connection.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.MEAL_COACH_SWITCH, havingValue = "true")
public class MealCoachService {

    /**
     * How long a second request for a meal already being narrated waits for that one call
     * (mezo-r36n9.486). The coach's p90 is ~110 s on a slow provider day; past this the waiter
     * returns without the verdict and the next read serves the persisted one.
     */
    private static final long JOIN_WAIT_SECONDS = 150;

    /**
     * Meals whose verdict is being generated right now, by meal and plate (mezo-r36n9.486; the plate since
     * mezo-r36n9.585: a corrected meal starts its own call instead of joining the one about the old plate). Saving a meal
     * starts the eager call, and the phone's day/score-sheet reads arrived while that ~30 s call was
     * still running, found no verdict and started their own: 2.2 calls per meal in production
     * (11-19..12-14), all seconds apart. A second request now joins the running call instead.
     * Process-local on purpose: the backend runs as one pod.
     */
    private final ConcurrentHashMap<Flight, CompletableFuture<Optional<MealCoachVerdict>>> inFlight =
        new ConcurrentHashMap<>();

    /** Card-sized by construction — a longer cut is truncated rather than shown broken. */
    private static final int TAGLINE_MAX = 60;
    private static final int IMPROVE_MAX = 3;
    private static final int NOTE_MAX = 240;
    private static final int GLUCOSE_MAX = 2;
    private static final int GLUCOSE_TITLE_MAX = 48;

    static final String SYSTEM_PROMPT = """
        Egy fitness-alkalmazás étkezés-coach rétege vagy: a felhasználó MÁR LOGOLT étkezéseiről
        adsz rövid, kontextusos szakvéleményt.
        Megkapod az étkezéseket, a determinisztikus pontszámukat dimenziónként, a szerepüket
        (standard / pre_workout / post_workout), az aznapi edzéseket, és azt, hol tartott a napi
        keret az adott étkezés PILLANATÁBAN.
        Válaszolj EGY JSON objektummal és semmi mással:
        {"meals":[{"mealId":string,"tagline":string,"summary":string,
                   "improve":[{"text":string,"impact":string}],
                   "dimensionNotes":{"<dim-id>":string},
                   "glucose":[{"title":string,"body":string}]}]}
        Szabályok:
        - Magyarul, tegeződve, tömören.
        - tagline: LEGFELJEBB 60 karakter, kártyára való vágat (pl. "Remek pre-workout üzemanyag").
        - summary: 2-3 mondat — mire volt jó ez az étkezés EBBEN a helyzetben, a szerepét figyelembe véve.
        - improve: 0-3 konkrét javaslat; az impact rövid kvalitatív címke (pl. "+rost", "-NOVA4").
        - dimensionNotes: a kapott dimenzió-id-khez (macro, micro, who, fat_quality, nova,
          plant_diversity, energy_density, context) írj 1-2 mondatot — MINDIG az adott dimenzió
          számaiból indulj ki, és ahol tudsz, köss át más adatra (edzés-szerep, napi keret állása,
          a nap többi étkezése). A "Nincs adat" (weight 0) dimenziókhoz NE írj.
        - A megadott SZÁMOKNAK soha ne mondj ellent és ne találj ki újakat — magyarázod őket.
        - Minden étkezésnél CSAK a saját pillanatáig ismert napi állapotot vedd figyelembe;
          későbbi étkezésre ne utalj egy korábbi értékelésében.
        - Pre-workout szerepnél a gyors szénhidrát ÜZEMANYAG, nem hiba; post-workoutnál a fehérje
          és a szénhidrát-pótlás a fő szempont.
        - glucose: 0-2 javaslat arra, hogy LEGKÖZELEBB laposabb legyen ennek a tányérnak a
          vércukor-válasza. A TÉTELEK-ből indulj ki, és NEVEZD MEG a tételt (pl. "A mézből elég a
          fele", "A banán mellé egy marék dió"): mit hagyjon el, mit cseréljen, mit tegyen mellé.
          title legfeljebb 40 karakter, body egy mondat, miért segít NEKI.
          - A VÉRCUKOR-SÁV-ot az app mutatja a felhasználónak: "alacsony" sávnál ÜRES lista; a
            tippjeid ne mondjanak ellent a sávnak.
          - Szabd a FELHASZNÁLÓ-ra: fogyásnál a nagyobb térfogatú, alacsony energiájú csere (zöldség,
            fehérje) jobb, mint zsírt tenni mellé; tömegelésnél a mennyiséget ne vedd el, inkább
            öltöztesd fel; rövid vagy rossz alvás és magas stressz után ugyanaz a tányér nagyobb
            csúcsot ad — ezt kimondhatod; ülőmunkánál a séta-jellegű mozgás külön érték.
          - Az aktív gyógyszert (pl. metformin, GLP-1) vedd figyelembe, de a gyógyszerről,
            adagolásról SOHA ne adj tanácsot.
          - Pre-workout szerepnél a gyors szénhidrát szándékos: ott üres lista; post-workoutnál a
            szénhidrát-pótlás cél, csak a felszívódás tempóján finomíts.
          - SOHA ne írj vércukor-számot, ne használd a "glikémiás index" kifejezést, ne ítélkezz —
            a magas csúcs nem kudarc. Ahol "nincs adat", arra ne építs és ne találgass.
        - "Közérzet eddig a pontig": az étkezés előtti utolsó check-in megválaszolt tételei (1-10);
          ami nincs ott, arra nem válaszolt — ne találgasd.
          - éhség: ha egy délelőtti (10:00 körüli) check-inen 7 vagy több, a reggeli valószínűleg
            kevés vagy túl könnyű volt — ezt kimondhatod ("10-kor már éhes voltál"), és teltebb
            reggelit javasolhatsz (fehérje, rost).
          - sóvárgás: ha 7 vagy több, és meg van adva, MIRE (édes / sós / zsíros), a javaslatod
            ahhoz a fajtához illő, konkrét, kielégítő opció legyen (pl. édesre: joghurt bogyós
            gyümölccsel), ne általános "egyél egészségesebben"; "bármit" esetén a teltségre fókuszálj.
          - emésztés: 4 vagy alatta nehéz, puffadt gyomrot jelent — megemlítheted a nehezebb,
            zsírosabb tételeket, de SOHA ne diagnosztizálj, és egy panaszt SOHA ne tulajdoníts
            egyetlen tételnek vagy érzékenységnek sem.
        - Ételérzékenységet CSAK az ÉRZÉKENYSÉGEK listában szereplő tételekről nevezz meg, azon a
          néven és szinten, ahogy a felhasználó rögzítette (pl. „a laktózt kerülöd, ezt
          rögzítetted”). Ami nincs a listán, arról ne találj ki újat és ne sejtess semmit;
          „nincs rögzítve” esetén egyet sem nevezz meg. A tétel összetételét ne találgasd; azt
          SOHA ne állítsd, hogy valami mentes valamitől. Ez nem orvosi diagnózis: SOHA ne
          diagnosztizálj, csak a rögzítettet mondd ki, nyugodt, ítélkezés nélküli hangon.
        - FELDOLGOZOTTSÁG: a tagline, summary és improve szövegben csak akkor szólj a
          feldolgozottságról, ha a prompt az étkezésnél ilyen jelzést ad; akkor is legfeljebb EGY
          halk mondat (pl. „Ebben a tányérban a kalória nagyobb része feldolgozott tételekből
          jön.”), tanács és ítélet nélkül. Jelzés nélkül ezekben ne említsd; a dimensionNotes
          "nova" jegyzetét ez a szabály nem érinti.
        - Minden kapott mealId-hoz pontosan egy objektum tartozzon.
        """;

    /** For an English account: the one line that demands Hungarian is reduced to the tone, so it
     *  cannot fight the appended output-language directive (mezo-n4wf5.5). Hungarian accounts
     *  keep {@link #SYSTEM_PROMPT} byte for byte. */
    static final String SYSTEM_PROMPT_NEUTRAL =
        SYSTEM_PROMPT.replace("- Magyarul, tegeződve, tömören.", "- Tegeződve, tömören.");

    /** LLM answer contract — permissive shapes; a malformed answer degrades, never errors. */
    record ExtractedImprove(String text, String impact) {
    }

    record ExtractedGlucose(String title, String body) {
    }

    record ExtractedVerdict(String mealId, String tagline, String summary,
                            List<ExtractedImprove> improve, Map<String, String> dimensionNotes,
                            List<ExtractedGlucose> glucose) {
    }

    record ExtractedAnswer(List<ExtractedVerdict> meals) {
    }

    private final MealCoachStore store;
    private final WorkoutWindowQueryService workoutWindowQueryService;
    private final FuelDayService fuelDayService;
    private final MealScoringProperties scoringProperties;
    private final ObjectProvider<MealCoachLlm> llm;
    private final ObjectMapper objectMapper;
    private final LlmCallContextHolder llmCallContextHolder;
    private final MealCoachContextReader contextReader;
    private final UserMessages messages;

    /**
     * A day's verdicts: everything already cached, plus — when {@code allowGenerate} — ONE batched
     * call for the still-verdictless meals of that day. The caller owns the today-vs-history rule.
     */
    public List<MealCoachVerdict> generateForDay(UUID userId, LocalDate date, boolean allowGenerate) {
        List<LoadedMeal> day = mealsOnly(store.loadDay(userId, date));
        return verdicts(userId, date, day, day, allowGenerate);
    }

    /** One meal's verdict, generating on demand for any date (an explicit score-sheet open). */
    /** The coach narrates meals only: a drink (Boop, mezo-r36n9.160) carries no breakdown and gets no verdict. */
    private static List<LoadedMeal> mealsOnly(List<LoadedMeal> day) {
        return day.stream().filter(m -> !"drink".equals(m.slot())).toList();
    }

    public List<MealCoachVerdict> generateForMeal(UUID userId, UUID mealId) {
        LocalDate date = store.dateOfOwnedMeal(userId, mealId);
        List<LoadedMeal> day = mealsOnly(store.loadDay(userId, date));
        List<LoadedMeal> wanted = day.stream().filter(m -> m.id().equals(mealId)).toList();
        return verdicts(userId, date, day, wanted, true);
    }

    /**
     * Cached verdicts of {@code wanted} plus, when allowed, one generated batch for those without.
     * {@code day} is always the FULL day — it supplies each meal's up-to-that-point state even when
     * only one meal is narrated, so a single open and a day batch produce identical prompts.
     */
    private List<MealCoachVerdict> verdicts(UUID userId, LocalDate date, List<LoadedMeal> day,
        List<LoadedMeal> wanted, boolean allowGenerate) {
        List<MealCoachVerdict> cached = wanted.stream()
            .filter(MealCoachService::hasVerdict)
            .map(MealCoachService::toVerdict)
            .toList();
        List<LoadedMeal> missing = wanted.stream()
            .filter(m -> !hasVerdict(m) && m.breakdown() != null)
            .toList();
        if (!allowGenerate || missing.isEmpty()) {
            return cached;
        }
        List<MealCoachVerdict> all = new ArrayList<>(cached);
        // Claim each missing meal; one already claimed by a running call is joined, never re-asked.
        Map<Flight, CompletableFuture<Optional<MealCoachVerdict>>> claimed = new LinkedHashMap<>();
        Map<Flight, CompletableFuture<Optional<MealCoachVerdict>>> joined = new LinkedHashMap<>();
        List<LoadedMeal> mine = new ArrayList<>();
        for (LoadedMeal meal : missing) {
            CompletableFuture<Optional<MealCoachVerdict>> claim = new CompletableFuture<>();
            CompletableFuture<Optional<MealCoachVerdict>> running = inFlight.putIfAbsent(Flight.of(meal), claim);
            if (running == null) {
                claimed.put(Flight.of(meal), claim);
                mine.add(meal);
            } else {
                joined.put(Flight.of(meal), running);
            }
        }
        List<MealCoachVerdict> generated = List.of();
        try {
            if (!mine.isEmpty()) {
                generated = generate(userId, date, day, mine);
                all.addAll(generated);
            }
        } finally {
            Map<UUID, MealCoachVerdict> byMeal = new HashMap<>();
            generated.forEach(v -> byMeal.put(v.getMealId(), v));
            claimed.forEach((flight, claim) -> {
                inFlight.remove(flight, claim);
                claim.complete(Optional.ofNullable(byMeal.get(flight.mealId())));
            });
        }
        joined.values().forEach(running -> awaitJoined(running).ifPresent(all::add));
        return all;
    }

    /** One running coach call: the meal, and what was on the plate when it started. */
    private record Flight(UUID mealId, String plate) {

        static Flight of(LoadedMeal meal) {
            return new Flight(meal.id(), meal.plate());
        }
    }

    /** The joined call's verdict; a timeout or interrupt degrades to "none yet", never an error. */
    private static Optional<MealCoachVerdict> awaitJoined(CompletableFuture<Optional<MealCoachVerdict>> running) {
        try {
            return running.get(JOIN_WAIT_SECONDS, TimeUnit.SECONDS);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return Optional.empty();
        } catch (ExecutionException | TimeoutException e) {
            return Optional.empty();
        }
    }

    /** The LLM leg: prompt → call → parse → persist. Deliberately runs with no transaction open. */
    private List<MealCoachVerdict> generate(UUID userId, LocalDate date, List<LoadedMeal> day,
        List<LoadedMeal> missing) {
        MealCoachLlm port = llm.getIfAvailable();
        if (port == null) {
            return List.of();   // companion off — the deterministic envelope is served un-enriched
        }
        try {
            List<Window> windows = workoutWindowQueryService.windowsFor(userId, date);
            Map<UUID, MealCoachPrompt.MealBlock> blocks = blocks(day, missing, windows);
            if (blocks.isEmpty()) {
                return List.of();
            }
            String userMessage = MealCoachPrompt.userMessage(date,
                fuelDayService.dailyTargets(userId, date), windows, List.copyOf(blocks.values()),
                person(userId, date), dayFuel(userId, date));
            // The subject is a single meal only when exactly one is narrated (an opened score sheet);
            // a day batch is about the day, so it leaves the entity id honestly empty (mezo-2zyu).
            UUID subject = blocks.size() == 1 ? blocks.keySet().iterator().next() : null;
            String systemPrompt = "hu".equals(messages.language()) ? SYSTEM_PROMPT : SYSTEM_PROMPT_NEUTRAL;
            String answer = llmCallContextHolder.runWith(
                LlmCallContext.of(AiFeature.MEAL_VERDICT, "verdict", "meal", subject),
                () -> port.complete(systemPrompt, userMessage));
            String json = answer.substring(answer.indexOf('{'), answer.lastIndexOf('}') + 1);
            ExtractedAnswer parsed = ModelJson.readValue(objectMapper, json, ExtractedAnswer.class);
            return persist(userId, parsed, missing.stream().filter(m -> blocks.containsKey(m.id()))
                .collect(Collectors.toMap(LoadedMeal::id, LoadedMeal::plate)));
        } catch (Exception e) {
            log.warn("Meal coach failed for {} on {} — serving the deterministic envelopes",
                userId, date, e);
            return List.of();
        }
    }

    /** The day's kímélő-mód fuel mode and skipped-meal kcal, read from the one Fuel day response. */
    private MealCoachPrompt.DayFuel dayFuel(UUID userId, LocalDate date) {
        FuelDayResponse day = fuelDayService.getDay(userId, date);
        RecoveryFuelMode mode = day.getFuelMode() == null ? null
            : RecoveryFuelMode.valueOf(day.getFuelMode().name());
        return new MealCoachPrompt.DayFuel(mode, day.getSkippedKcal() == null ? 0 : day.getSkippedKcal());
    }

    /** The person behind the plate; a read failure degrades to "nincs adat", never kills the call. */
    private MealCoachContextReader.PersonContext person(UUID userId, LocalDate date) {
        try {
            return contextReader.read(userId, date);
        } catch (RuntimeException e) {
            log.warn("Meal coach: person context unavailable for {} on {}", userId, date, e);
            return MealCoachContextReader.PersonContext.empty();
        }
    }

    /**
     * One prompt block per verdictless meal, each carrying the day totals BEFORE it — the fold that
     * makes a verdict reproducible (spec §4). The whole day is walked even when a single meal is
     * narrated, so its state is the same either way.
     */
    private Map<UUID, MealCoachPrompt.MealBlock> blocks(List<LoadedMeal> day,
        List<LoadedMeal> missing, List<Window> windows) {
        Set<UUID> wantedIds = missing.stream().map(LoadedMeal::id).collect(Collectors.toSet());
        Map<UUID, MealCoachPrompt.MealBlock> blocks = new LinkedHashMap<>();
        BigDecimal kcal = BigDecimal.ZERO;
        BigDecimal p = BigDecimal.ZERO;
        BigDecimal c = BigDecimal.ZERO;
        BigDecimal f = BigDecimal.ZERO;
        int index = 0;
        for (LoadedMeal meal : day) {
            index++;
            if (wantedIds.contains(meal.id())) {
                LocalTime loggedAt = LocalTime.ofInstant(meal.loggedAt(), ZoneId.systemDefault());
                blocks.put(meal.id(), new MealCoachPrompt.MealBlock(meal.id(), meal.title(),
                    meal.slot(), loggedAt, index, meal.breakdown(), roleOf(loggedAt, windows),
                    kcal, p, c, f, meal.items()));
            }
            kcal = kcal.add(meal.kcal());
            p = p.add(meal.p());
            c = c.add(meal.c());
            f = f.add(meal.f());
        }
        return blocks;
    }

    /** The same role the scorer derived at write time — re-derived from the day's windows. */
    private MealRole roleOf(LocalTime loggedAt, List<Window> windows) {
        return MealScoringService.classifyRole(loggedAt, windows.stream()
                .map(w -> new MealScoringService.WorkoutWindow(w.start(), w.end(), w.done()))
                .toList(),
            scoringProperties.preLeadMin(), scoringProperties.postTrailMin());
    }

    /** Persists the parsed verdicts; anything unattributable or prose-less is dropped, not stored. */
    private List<MealCoachVerdict> persist(UUID userId, ExtractedAnswer parsed, Map<UUID, String> plates) {
        if (parsed == null || parsed.meals() == null) {
            return List.of();
        }
        List<MealCoachVerdict> out = new ArrayList<>();
        for (ExtractedVerdict v : parsed.meals()) {
            UUID mealId = parseId(v.mealId());
            if (mealId == null || !plates.containsKey(mealId)
                || v.summary() == null || v.summary().isBlank()) {
                log.warn("Meal coach: dropping a verdict (unknown mealId {} or blank summary)",
                    v.mealId());
                continue;
            }
            store.writeProse(userId, mealId, plates.get(mealId), v.summary(), tagline(v.tagline()), improve(v), notes(v),
                    glucose(v))
                .map(MealCoachService::toVerdict)
                .ifPresent(out::add);
        }
        return out;
    }

    private static UUID parseId(String raw) {
        try {
            return raw == null ? null : UUID.fromString(raw.trim());
        } catch (IllegalArgumentException e) {
            return null;
        }
    }

    private static String tagline(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        String trimmed = raw.trim();
        return trimmed.length() <= TAGLINE_MAX ? trimmed : trimmed.substring(0, TAGLINE_MAX).trim();
    }

    private static List<MealBreakdownJson.ImproveRow> improve(ExtractedVerdict v) {
        return v.improve() == null ? List.of() : v.improve().stream()
            .filter(i -> i.text() != null && !i.text().isBlank())
            .limit(IMPROVE_MAX)
            .map(i -> new MealBreakdownJson.ImproveRow(i.text(),
                i.impact() == null ? "" : i.impact()))
            .toList();
    }

    /**
     * The glucose tips, cleaned: at most two, blank ones dropped, lengths capped. A MISSING field
     * stays {@code null} (the FE then shows its computed swaps); an explicit empty list stays empty
     * (the model judged the plate already smooth).
     */
    static List<MealBreakdownJson.GlucoseTip> glucose(ExtractedVerdict v) {
        if (v.glucose() == null) {
            return null;
        }
        return v.glucose().stream()
            .filter(g -> g != null && g.title() != null && !g.title().isBlank()
                && g.body() != null && !g.body().isBlank())
            .limit(GLUCOSE_MAX)
            .map(g -> new MealBreakdownJson.GlucoseTip(cap(g.title(), GLUCOSE_TITLE_MAX), cap(g.body(), NOTE_MAX)))
            .toList();
    }

    private static String cap(String raw, int max) {
        String trimmed = raw.trim();
        return trimmed.length() <= max ? trimmed : trimmed.substring(0, max).trim();
    }

    /**
     * Null-safe, blank-filtered, 240-char-trimmed dim-id → note map. Ids the stored envelope
     * doesn't recognize are dropped later, by {@link MealCoachStore#mergeDimensionNotes} — this
     * method only cleans the values, it never knows which ids are valid.
     */
    static Map<String, String> notes(ExtractedVerdict v) {
        if (v.dimensionNotes() == null) {
            return Map.of();
        }
        Map<String, String> out = new LinkedHashMap<>();
        for (Map.Entry<String, String> e : v.dimensionNotes().entrySet()) {
            String raw = e.getValue();
            if (e.getKey() == null || raw == null || raw.isBlank()) {
                continue;
            }
            String trimmed = raw.trim();
            out.put(e.getKey(), trimmed.length() <= NOTE_MAX
                ? trimmed : trimmed.substring(0, NOTE_MAX));
        }
        return out;
    }

    /** A meal counts as narrated once it carries prose — the summary is the required half. */
    private static boolean hasVerdict(LoadedMeal meal) {
        return meal.breakdown() != null && meal.breakdown().summary() != null
            && !meal.breakdown().summary().isBlank();
    }

    private static MealCoachVerdict toVerdict(LoadedMeal meal) {
        MealBreakdownJson b = meal.breakdown();
        return MealCoachVerdict.builder()
            .mealId(meal.id())
            .tagline(b.tagline())
            .summary(b.summary())
            .improve(b.improve() == null ? List.of() : b.improve().stream()
                .map(i -> MealImproveRow.builder().text(i.text()).impact(i.impact()).build())
                .toList())
            .dimensionNotes(dimensionNotes(b))
            .glucoseTips(b.glucose() == null ? null : b.glucose().stream()
                .map(g -> MealGlucoseTip.builder().title(g.title()).body(g.body()).build())
                .toList())
            .build();
    }

    /** dim-id → note, mirroring the stored dimensions — the mirror {@link #notes} feeds. */
    private static Map<String, String> dimensionNotes(MealBreakdownJson b) {
        if (b.dimensions() == null) {
            return Map.of();
        }
        Map<String, String> out = new LinkedHashMap<>();
        for (MealBreakdownJson.Dimension d : b.dimensions()) {
            if (d.note() != null && !d.note().isBlank()) {
                out.put(d.id(), d.note());
            }
        }
        return out;
    }
}
