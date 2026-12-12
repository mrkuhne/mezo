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
            @ToolParam(required = false, description = "Test, testi közérzet 1–10.") Integer body,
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

    @Tool(name = "propose_day_close", description = "Kártyát készít az esti záráshoz (a nap lezárása). Kell hozzá a nap "
            + "mérlege 1–10; ha a user nem mondta, kérdezz rá. Tegnap még pótolható.")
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
}
