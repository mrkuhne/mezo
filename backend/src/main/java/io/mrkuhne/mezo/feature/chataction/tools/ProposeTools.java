package io.mrkuhne.mezo.feature.chataction.tools;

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
            + "4–8 hétre), vagy a futó Rutin módosításához. A kártya a végigvezetőbe viszi át, ott nézi át és fogadja el. "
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

    @Tool(name = "propose_open_screen", description = "Gombot készít, amely megnyitja azt a képernyőt, ahol a user maga "
            + "elvégezheti, amire itt nincs kártya. Használd, ha olyat kér, amihez nincs másik propose_ eszköz (például meglévő "
            + "recept vagy szokás átírása, edzésblokk), vagy fotóról kér étkezést. Gyógyszeradaghoz soha. Képernyők: ma (a nap), naplo (naplóbejegyzések), "
            + "edzes (edzésterv, gyakorlatok, előzmények), etel (étkezések, receptek, kamra), alvas, suly "
            + "(testsúly, súlycél), test (alvás és súly összefoglaló), testadatok (pulzus, mért adatok), a_heted (heti összegzés).")
    public String openScreen(
            @ToolParam(description = "A képernyő neve a felsoroltak közül.") String screen,
            ToolContext context) {
        return drafter.draft(context, "open_screen", ActionPayload.of("screen", screen), false);
    }
}
