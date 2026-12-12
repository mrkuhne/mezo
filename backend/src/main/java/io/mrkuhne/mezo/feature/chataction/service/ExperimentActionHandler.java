package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.season.entity.SeasonExperimentEntity;
import io.mrkuhne.mezo.feature.season.service.ExperimentService;
import java.time.Duration;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/** An experiment of the running Rutin (mezo-r36n9.414): {@code {title, lengthDays, startDate, watch?}}, from the tap's day. */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class ExperimentActionHandler implements ChatActionHandler {

    private final ExperimentService experiments;
    private final OwnerToday today;

    @Override
    public String type() {
        return "experiment";
    }

    @Override
    public Duration validFor() {
        return PlanDraft.VALID_FOR;
    }

    @Override
    public boolean keepsPrevious() {
        return true;
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = PlanDraft.merged(input);
        String title = in.requireText("title");
        if (title.length() > 80) {
            throw ChatActionErrors.field("title");
        }
        Integer days = in.integer("lengthDays", 7, 28);
        switch (experiments.startable(owner, today.today())) {
            case NO_SEASON -> throw ChatActionErrors.stale("CHAT_ACTION_NEEDS_RUTIN");
            case ONE_RUNNING -> throw ChatActionErrors.stale("EXPERIMENT_ALREADY_RUNNING");
            case YES -> { }
        }
        return PlanDraft.marked(input, ActionPayload.of("title", title,
            "lengthDays", days == null ? SeasonExperimentEntity.DEFAULT_LENGTH : days,
            "startDate", today.today().toString(), "watch", HabitActionHandler.cut(in.text("watch"), 160)),
            "title", "lengthDays");
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        var view = experiments.create(owner, p.requireText("title"), null, null, p.requireInteger("lengthDays", 7, 28),
            today.today());
        return ActionPayload.of("id", view.experiment().getId().toString());
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        UUID id = new ActionPayload(undo).requireUuid("id");
        SeasonExperimentEntity e = experiments.find(owner, id).orElse(null);
        if (e == null || e.is(SeasonExperimentEntity.STATUS_DISMISSED)) {
            return;
        }
        if (!e.is(SeasonExperimentEntity.STATUS_RUNNING) || e.getMarkedDays() != null && !e.getMarkedDays().isEmpty()) {
            throw ChatActionErrors.changed();
        }
        experiments.dismiss(owner, id, today.today());
    }

    @Override
    public String line(Map<String, Object> payload) {
        return "kísérlet: " + payload.get("title") + ", " + payload.get("lengthDays") + " nap";
    }

    /** One experiment runs at a time, so a second draft is always instead of the first. */
    @Override
    public String slot(Map<String, Object> payload) {
        return "experiment";
    }
}
