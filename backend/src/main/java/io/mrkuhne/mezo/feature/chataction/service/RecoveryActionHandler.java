package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.PlannedSkipReason;
import io.mrkuhne.mezo.api.dto.RecoveryEstimate;
import io.mrkuhne.mezo.api.dto.RecoveryPeriod;
import io.mrkuhne.mezo.api.dto.RecoveryUpsertRequest;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.train.service.RecoveryReturnService;
import java.time.LocalDate;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * Recovery mode (kímélő mód): {@code {category, estimate, startDate, editing?}}. With one already open the card changes
 * its reason and length ({@code editing}); taking it back restores what it was.
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class RecoveryActionHandler implements ChatActionHandler {

    private static final Set<String> CATEGORIES = Set.of("ILLNESS", "STOMACH", "INJURY", "TRAVEL");
    private static final Map<String, String> WORD = Map.of("ILLNESS", "betegség", "STOMACH", "gyomorrontás",
        "INJURY", "sérülés", "TRAVEL", "utazás");
    private static final Map<String, String> LENGTH = Map.of("TODAY", "csak ma", "FEW_DAYS", "pár nap", "WEEK", "kb. egy hét",
        "UNKNOWN", "még nem tudni, meddig");

    private final RecoveryReturnService recovery;
    private final OwnerToday today;

    @Override
    public String type() {
        return "recovery";
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        String category = in.requireText("category");
        String estimate = in.has("estimate") ? in.text("estimate") : "UNKNOWN";
        if (!CATEGORIES.contains(category)) {
            throw ChatActionErrors.field("category");
        }
        if (!LENGTH.containsKey(estimate)) {
            throw ChatActionErrors.field("estimate");
        }
        RecoveryPeriod open = open(owner);
        LocalDate start = open != null ? open.getStartDate()
            : ActionDays.recent(in.date("startDate", today.today()), today.today());
        return ActionPayload.of("category", category, "estimate", estimate, "startDate", start.toString(),
            "editing", open != null ? Boolean.TRUE : null);
    }

    private RecoveryPeriod open(UUID owner) {
        RecoveryPeriod p = recovery.state(owner).getPeriod();
        return p == null || p.getEndedOn() != null ? null : p;
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        RecoveryPeriod before = open(owner); // an open period keeps its own start, however old it is
        RecoveryPeriod after = recovery.upsert(owner, request(p.text("category"), p.text("estimate"),
            before == null ? p.date("startDate", null) : null)).getPeriod();
        return ActionPayload.of("id", after.getId().toString(),
            "category", before == null ? null : before.getCategory().getValue(),
            "estimate", before == null ? null : before.getEstimate().getValue());
    }

    private static RecoveryUpsertRequest request(String category, String estimate, LocalDate start) {
        return new RecoveryUpsertRequest().category(PlannedSkipReason.valueOf(category))
            .estimate(RecoveryEstimate.valueOf(estimate)).startDate(start);
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        ActionPayload u = new ActionPayload(undo);
        RecoveryPeriod now = recovery.state(owner).getPeriod();
        if (now == null || !Objects.equals(now.getId(), u.requireUuid("id"))) {
            return; // already discarded
        }
        if (now.getEndedOn() != null || !now.getCategory().getValue().equals(payload.get("category"))
            || !now.getEstimate().getValue().equals(payload.get("estimate"))) {
            throw ChatActionErrors.changed();
        }
        if (u.has("category")) {
            recovery.upsert(owner, request(u.text("category"), u.text("estimate"), null));
        } else {
            recovery.discard(owner);
        }
    }

    @Override
    public String line(Map<String, Object> payload) {
        return "kímélő mód (" + payload.get("startDate") + "-tól): " + WORD.get(payload.get("category")) + ", "
            + LENGTH.get(payload.get("estimate"));
    }

    @Override
    public String slot(Map<String, Object> payload) {
        return "recovery";
    }
}
