package io.mrkuhne.mezo.feature.chataction.tools;

import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.chataction.service.ActionPayload;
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

    @Tool(name = "propose_open_screen", description = "Gombot készít, amely megnyitja azt a képernyőt, ahol a user maga "
            + "elvégezheti, amire itt nincs kártya. Használd, ha olyat kér, amihez nincs másik propose_ eszköz (például célsúly, "
            + "heti menü, recept, edzésblokk), vagy fotóról kér étkezést. Gyógyszeradaghoz soha. Képernyők: ma (a nap), naplo (naplóbejegyzések), "
            + "edzes (edzésterv, gyakorlatok, előzmények), etel (étkezések, receptek, kamra, heti menü), alvas, suly "
            + "(testsúly, súlycél), test (alvás és súly összefoglaló), testadatok (pulzus, mért adatok), a_heted (heti összegzés).")
    public String openScreen(
            @ToolParam(description = "A képernyő neve a felsoroltak közül.") String screen,
            ToolContext context) {
        return drafter.draft(context, "open_screen", ActionPayload.of("screen", screen), false);
    }
}
