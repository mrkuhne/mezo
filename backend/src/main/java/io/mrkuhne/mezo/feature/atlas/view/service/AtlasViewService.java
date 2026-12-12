package io.mrkuhne.mezo.feature.atlas.view.service;

import io.mrkuhne.mezo.api.dto.AtlasResponse;
import io.mrkuhne.mezo.api.dto.AtlasViewBlockRequest;
import io.mrkuhne.mezo.api.dto.AtlasViewRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.config.AtlasProperties;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasBlockComposer;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasLanguage;
import io.mrkuhne.mezo.feature.atlas.view.metric.ViewFormat;
import io.mrkuhne.mezo.feature.atlas.view.resolver.TextResolver;
import io.mrkuhne.mezo.feature.chataction.repository.ChatActionRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/**
 * Composes a view: runs the data requests first (so a text block can lean on their numbers), then the text, then the
 * source list, and puts the blocks back in the order they were asked for.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_VIEW_SWITCH, havingValue = "true")
public class AtlasViewService {

    private static final String SLOT = "_slot";

    /** The composed answer, the digests (in request order) for the answering model, and the plain refusals. */
    public record Composed(AtlasResponse response, List<String> digests, List<String> refusals) {
    }

    private final AtlasBlockComposer composer;
    private final ViewScope scope;
    private final ViewToolkit toolkit;
    private final AtlasProperties atlasProperties;
    private final AtlasLanguage language;
    private final ChatActionRepository cards;

    /** Chat: any kind, with the digests of the turn's earlier views and the room left in the response. */
    public Composed compose(UUID owner, List<AtlasBlockRequest> requests, List<String> priorDigests, int room) {
        String lang = language.of(owner);
        List<String> refusals = new ArrayList<>();
        List<AtlasBlockRequest> indexed = new ArrayList<>();
        int i = 0;
        for (AtlasBlockRequest request : requests == null ? List.<AtlasBlockRequest>of() : requests) {
            int slot = i++;
            if (request == null || request.kind() == null || request.kind().isBlank()) {
                refusals.add(ViewFormat.pick(lang, "Hibás blokk-kérés (nincs típus).", "Malformed block request (no kind)."));
                continue;
            }
            if (indexed.size() >= Math.max(0, room)) {
                refusals.add(ViewFormat.pick(lang, "Elértük a blokkok számának korlátját: " + request.kind() + " kimaradt.",
                    "The block limit is reached: " + request.kind() + " was left out."));
                continue;
            }
            Map<String, Object> params = new HashMap<>(request.params());
            params.put(SLOT, slot);
            indexed.add(new AtlasBlockRequest(request.kind(), params));
        }
        List<AtlasBlockRequest> ordered = new ArrayList<>(indexed);
        ordered.sort(java.util.Comparator.comparingInt(r -> group(r.kind())));

        scope.open(priorDigests);
        AtlasResponse response;
        List<String> digests;
        try {
            var composition = composer.compose(owner, ordered);
            response = composition.response();
            digests = new ArrayList<>(scope.ownDigests());
            composition.refusals().forEach(r -> refusals.add(humanise(r, lang)));
        } finally {
            scope.close();
        }
        response.getBlocks().sort(java.util.Comparator.comparingInt(b -> slotOf(b.getId())));
        return new Composed(response, digests, refusals);
    }

    /** POST /api/atlas/views: data kinds only, a foreign card is a 404, no model. */
    public AtlasResponse compose(UUID owner, AtlasViewRequest request) {
        List<AtlasViewBlockRequest> asked = request.getBlocks();
        for (AtlasViewBlockRequest block : asked) {
            if (TextResolver.KINDS.contains(block.getKind())) {
                throw new SystemRuntimeErrorException(SystemMessage.error("ATLAS_VIEW_TEXT_KIND").build(), HttpStatus.BAD_REQUEST);
            }
            if (("action_preview".equals(block.getKind()) || "confirmation".equals(block.getKind()))) {
                AtlasBlockRequest probe = new AtlasBlockRequest(block.getKind(), block.getParams());
                boolean mine = probe.uuid("actionId").flatMap(cards::findById).filter(c -> owner.equals(c.getCreatedBy())).isPresent();
                if (!mine) {
                    throw new SystemRuntimeErrorException(SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND);
                }
            }
        }
        if (!toolkit.seriesAvailable()) {
            throw new SystemRuntimeErrorException(SystemMessage.error("ATLAS_VIEW_UNAVAILABLE").build(), HttpStatus.CONFLICT);
        }
        List<AtlasBlockRequest> requests = asked.stream().map(b -> new AtlasBlockRequest(b.getKind(), b.getParams())).toList();
        Composed composed = compose(owner, requests, List.of(), atlasProperties.blocks().maxPerResponse());
        if (!composed.refusals().isEmpty()) {
            String text = String.join(" ", composed.refusals());
            composed.response().setNarrative(text.length() > 4000 ? text.substring(0, 4000) : text);
        }
        return composed.response();
    }

    /** 0 data, 1 text, 2 sources — a text block needs the numbers of the data, a source list the evidence of all. */
    private static int group(String kind) {
        if (TextResolver.KINDS.contains(kind)) {
            return 1;
        }
        return "sources".equals(kind) ? 2 : 0;
    }

    private static int slotOf(String id) {
        if (id != null && id.startsWith("v")) {
            try {
                return Integer.parseInt(id.substring(1));
            } catch (NumberFormatException ignored) {
                return Integer.MAX_VALUE;
            }
        }
        return Integer.MAX_VALUE;
    }

    private static String humanise(String refusal, String lang) {
        int colon = refusal.indexOf(':');
        String code = colon < 0 ? refusal : refusal.substring(0, colon);
        String kind = colon < 0 ? "" : refusal.substring(colon + 1);
        int second = kind.indexOf(':');
        String name = second < 0 ? kind : kind.substring(0, second);
        return switch (code) {
            case "unknown_kind" -> ViewFormat.pick(lang, "Ismeretlen blokktípus: " + name + ".", "Unknown block kind: " + name + ".");
            case "block_limit" -> ViewFormat.pick(lang, "Elértük a blokkok számának korlátját: " + name + " kimaradt.",
                "The block limit is reached: " + name + " was left out.");
            case "resolver_failed", "no_block" -> ViewFormat.pick(lang, "Ezt most nem sikerült elkészíteni: " + name + ".",
                "This could not be made right now: " + name + ".");
            case "block_invalid" -> ViewFormat.pick(lang, "A(z) " + name + " blokk nem felelt meg az ellenőrzésnek.",
                "The " + name + " block did not pass the check.");
            default -> refusal;
        };
    }
}
