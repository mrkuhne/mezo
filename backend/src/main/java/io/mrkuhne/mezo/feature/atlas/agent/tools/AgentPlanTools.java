package io.mrkuhne.mezo.feature.atlas.agent.tools;

import io.mrkuhne.mezo.feature.atlas.agent.config.AgentPlanEnabled;
import io.mrkuhne.mezo.feature.atlas.agent.service.AgentPlanHandler;
import io.mrkuhne.mezo.feature.chataction.service.ActionPayload;
import io.mrkuhne.mezo.feature.chataction.tools.ActionDrafter;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import lombok.RequiredArgsConstructor;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;
import org.springframework.stereotype.Component;

/**
 * {@code propose_agent_plan} (mezo-r36n9.420): drafts ONE card that carries several dependent writes. Like every
 * proposing tool it only checks and drafts through {@link ActionDrafter}; nothing is written before the owner's tap.
 */
@Component
@RequiredArgsConstructor
@AgentPlanEnabled
public class AgentPlanTools {

    /** One step the model proposes; the numbers, dates and ids inside {@code args} are checked by the step's own card. */
    public record StepInput(
        @ToolParam(required = false, description = "A lépés sorszáma 1-től; ha kihagyod, a lista sorrendje számít.") Integer index,
        @ToolParam(description = "A lépés kártyatípusa, pl. water, weight, journal, move_workout, skip_meal. Nem lehet agent_plan, open_screen vagy rutin.") String type,
        @ToolParam(description = "A lépés adatai, pontosan úgy, ahogy az adott típus propose_ eszköze kérné.") Map<String, Object> args,
        @ToolParam(required = false, description = "Azoknak a korábbi lépéseknek a sorszáma, amelyeknek előbb sikerülniük kell.") List<Integer> dependsOn) {
    }

    private final ActionDrafter drafter;

    @Tool(name = "propose_agent_plan", description = "Egyetlen kártyát készít, amely 2–8 összetartozó vagy egymásra épülő "
            + "írást tartalmaz (pl. a mai röplabda beírása, az edzés áthelyezése holnapra és egy jegyzet a naplóba). "
            + "Használd, amikor egy kérés két vagy több írást igényel, amelyek összetartoznak vagy függnek egymástól; "
            + "egyetlen írásra mindig a saját propose_ eszköze való, ne ez. Egy koppintás indítja a lépéseket sorban; "
            + "ha egy lépés nem sikerül, az arra épülők kimaradnak, a többi lefut. Nem minden lépés vonható vissza: a "
            + "kártya megmutatja, melyik igen. Csak azt írd bele, amit a user a mostani üzenetében kimondott.")
    public String plan(
            @ToolParam(description = "A terv rövid címe a user nyelvén.") String title,
            @ToolParam(description = "A lépések sorrendben (2–8 db).") List<StepInput> steps,
            ToolContext context) {
        List<Map<String, Object>> asMaps = new ArrayList<>();
        for (StepInput s : steps == null ? List.<StepInput>of() : steps) {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("index", s.index());
            m.put("type", s.type());
            m.put("args", s.args() == null ? new LinkedHashMap<String, Object>() : new LinkedHashMap<>(s.args()));
            m.put("dependsOn", s.dependsOn());
            m.values().removeIf(java.util.Objects::isNull);
            asMaps.add(m);
        }
        return drafter.draft(context, AgentPlanHandler.TYPE, ActionPayload.of("title", title, "steps", asMaps), false);
    }
}
