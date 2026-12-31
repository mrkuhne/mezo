package io.mrkuhne.mezo.feature.chataction.tools;

import com.fasterxml.jackson.annotation.JsonCreator;
import com.fasterxml.jackson.annotation.JsonProperty;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.chataction.service.ActionPayload;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;
import org.springframework.stereotype.Component;

/**
 * The proposing tools (mezo-r36n9.407): {@code propose_<card type>}. Each only checks and drafts a card — no domain
 * write happens here, ever (the plan executor runs them in parallel and may time one out).
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class ProposeTools {

    private static final String CORRECTION = "true, ha egy még koppintásra váró kártyát javít (alapértelmezés: false).";

    private static final String PLAN_CORRECTION = "true, ha egy még koppintásra váró tervet javít: ilyenkor csak azt add "
            + "meg, ami változik, a többi marad (alapértelmezés: false).";

    private static final String SPORTS = "volleyball, running, bike, swim, football, basketball, tennis, hike, cross, trx, yoga, walking (séta), "
            + "skiing (síelés) vagy other.";

    private static final String WORDS = "Pár szó, amiről felismerhető (pl. vacsora, csirke, 500, futás); üresen, ha aznap csak egy van.";

    private static final String LAST = "true, ha a legutóbbit mondta (\"az utolsó\", \"az előbbi\").";

    private final ActionDrafter drafter;

    @Tool(name = "propose_water", description = "Kártyát készít egy vízbejegyzéshez. Használd, ha a user közli, "
            + "hogy vizet ivott, vagy kéri a beírását. Egy pohár kb. 250 ml, ha nem mond mennyiséget.")
    public String water(
            @ToolParam(description = "Mennyiség milliliterben.") Integer amountMl,
            @ToolParam(required = false, description = "ISO dátum, alapértelmezés: ma.") String date,
            @ToolParam(required = false, description = CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "water", ActionPayload.of("amountMl", amountMl, "date", date), correction);
    }

    @Tool(name = "propose_weight", description = "Kártyát készít egy testsúlyméréshez. Csak kimondott mérési értékkel, "
            + "becsült vagy célsúllyal soha.")
    public String weight(
            @ToolParam(description = "A mért súly kilogrammban, pl. 82.4.") Double weightKg,
            @ToolParam(required = false, description = "ISO dátum, alapértelmezés: ma.") String date,
            @ToolParam(required = false, description = CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "weight", ActionPayload.of("weightKg", weightKg, "date", date), correction);
    }

    @Tool(name = "propose_journal", description = "Kártyát készít egy naplóbejegyzéshez. Használd, ha a user kéri, hogy "
            + "valamit írj be a naplójába. A szöveg a user saját szavaival, egyes szám első személyben szóljon; ne tegyél "
            + "hozzá semmit, amit nem mondott.")
    public String journal(
            @ToolParam(description = "A bejegyzés szövege.") String text,
            @ToolParam(required = false, description = "ISO dátum, amelyik napról szól; alapértelmezés: ma.") String date,
            @ToolParam(required = false, description = CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "journal", ActionPayload.of("text", text, "date", date), correction);
    }

    @Tool(name = "propose_checkin", description = "Kártyát készít a napi kitöltéshez (hogy van most). Használd, ha a user "
            + "kéri az állapota beírását, vagy számmal értékeli. Minden érték 1–10; csak azt add meg, amit a user számmal "
            + "vagy egyértelmű fokozattal kimondott, a többit hagyd üresen. Sima beszélgetős panaszból ne készíts kártyát.")
    public String checkin(
            @ToolParam(required = false, description = "Energia 1–10.") Integer energy,
            @ToolParam(required = false, description = "Hangulat 1–10.") Integer mood,
            @ToolParam(required = false, description = "Stressz 1–10, a 10 nagyon stresszes.") Integer stress,
            @ToolParam(required = false, description = "A test frissessége 1–10: az 1 nagyon fáradt, a 10 egyáltalán nem.") Integer body,
            @ToolParam(required = false, description = "Fej, szellemi frissesség 1–10.") Integer mental,
            @ToolParam(required = false, description = "Motiváció 1–10.") Integer motivation,
            @ToolParam(required = false, description = "Éhség 1–10.") Integer hunger,
            @ToolParam(required = false, description = "Sóvárgás 1–10.") Integer craving,
            @ToolParam(required = false, description = "Kipihentség 1–10.") Integer rested,
            @ToolParam(required = false, description = "Izomláz 1–10, a 10 nagyon erős.") Integer soreness,
            @ToolParam(required = false, description = "Emésztés 1–10, a 10 könnyű, rendben van.") Integer digestion,
            @ToolParam(required = false, description = "Kapcsolódás másokhoz 1–10.") Integer connection,
            @ToolParam(required = false, description = "Rövid megjegyzés a user szavaival.") String note,
            @ToolParam(required = false, description = "A nap pillanata: 06:30, 10:00, 14:00 vagy 20:00; "
                    + "alapértelmezés: a mostani.") String slotTime,
            @ToolParam(required = false, description = "ISO dátum, alapértelmezés: ma.") String date,
            @ToolParam(required = false, description = CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "checkin", ActionPayload.of("energy", energy, "mood", mood, "stress", stress,
                "body", body, "mental", mental, "motivation", motivation, "hunger", hunger, "craving", craving,
                "rested", rested, "soreness", soreness, "digestion", digestion, "connection", connection,
                "note", note, "slotTime", slotTime, "date", date), correction);
    }

    @Tool(name = "propose_day_close", description = "Kártyát készít az esti záráshoz (a nap lezárása). Akkor is "
            + "ezt hívd, ha a user nem mondta a nap mérlegét (1–10): az eredmény jelzi, hogy rá kell kérdezni. Tegnap még pótolható.")
    public String dayClose(
            @ToolParam(required = false, description = "A nap mérlege 1–10, a 10 remek nap.") Integer dayBalance,
            @ToolParam(required = false, description = "Esti energia 1–10, csak ha mondta.") Integer eveningEnergy,
            @ToolParam(required = false, description = "Amit a napról a naplóba írna, a saját szavaival; csak ha mondott ilyet.")
            String journalText,
            @ToolParam(required = false, description = "ISO dátum, alapértelmezés: ma.") String date,
            @ToolParam(required = false, description = CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "day_close", ActionPayload.of("dayBalance", dayBalance, "eveningEnergy",
                eveningEnergy, "journalText", journalText, "date", date), correction);
    }

    @Tool(name = "propose_meal", description = "Kártyát készít egy megevett étkezéshez; a kalóriát és a tápanyagokat az app "
            + "becsüli a szövegből. Használd, ha a user közli, mit evett vagy ivott (a víz kivételével), vagy kéri a beírását. "
            + "Egy étkezés = egy hívás, minden étellel együtt. Amit csak tervez megenni, arra ne készíts kártyát.")
    public String meal(
            @ToolParam(description = "Minden étel és ital a user saját szavaival, mennyiséggel, ha mondta.") String text,
            @ToolParam(required = false, description = "breakfast, lunch, dinner vagy snack; csak ha kiderül.") String slot,
            @ToolParam(required = false, description = "HH:mm, mikor ette; csak ha mondta.") String time,
            @ToolParam(required = false, description = "ISO dátum, alapértelmezés: ma.") String date,
            @ToolParam(required = false, description = CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "meal", ActionPayload.of("text", text, "slot", slot, "time", time, "date", date),
                correction);
    }

    @Tool(name = "propose_move_workout", description = "Kártyát készít egy tervezett konditermi edzés áttételéhez ugyanazon a "
            + "héten egy olyan napra, amelyiken nincs edzés. Csak ha a user kérte, vagy kimondta, hogy ezt választja.")
    public String moveWorkout(
            @ToolParam(description = "ISO dátum, ahová kerül.") String toDate,
            @ToolParam(required = false, description = "ISO dátum, ahol most van; alapértelmezés: a legközelebbi edzés.")
            String fromDate,
            @ToolParam(required = false, description = "HH:mm, ha más órában is kezdődne.") String time,
            @ToolParam(required = false, description = CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "move_workout",
                ActionPayload.of("toDate", toDate, "fromDate", fromDate, "time", time), correction);
    }

    @Tool(name = "propose_workout_time", description = "Kártyát készít egy tervezett konditermi edzés kezdésének "
            + "átírásához ugyanazon a napon.")
    public String workoutTime(
            @ToolParam(description = "Az új kezdés, HH:mm.") String time,
            @ToolParam(required = false, description = "ISO dátum; alapértelmezés: a legközelebbi edzés.") String date,
            @ToolParam(required = false, description = CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "workout_time", ActionPayload.of("time", time, "date", date), correction);
    }

    @Tool(name = "propose_skip_workout", description = "Kártyát készít egy tervezett edzés kihagyásához (konditerem vagy "
            + "sport, mától a hét végéig). Csak ha a user kimondta, hogy kihagyja.")
    public String skipWorkout(
            @ToolParam(required = false, description = "gym vagy sport; csak ha aznap mindkettő van.") String kind,
            @ToolParam(required = false, description = "ISO dátum, alapértelmezés: ma.") String date,
            @ToolParam(required = false, description = "HH:mm, csak ha aznap több sport van.") String time,
            @ToolParam(required = false, description = "ILLNESS, STOMACH, INJURY, TRAVEL, TIRED, NO_TIME, NO_MOOD, OTHER; "
                    + "csak ha mondta az okot.") String reason,
            @ToolParam(required = false, description = "OTHER oknál a user szavai.") String reasonText,
            @ToolParam(required = false, description = CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "skip_workout", ActionPayload.of("kind", kind, "date", date, "time", time,
                "reason", reason, "reasonText", reasonText), correction);
    }

    @Tool(name = "propose_skip_meal", description = "Kártyát készít a mai terv egyik étkezésének kihagyásához. Csak ha a user "
            + "kimondta, hogy kihagyja vagy kihagyta.")
    public String skipMeal(
            @ToolParam(description = "breakfast, lunch, dinner vagy snack.") String slot,
            @ToolParam(required = false, description = "Hányadik az ilyen étkezések közül a napon (1-től); csak ha több van.")
            Integer ordinal,
            @ToolParam(required = false, description = "NOT_HUNGRY, NO_TIME, STOMACH, ILLNESS, TRAVEL, OTHER; csak ha "
                    + "mondta az okot.") String reason,
            @ToolParam(required = false, description = "OTHER oknál a user szavai.") String reasonText,
            @ToolParam(required = false, description = CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "skip_meal", ActionPayload.of("slot", slot, "ordinal", ordinal,
                "reason", reason, "reasonText", reasonText), correction);
    }

    @Tool(name = "propose_recovery", description = "Kártyát készít a kímélő mód bekapcsolásához (több napos betegség, "
            + "gyomorrontás, sérülés vagy utazás), vagy a már bekapcsolt okának, hosszának átírásához. Egyetlen kihagyott "
            + "edzésre ne ezt használd.")
    public String recovery(
            @ToolParam(description = "ILLNESS, STOMACH, INJURY vagy TRAVEL.") String category,
            @ToolParam(required = false, description = "TODAY (csak ma), FEW_DAYS (pár nap), WEEK (kb. egy hét), UNKNOWN.")
            String estimate,
            @ToolParam(required = false, description = "ISO dátum, mikor kezdődött; alapértelmezés: ma.") String startDate,
            @ToolParam(required = false, description = CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "recovery",
                ActionPayload.of("category", category, "estimate", estimate, "startDate", startDate), correction);
    }

    @Tool(name = "propose_habit", description = "Kártyát készít egy új, kézzel pipálható szokáshoz. Csak ha már eldőlt, mi "
            + "legyen a szokás és mihez kötve. Kicsi, egy mozdulattal megtehető dologként fogalmazd meg.")
    public String habit(
            @ToolParam(required = false, description = "A szokás röviden, legfeljebb 80 karakter, pl. \"Nyújtás, 5 perc\".")
            String title,
            @ToolParam(required = false, description = "Mikor, mi után, pl. \"Reggeli kávé után\".") String anchorCopy,
            @ToolParam(required = false, description = "Miért jó neki, egy rövid félmondat, hozzá szólva.") String why,
            @ToolParam(required = false, description = "Melyik láncába: MORNING, DAY, EVENING, vagy a lánc neve.") String chainKey,
            @ToolParam(required = false, description = "mindfulness, mindset, cooking, financial, productivity, learning, "
                    + "connection vagy recovery.") String skillKey,
            @ToolParam(required = false, description = PLAN_CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "habit", ActionPayload.of("title", title, "anchorCopy", anchorCopy, "why", why,
                "chainKey", chainKey, "skillKey", skillKey), correction);
    }

    @Tool(name = "propose_experiment", description = "Kártyát készít egy kísérlethez: pár hétig kipróbál valamit, és a végén "
            + "Boop összeveti az előtte lévő időszakkal. Futó Rutin kell hozzá, és egyszerre csak egy futhat.")
    public String experiment(
            @ToolParam(required = false, description = "Mit próbál ki, legfeljebb 80 karakter, pl. \"Nincs kávé 14 óra után\".")
            String title,
            @ToolParam(required = false, description = "Hossz napokban, 7–28; alapértelmezés: 14.") Integer lengthDays,
            @ToolParam(required = false, description = "Mire figyeltek közben, egy rövid félmondat.") String watch,
            @ToolParam(required = false, description = PLAN_CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "experiment",
                ActionPayload.of("title", title, "lengthDays", lengthDays, "watch", watch), correction);
    }

    @Tool(name = "propose_questions", description = "Kérdéskártyát küld koppintós válaszokkal (mennyi ideje van, hogy érzi "
            + "magát, mennyire nyomná, és ha van betervezett edzése, helyette vagy mellé). Egyedi edzés összeállítása előtt "
            + "MINDIG ez az első lépés; a kérdéseket az app adja, te ne kérdezd őket szövegben.")
    public String questions(
            @ToolParam(required = false, description = "Miről: workout (egyedi edzés mára). Alapértelmezés: workout.") String topic,
            ToolContext context) {
        return drafter.draft(context, "questions", ActionPayload.of("topic", topic), false);
    }

    /**
     * One exercise of a custom workout as Boop asks for it. A bare name is accepted too: the real model sends
     * {@code ["Incline DB Press", ...]} as often as objects (eval 2026-12-14).
     */
    public record WorkoutExercise(
            @ToolParam(description = "A gyakorlat neve PONTOSAN úgy, ahogy a get_exercise_catalog adja.") String name,
            @ToolParam(required = false, description = "Munkasorozatok száma, 1–10; alapértelmezés: 3.") Integer sets) {

        @JsonCreator(mode = JsonCreator.Mode.PROPERTIES)
        public WorkoutExercise(@JsonProperty("name") String name, @JsonProperty("sets") Integer sets) {
            this.name = name;
            this.sets = sets;
        }

        @JsonCreator(mode = JsonCreator.Mode.DELEGATING)
        public static WorkoutExercise named(String name) {
            return new WorkoutExercise(name, null);
        }
    }

    @Tool(name = "propose_custom_workout", description = "Kártyát készít egy mára összeállított egyedi konditermi edzéshez. "
            + "Csak a kérdéskártya megválaszolása után, a válaszokhoz igazítva (idő → gyakorlatszám és sorozatok, fáradt "
            + "vagy fáj valami → kevesebb, kímélt izom). A gyakorlatokat a get_exercise_catalog nevei közül válaszd; az "
            + "ismétlést, a tartalékot, a technikát, a kihívást és a súlyt az app állítja be.")
    public String customWorkout(
            @ToolParam(description = "Rövid név a fókuszról, pl. Mell–váll.") String name,
            @ToolParam(description = "A gyakorlatok sorrendben, 1–12.") List<WorkoutExercise> exercises,
            @ToolParam(required = false, description = "Ha ma van betervezett edzése: true = helyette, false = mellé "
                    + "(a kérdéskártya válasza szerint).") Boolean replacesPlanned,
            @ToolParam(required = false, description = "A kérdéskártya válasza: easy, medium vagy hard; easy esetén nincs "
                    + "technika és kihívás.") String effort,
            @ToolParam(required = false, description = PLAN_CORRECTION) Boolean correction,
            ToolContext context) {
        List<java.util.Map<String, Object>> rows = exercises == null ? List.of() : exercises.stream()
            .map(x -> ActionPayload.of("name", x.name(), "sets", x.sets())).toList();
        return drafter.draft(context, "custom_workout", ActionPayload.of("name", name, "exercises", rows,
                "replacesPlanned", replacesPlanned, "effort", effort), correction);
    }

    @Tool(name = "propose_recipe", description = "Kártyát készít egy új recepthez; a hozzávalókat, a lépéseket és a "
            + "tápanyagokat az app írja meg a kamrájából. Egy meglévő receptet nem módosít.")
    public String recipe(
            @ToolParam(description = "Mit szeretne, a beszélgetésből összefoglalva: melyik étkezés, hány adag, idő, cél, "
                    + "miből legyen, mi ne legyen benne. Javításnál csak a változtatás.") String wish,
            @ToolParam(required = false, description = PLAN_CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "recipe", ActionPayload.of("wish", wish), correction);
    }

    @Tool(name = "propose_menu", description = "Kártyát készít egy heti menühöz a Rutinjába beválogatott receptekből; a "
            + "koppintás a bevásárlólistát is elkészíti. Futó Rutin és beválogatott receptek kellenek hozzá.")
    public String menu(
            @ToolParam(required = false, description = "ISO dátum a kért hétből; alapértelmezés: a jövő hét.") String weekStart,
            @ToolParam(required = false, description = "Mi ne legyen benne, vesszővel: étel neve (pl. tonhal), vagy "
                    + "kategória: meat, fish, dairy, eggs, pasta, legumes.") String avoid,
            @ToolParam(required = false, description = "Csak ezeken a napokon maradjon ki: 1 = hétfő … 7 = vasárnap; üresen "
                    + "egész héten.") List<Integer> avoidWeekdays,
            @ToolParam(required = false, description = "Egy étkezés cseréje javításkor: a nap ISO dátuma.") String swapDate,
            @ToolParam(required = false, description = "A cserélt étkezés: breakfast, lunch, dinner vagy snack.") String swapSlot,
            @ToolParam(required = false, description = "A helyére kerülő beválogatott recept neve; üresen az app választ másikat.") String swapRecipe,
            @ToolParam(required = false, description = "true, ha teljesen másik hetet kér (\"kérek másikat\").") Boolean another,
            @ToolParam(required = false, description = PLAN_CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "menu", ActionPayload.of("weekStart", weekStart, "avoid", avoid, "avoidWeekdays",
                avoidWeekdays, "swapDate", swapDate, "swapSlot", swapSlot, "swapRecipe", swapRecipe, "another", another),
                Boolean.TRUE.equals(correction) || Boolean.TRUE.equals(another));
    }

    @Tool(name = "propose_rutin", description = "Vázlatkártyát készít egy új Rutinhoz (cél, súly, edzésnapok, étel, alvás "
            + "4–8 hétre; ha a futó mezociklus két hetet váltogat, 5, 7 vagy 9 hétre), vagy a futó Rutin módosításához. "
            + "A kártya a végigvezetőbe viszi át, ott nézi át és fogadja el. "
            + "Súlycélhoz, edzésnapok vagy napi kalória átállításához is ez való. A kalóriát az app számolja. "
            + "Csak azt add meg, amit a user mondott vagy amit feltételezel; a többit az app kitölti abból, amit tud.")
    public String rutin(
            @ToolParam(required = false, description = "cut (fogyás), maintain (tartás), lean_bulk (lassú izomépítés) vagy "
                    + "bulk (gyorsabb izomépítés).") String goalKind,
            @ToolParam(required = false, description = "Célsúly kg-ban, csak ha mondta.") Double targetWeightKg,
            @ToolParam(required = false, description = "Hossz hetekben, 4–8.") Integer weeks,
            @ToolParam(required = false, description = "Edzésnapok: 1 = hétfő … 7 = vasárnap.") List<Integer> gymWeekdays,
            @ToolParam(required = false, description = "Edzés kezdése: 07:00 (reggel), 17:00 (délután) vagy 19:30 "
                    + "(este).") String gymTime,
            @ToolParam(required = false, description = "Saját alváshossz órában, 5–10; csak ha mondta.") Double sleepHours,
            @ToolParam(required = false, description = "Ébredés, HH:mm; csak ha mondta.") String wakeTime,
            @ToolParam(required = false, description = "true CSAK akkor, ha kifejezetten mai indulást kér; "
                    + "különben hagyd üresen, és a következő hétfőn indul.") Boolean startToday,
            @ToolParam(required = false, description = "Amit te feltételeztél és miért, egy rövid mondat.") String guess,
            @ToolParam(required = false, description = PLAN_CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "rutin", ActionPayload.of("goalKind", goalKind, "targetWeightKg", targetWeightKg,
                "weeks", weeks, "gymWeekdays", gymWeekdays, "gymTime", gymTime, "sleepHours", sleepHours, "wakeTime",
                wakeTime, "startToday", startToday, "guess", guess), correction);
    }

    @Tool(name = "propose_tick", description = "Kártyát készít pipáláshoz: kézzel pipált szokás, bevett kiegészítő, megvett "
            + "tétel a bevásárlólistáról. Egy mondat = egyetlen hívás, minden névvel együtt. Gyógyszerhez soha.")
    public String tick(
            @ToolParam(required = false, description = "Amit megcsinált, bevett vagy megvett, egyenként, pl. "
                    + "[\"D-vitamin\",\"nyújtás\"].") List<String> names,
            @ToolParam(required = false, description = "Ha egy napszak összes kiegészítőjét bevette: wake, breakfast, "
                    + "pre_workout, post_workout, lunch, dinner, evening vagy bedtime.") String slot,
            @ToolParam(required = false, description = "ISO dátum, alapértelmezés: ma.") String date,
            @ToolParam(required = false, description = CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "tick", ActionPayload.of("names", names, "slot", slot, "date", date), correction);
    }

    @Tool(name = "propose_sport", description = "Kártyát készít egy MÁR MEGTÖRTÉNT sporthoz (nem konditerem). A kalóriát az "
            + "app becsüli.")
    public String sport(
            @ToolParam(description = SPORTS) String sport,
            @ToolParam(required = false, description = "Hossz percben; ha nem mondta, hagyd üresen.") Integer durationMin,
            @ToolParam(required = false, description = "Nehézség 1–10, csak ha mondta.") Double rpe,
            @ToolParam(required = false, description = "Kezdés, HH:mm. Ha csak napszakot mondott (akár "
                    + "korábbi üzenetben), annak egy jellemző órája: reggel 08:00, délelőtt 10:00, délután 16:00, este 18:00. "
                    + "Különben hagyd üresen.") String time,
            @ToolParam(required = false, description = "ISO dátum, alapértelmezés: ma.") String date,
            @ToolParam(required = false, description = CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "sport", ActionPayload.of("sport", sport, "durationMin", durationMin, "rpe", rpe,
                "time", time, "date", date), correction);
    }

    @Tool(name = "propose_sport_event", description = "Kártyát készít egy JÖVŐBELI, egyszeri sporteseményhez a naptárába "
            + "(meccs, edzés, túra).")
    public String sportEvent(
            @ToolParam(description = SPORTS) String sport,
            @ToolParam(description = "ISO dátum.") String date,
            @ToolParam(description = "Kezdés, HH:mm.") String time,
            @ToolParam(required = false, description = "Hossz percben, 15–360; alapértelmezés: 90.") Integer durationMin,
            @ToolParam(required = false, description = "training vagy match.") String kind,
            @ToolParam(required = false, description = "Helyszín, csak ha mondta.") String location,
            @ToolParam(required = false, description = CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "sport_event", ActionPayload.of("sport", sport, "date", date, "time", time,
                "durationMin", durationMin, "kind", kind, "location", location), correction);
    }

    @Tool(name = "propose_pantry", description = "Kártyát készít egy étel vagy alapanyag felvételéhez a kamrájába. A "
            + "tápértéket az app keresi meg vagy becsüli. Egy hívás = egy étel. Kiegészítőhöz a propose_supplement való.")
    public String pantry(
            @ToolParam(description = "Az étel neve, mennyiség nélkül.") String name,
            @ToolParam(required = false, description = CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "pantry", ActionPayload.of("name", name), correction);
    }

    @Tool(name = "propose_supplement", description = "Kártyát készít a napi kiegészítőihez: új felvétele, meglévő adagjának "
            + "vagy napszakának átírása, vagy levétele. Ha csak bevette, az propose_tick. Gyógyszerhez soha.")
    public String supplement(
            @ToolParam(description = "add, change vagy remove.") String action,
            @ToolParam(description = "A kiegészítő neve.") String name,
            @ToolParam(required = false, description = "Adag a user szavaival, pl. \"2 kapszula\". CSAK ha kimondta; te ne "
                    + "találj ki adagot.") String dose,
            @ToolParam(required = false, description = "Napszak: wake, breakfast, pre_workout, post_workout, lunch, dinner, "
                    + "evening vagy bedtime. Felvételnél mindig add meg: amit mondott, vagy ami szokásos hozzá.") String slotKey,
            @ToolParam(required = false, description = "A mostani napszaka, ha több helyen is szerepel.") String fromSlotKey,
            @ToolParam(required = false, description = CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "supplement", ActionPayload.of("action", action, "name", name, "dose", dose,
                "slotKey", slotKey, "fromSlotKey", fromSlotKey), correction);
    }

    @Tool(name = "propose_food_settings", description = "Kártyát készít az étrendi beállításaihoz. Csak azt add meg, amit "
            + "változtatna. Egy érzékenység enyhítése vagy levétele mindig önálló hívás, csak egyértelmű kérésre.")
    public String foodSettings(
            @ToolParam(required = false, description = "Étrendi stílus: balanced, low_fat, low_carb, high_carb, "
                    + "high_protein vagy keto.") String style,
            @ToolParam(required = false, description = "Fehérjeszint: low, moderate vagy high.") String proteinTier,
            @ToolParam(required = false, description = "Étkezések száma naponta, 3–6.") Integer mealsPerDay,
            @ToolParam(required = false, description = "Az utolsó kávé ideje, HH:mm.") String caffeineCutoff,
            @ToolParam(required = false, description = "Amire érzékeny: gluten, milk, eggs, fish, nuts, peanuts, soybeans, "
                    + "sesame, celery, mustard, crustaceans, molluscs, sulphites, lupin, vagy az étel neve.") String sensitivity,
            @ToolParam(required = false, description = "Az érzékenység új szintje: allergy, intolerance, avoid (kerüli) vagy "
                    + "none (nincs korlátozás).") String level,
            @ToolParam(required = false, description = CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "food_settings", ActionPayload.of("style", style, "proteinTier", proteinTier,
                "mealsPerDay", mealsPerDay, "caffeineCutoff", caffeineCutoff, "sensitivity", sensitivity, "level", level),
                correction);
    }

    @Tool(name = "propose_fix", description = "Kártyát készít egy MÁR BEÍRT étkezés, súly, naplóbejegyzés vagy sport "
            + "kijavításához (legfeljebb egy hétre vissza). Csak a változást add meg, a többi marad. Egy még koppintásra váró "
            + "kártyát nem ezzel javítasz, hanem a saját eszközével, correction=true értékkel.")
    public String fix(
            @ToolParam(description = "meal, weight, journal vagy sport.") String target,
            @ToolParam(required = false, description = "ISO dátum, amelyik napon be van írva; alapértelmezés: ma.") String date,
            @ToolParam(required = false, description = WORDS) String words,
            @ToolParam(required = false, description = LAST) Boolean last,
            @ToolParam(required = false, description = "Étkezésnél: az egyik étel neve, amelynek a mennyisége más.") String item,
            @ToolParam(required = false, description = "Az étel helyes mennyisége; 0, ha nem is volt benne.") Double amount,
            @ToolParam(required = false, description = "A mennyiség egysége, ahogy a user mondta: g, ml, db.") String unit,
            @ToolParam(required = false, description = "Étkezésnél, ha mást evett: a TELJES étkezés helyesen, minden étellel.")
            String newText,
            @ToolParam(required = false, description = "Étkezésnél a helyes fajta: breakfast, lunch, dinner, snack.") String slot,
            @ToolParam(required = false, description = "Étkezésnél, sportnál a helyes idő, HH:mm.") String time,
            @ToolParam(required = false, description = "Ha másik napra való: a helyes nap, ISO dátum.") String newDate,
            @ToolParam(required = false, description = "A helyes testsúly kg-ban.") Double weightKg,
            @ToolParam(required = false, description = "A naplóbejegyzés teljes, javított szövege.") String text,
            @ToolParam(required = false, description = "Sportnál a helyes hossz percben.") Integer durationMin,
            @ToolParam(required = false, description = "Sportnál a helyes nehézség, 1–10.") Double rpe,
            @ToolParam(required = false, description = "Sportnál a helyes sportág. " + SPORTS) String sport,
            @ToolParam(required = false, description = CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "fix", ActionPayload.of("target", target, "date", date, "words", words, "last", last,
                "item", item, "amount", amount, "unit", unit, "newText", newText, "slot", slot, "time", time, "newDate",
                newDate, "weightKg", weightKg, "text", text, "durationMin", durationMin, "rpe", rpe, "sport", sport), correction);
    }

    @Tool(name = "propose_remove", description = "Kártyát készít EGY beírt bejegyzés törléséhez (legfeljebb egy hétre "
            + "vissza). Csak ha a user kérte. Több vagy minden bejegyzés törlésére nincs mód.")
    public String remove(
            @ToolParam(description = "meal, water, weight, journal, sport, supplement (bevett kiegészítő) vagy habit (pipa).")
            String target,
            @ToolParam(required = false, description = "ISO dátum, amelyik napon be van írva; alapértelmezés: ma.") String date,
            @ToolParam(required = false, description = WORDS) String words,
            @ToolParam(required = false, description = LAST) Boolean last,
            @ToolParam(required = false, description = CORRECTION) Boolean correction,
            ToolContext context) {
        return drafter.draft(context, "remove", ActionPayload.of("target", target, "date", date, "words", words, "last",
                last), correction);
    }

    @Tool(name = "propose_open_screen", description = "Gombot készít, amely megnyitja azt a képernyőt, ahol a user maga "
            + "elvégezheti, amire itt nincs kártya. Használd, ha olyat kér, amihez nincs másik propose_ eszköz (például meglévő "
            + "recept vagy szokás átírása, edzésblokk), vagy fotóról kér étkezést. Gyógyszeradaghoz soha. Képernyők: ma (a nap), naplo (naplóbejegyzések), "
            + "edzes (edzésterv, gyakorlatok, előzmények), sajat_edzes (Egyedi edzés: ha ő maga akarja összerakni, vagy a mentett egyedi edzéseit nézné), etel (étkezések, receptek, kamra), alvas, suly "
            + "(testsúly, súlycél), test (alvás és súly összefoglaló), testadatok (pulzus, mért adatok), a_heted (heti összegzés).")
    public String openScreen(
            @ToolParam(description = "A képernyő neve a felsoroltak közül.") String screen,
            ToolContext context) {
        return drafter.draft(context, "open_screen", ActionPayload.of("screen", screen), false);
    }
}
