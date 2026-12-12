package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.feature.capacity.entity.AdjustmentState;
import io.mrkuhne.mezo.feature.capacity.service.AdjustmentPayload;
import io.mrkuhne.mezo.feature.capacity.service.DayAdjustmentService;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/** A card's write into the day-adjustment ledger, and the way back: the same rows an accepted rearrangement makes. */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class LedgerWrites {

    private final DayAdjustmentService ledger;

    Map<String, Object> apply(UUID owner, List<AdjustmentPayload> steps, UUID ref) {
        return ActionPayload.of("adjustmentId", ledger.applyOwn(owner, steps, ref).getFirst().id().toString());
    }

    void undo(UUID owner, Map<String, Object> undo) {
        UUID id = new ActionPayload(undo).requireUuid("adjustmentId");
        AdjustmentState state = ledger.stateOf(owner, id).orElse(AdjustmentState.UNDONE);
        if (state != AdjustmentState.UNDONE) { // taken back on the Átrendezés page already = nothing left to do
            ledger.undo(owner, id);
        }
    }
}
