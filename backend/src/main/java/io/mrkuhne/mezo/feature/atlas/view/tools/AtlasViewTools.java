package io.mrkuhne.mezo.feature.atlas.view.tools;

import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.config.AtlasProperties;
import io.mrkuhne.mezo.feature.atlas.core.turn.AtlasTurnTools;
import io.mrkuhne.mezo.feature.atlas.view.ViewDraft;
import io.mrkuhne.mezo.feature.atlas.view.config.ViewProperties;
import io.mrkuhne.mezo.feature.atlas.view.service.AtlasViewService;
import io.mrkuhne.mezo.feature.companion.port.AtlasTurnPort;
import io.mrkuhne.mezo.feature.companion.tools.ToolCallAudit;
import io.mrkuhne.mezo.feature.companion.tools.ToolContexts;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.ai.support.ToolCallbacks;
import org.springframework.ai.tool.ToolCallback;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * {@code show_view}: the model says WHAT to show; the server reads the numbers and the app draws native blocks under
 * the answer. The tool writes nothing and returns a plain digest of what was shown (so the answer can refer to it).
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_VIEW_SWITCH, havingValue = "true")
public class AtlasViewTools implements AtlasTurnTools {

    /** One block request as the model writes it. */
    public record ViewRequest(String kind, Map<String, Object> params) {
    }

    private final AtlasViewService views;
    private final ViewProperties properties;
    private final AtlasProperties atlasProperties;

    @Override
    public List<ToolCallback> tools() {
        return List.of(ToolCallbacks.from(this));
    }

    @Tool(name = "show_view", description = "Natív blokkokat (mutató, grafikon, összevetés, napi összegzés, edzés, szokás-haladás, "
        + "táblázat) jelenít meg a válasz alatt a user SAJÁT adataiból; a számokat a szerver olvassa, te csak azt mondod meg, mit mutasson. "
        + "Használd, amikor a user számokat, trendet, összevetést, napi vagy heti áttekintést, edzés- vagy szokás-összegzést kér "
        + "(pl. 'hogy aludtam a héten', 'hasonlítsd össze', 'mutasd a lépéseimet', 'mi volt tegnap'). "
        + "blocks: legfeljebb 6 kérés, mindegyik {kind, params}. kind és params: "
        + "metric {metric, days=7} egy szám a változással; metric_group {metrics[≤6], days=7}; "
        + "time_series {metric, metric2?, days=14 (max 180) vagy from,to}; comparison {metric, days=7, compareDays=days vagy aFrom,aTo,bFrom,bTo}; "
        + "distribution {metric, days=60}; relationship {metricX, metricY, days=60} (együttjárás, SOSEM ok-okozat); "
        + "timeline {days=7, kinds[workout,sport,sleep,checkin,meal,habit]}; daily_summary {date=ma}; "
        + "routine_progress {habit?, days=14}; workout_summary {date vagy last}; data_table {metrics[≤6], days≤31}; "
        + "sources {} (a nézet forrásai); action_preview/confirmation {actionId} egy már létező kártyához; "
        + "review_summary {kind=week|month|year, from?} egy időszak áttekintőjének fő számai; "
        + "discovery {id}, experiment_result {experimentId}, twin_node {kind, id} — kizárólag olyan azonosítóval, amelyet egy eszköz eredménye "
        + "vagy a beszélgetés kontextusa adott (kitalált azonosítót a szerver elutasít); "
        + "insight {text, basis?}, recommendation {text, reason?, caution?}, question {text}, choice {text, options[]} a TE szavaiddal — "
        + "ezekbe csak olyan szám kerülhet, amely a nézet adatblokkjaiban megjelenik. "
        + "metric értékei: a MetricKey nevek, pl. SLEEP_DURATION_H, SLEEP_QUALITY, STEPS, RESTING_HR, HRV_MS, DAILY_KCAL, DAILY_PROTEIN_G, "
        + "DAILY_WATER_ML, CHECKIN_ENERGY, CHECKIN_MOOD, CHECKIN_STRESS, GYM_VOLUME_KG, COMBINED_LOAD_MIN, HABITS_DONE. "
        + "Gyógyszerről, adagról, diagnózisról nem készíthetsz blokkot. A válaszod szövege maradjon teljes: a blokk kiegészíti, nem helyettesíti.")
    public String showView(
        @ToolParam(description = "A megjelenítendő blokkok kérései (legfeljebb 6): [{\"kind\":\"time_series\",\"params\":{\"metric\":\"SLEEP_DURATION_H\",\"days\":14}}].")
        List<ViewRequest> blocks,
        ToolContext toolContext) {
        UUID owner = ToolContexts.userId(toolContext);
        ToolCallAudit audit = ToolContexts.audit(toolContext);
        List<AtlasBlockRequest> requests = new ArrayList<>();
        List<String> refusals = new ArrayList<>();
        if (blocks != null) {
            for (ViewRequest request : blocks) {
                if (request == null) {
                    continue;
                }
                if (requests.size() >= properties.maxBlocksPerCall()) {
                    refusals.add("Egy hívásban legfeljebb " + properties.maxBlocksPerCall() + " blokk kérhető: " + request.kind() + " kimaradt.");
                    continue;
                }
                requests.add(new AtlasBlockRequest(request.kind(), request.params()));
            }
        }
        if (requests.isEmpty()) {
            return "[NÉZET HIBA] Nem érkezett blokk-kérés.";
        }
        List<ViewDraft> earlier = audit.views().stream().filter(ViewDraft.class::isInstance).map(ViewDraft.class::cast).toList();
        int shown = earlier.stream().mapToInt(d -> d.response().getBlocks().size()).sum();
        int room = Math.min(properties.maxBlocksPerCall(), atlasProperties.blocks().maxPerResponse() - shown);
        List<String> prior = earlier.stream().flatMap(d -> d.digests().stream()).toList();
        AtlasViewService.Composed composed = views.compose(owner, requests, prior, room);
        refusals.addAll(composed.refusals());
        StringBuilder out = new StringBuilder();
        if (composed.response().getBlocks().isEmpty()) {
            out.append("[NÉZET HIBA] Nem jelent meg blokk.");
        } else {
            audit.addView(new ViewDraft(composed.response(), composed.digests()));
            out.append(AtlasTurnPort.READY_MARKER).append(" ").append(composed.response().getBlocks().size())
                .append(" blokk jelenik meg a válasz alatt. Ezeket a számokat idézheted, mást ne:");
            composed.digests().forEach(d -> out.append("\n- ").append(d));
        }
        if (!refusals.isEmpty()) {
            out.append("\nNem jelent meg:");
            refusals.forEach(r -> out.append("\n- ").append(r));
        }
        return out.toString();
    }
}
