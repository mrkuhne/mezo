package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.HabitDefCreateRequest;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.habit.SkillTaxonomy;
import io.mrkuhne.mezo.feature.habit.entity.HabitChainEntity;
import io.mrkuhne.mezo.feature.habit.entity.HabitDefEntity;
import io.mrkuhne.mezo.feature.habit.service.HabitAdminService;
import io.mrkuhne.mezo.feature.habit.service.HabitCatalogService;
import java.time.Duration;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Component;

/**
 * A new habit he ticks himself (mezo-r36n9.414): {@code {title, why?, anchorCopy?, chainKey, chainTitle,
 * chains:[{key,title,full?}], skillKey, xp}}. Linked or measured habits and their frameworks stay on the habit page.
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class HabitActionHandler implements ChatActionHandler {

    /** The habit page's own rule: at most this many live habits in a chain. */
    static final int MAX_IN_CHAIN = 5;
    private static final int XP = 10;
    private static final String SKILL = "recovery";

    private final ObjectProvider<HabitCatalogService> catalog;
    private final ObjectProvider<HabitAdminService> admin;

    @Override
    public String type() {
        return "habit";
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
        HabitCatalogService habits = habits();
        ActionPayload in = PlanDraft.merged(input);
        String title = in.requireText("title");
        if (title.length() > 80) {
            throw ChatActionErrors.field("title");
        }
        List<HabitChainEntity> chains = habits.chains(owner).stream()
            .filter(c -> Boolean.TRUE.equals(c.getActive())).toList();
        if (chains.isEmpty()) {
            throw ChatActionErrors.stale("CHAT_ACTION_NEEDS_HABITS");
        }
        HabitChainEntity chain = chain(chains, in.text("chainKey"));
        if (full(habits, owner, chain)) {
            throw ChatActionErrors.stale("CHAT_ACTION_CHAIN_FULL");
        }
        if (habits.activeOrderedWithoutBootstrap(owner).stream().anyMatch(d -> d.getTitle().equalsIgnoreCase(title))) {
            throw ChatActionErrors.stale("CHAT_ACTION_HABIT_EXISTS");
        }
        Integer xp = in.integer("xp", 5, 15);
        return PlanDraft.marked(input, ActionPayload.of(
            "title", title,
            "why", in.text("why"),
            "anchorCopy", cut(in.text("anchorCopy"), 120),
            "chainKey", chain.getChainKey(),
            "chainTitle", chain.getTitle(),
            "chains", chains.stream().map(c -> ActionPayload.of("key", c.getChainKey(), "title", c.getTitle(),
                "full", full(habits, owner, c) ? Boolean.TRUE : null)).toList(),
            "skillKey", in.has("skillKey") && SkillTaxonomy.LIFE.contains(in.text("skillKey")) ? in.text("skillKey") : SKILL,
            "xp", xp == null ? XP : xp), "title", "why", "anchorCopy", "chainKey");
    }

    /** A chain by key, title or part of the day (the model says „este"-like words); the first one when unsaid. */
    private static HabitChainEntity chain(List<HabitChainEntity> chains, String asked) {
        if (asked == null) {
            return chains.getFirst();
        }
        String a = asked.toLowerCase(Locale.ROOT);
        return chains.stream().filter(c -> c.getChainKey().equalsIgnoreCase(asked)).findFirst()
            .or(() -> chains.stream().filter(c -> c.getTitle().toLowerCase(Locale.ROOT).equals(a)).findFirst())
            .or(() -> chains.stream().filter(c -> c.getDaypart().equalsIgnoreCase(asked)).findFirst())
            .orElseThrow(() -> ChatActionErrors.field("chainKey"));
    }

    private static boolean full(HabitCatalogService habits, UUID owner, HabitChainEntity chain) {
        return habits.activeForChainKey(owner, chain.getChainKey()).size() >= MAX_IN_CHAIN;
    }

    private HabitCatalogService habits() {
        HabitCatalogService service = catalog.getIfAvailable();
        if (service == null) {
            throw ChatActionErrors.unavailable();
        }
        return service;
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        var saved = admin.getObject().createDef(owner, HabitDefCreateRequest.builder()
            .chainKey(p.requireText("chainKey")).title(p.requireText("title")).why(p.text("why"))
            .anchorCopy(p.text("anchorCopy")).mode(HabitDefCreateRequest.ModeEnum.MANUAL)
            .skillKey(p.requireText("skillKey")).xp(p.requireInteger("xp", 5, 15)).build());
        return ActionPayload.of("id", saved.getId().toString(), "state", admin.getObject().find(owner, saved.getId())
            .map(HabitActionHandler::fingerprint).orElseThrow(ChatActionErrors::notFound));
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        UUID id = new ActionPayload(undo).requireUuid("id");
        HabitDefEntity def = admin.getObject().find(owner, id).orElse(null);
        if (def == null) {
            return;
        }
        if (!fingerprint(def).equals(undo.get("state")) || admin.getObject().everDone(owner, def)) {
            throw ChatActionErrors.changed();
        }
        admin.getObject().deleteDef(owner, id);
    }

    private static String fingerprint(HabitDefEntity d) {
        return String.join("|", d.getTitle(), String.valueOf(d.getWhy()), String.valueOf(d.getAnchorCopy()),
            d.getChainId().toString(), d.getMode(), String.valueOf(d.getFramework()), String.valueOf(d.getActive()));
    }

    @Override
    public String line(Map<String, Object> payload) {
        return "új szokás: " + payload.get("title")
            + (payload.get("anchorCopy") == null ? "" : ", " + payload.get("anchorCopy"))
            + " (" + payload.get("chainTitle") + ")";
    }

    @Override
    public boolean sameThing(Map<String, Object> a, Map<String, Object> b) {
        return String.valueOf(a.get("title")).equalsIgnoreCase(String.valueOf(b.get("title")));
    }

    static String cut(String s, int max) {
        return s == null || s.length() <= max ? s : s.substring(0, max).strip();
    }
}
