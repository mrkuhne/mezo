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
}
