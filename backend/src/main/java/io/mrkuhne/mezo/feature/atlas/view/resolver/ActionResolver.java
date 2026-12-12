package io.mrkuhne.mezo.feature.atlas.view.resolver;

import io.mrkuhne.mezo.api.dto.AtlasActionPreviewPayload;
import io.mrkuhne.mezo.api.dto.AtlasConfirmationPayload;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResult;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlocks;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasResolveContext;
import io.mrkuhne.mezo.feature.atlas.core.block.StandardBlockPayloads;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.core.text.AtlasTextGuard;
import io.mrkuhne.mezo.feature.atlas.view.metric.ViewFormat;
import io.mrkuhne.mezo.feature.atlas.view.service.ViewToolkit;
import io.mrkuhne.mezo.feature.chataction.entity.ChatActionEntity;
import io.mrkuhne.mezo.feature.chataction.entity.ChatActionStatus;
import io.mrkuhne.mezo.feature.chataction.mapper.ChatActionMapper;
import io.mrkuhne.mezo.feature.chataction.repository.ChatActionRepository;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionHandlers;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Instant;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * {@code action_preview} and {@code confirmation}: show a card that already exists. The card must be the owner's;
 * the block authorises nothing — the tap goes through the card's own endpoints.
 */
@Component
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_VIEW_SWITCH, havingValue = "true")
public class ActionResolver extends ScopedResolver {

    private final ChatActionRepository cards;
    private final ObjectProvider<ChatActionHandlers> handlers;
    private final OwnerToday ownerToday;

    public ActionResolver(ViewToolkit kit, ChatActionRepository cards, ObjectProvider<ChatActionHandlers> handlers, OwnerToday ownerToday) {
        super(kit);
        this.cards = cards;
        this.handlers = handlers;
        this.ownerToday = ownerToday;
    }

    @Override
    public Set<String> kinds() {
        return Set.of("action_preview", "confirmation");
    }

    @Override
    protected AtlasBlockResult doResolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        String lang = lang(context);
        UUID id = request.uuid("actionId").orElse(null);
        ChatActionEntity card = id == null ? null : cards.findById(id).filter(c -> owner.equals(c.getCreatedBy())).orElse(null);
        if (card == null) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "Nincs ilyen kártya.", "There is no such card."));
        }
        Instant now = ownerToday.now();
        ChatActionStatus status = ChatActionMapper.statusAt(card, now);
        ChatActionHandlers h = handlers.getIfAvailable();
        String line = h == null ? card.getType() : h.find(card.getType()).map(x -> x.line(card.getPayload())).orElse(card.getType());
        String summary = clip(line.replaceFirst("^[-\\s]+", "").replaceAll("[\\r\\n]+", " ").strip(), 300);
        if (!AtlasTextGuard.violations(summary, 300).isEmpty()) {
            summary = card.getType();
        }
        AtlasEvidenceRef ref = EvidenceRefs.action(card.getId(), summary);
        if ("confirmation".equals(request.kind())) {
            if (status != ChatActionStatus.PENDING) {
                return AtlasBlockResult.refused(ViewFormat.pick(lang, "A kártya már nem vár jóváhagyásra (" + status.wire() + ").",
                    "The card no longer waits for approval (" + status.wire() + ")."));
            }
            String text = request.text("text").filter(t -> AtlasTextGuard.violations(t, 300).isEmpty())
                .orElse(ViewFormat.pick(lang, "Jóváhagyod ezt?", "Do you approve this?"));
            AtlasConfirmationPayload payload = AtlasConfirmationPayload.builder().actionId(card.getId()).text(text)
                .confirmLabel(ViewFormat.pick(lang, "Jóváhagyom", "Approve")).cancelLabel(ViewFormat.pick(lang, "Mégsem", "Cancel")).build();
            String digest = ViewFormat.pick(lang, "Jóváhagyásra vár: ", "Awaiting approval: ") + summary;
            return AtlasBlockResult.of(AtlasBlocks.of(StandardBlockPayloads.CONFIRMATION, null, text + " " + summary, payload, List.of(ref), null),
                List.of(ref), digest);
        }
        boolean open = status == ChatActionStatus.PENDING || status == ChatActionStatus.DISMISSED;
        boolean reversible = status == ChatActionStatus.DONE ? card.getUndo() != null && !card.getUndo().isEmpty()
            : open && !"open_screen".equals(card.getType());
        AtlasActionPreviewPayload payload = AtlasActionPreviewPayload.builder().actionId(card.getId()).actionType(clip(card.getType(), 24))
            .summary(summary).status(status.wire()).reversible(reversible).build();
        String digest = ViewFormat.pick(lang, "Kártya (", "Card (") + status.wire() + "): " + summary;
        return AtlasBlockResult.of(AtlasBlocks.of(StandardBlockPayloads.ACTION_PREVIEW, null, digest, payload, List.of(ref), null),
            List.of(ref), digest);
    }

    private static String clip(String s, int max) {
        return s.length() <= max ? s : s.substring(0, max);
    }
}
