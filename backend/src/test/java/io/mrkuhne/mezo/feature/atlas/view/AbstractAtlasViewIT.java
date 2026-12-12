package io.mrkuhne.mezo.feature.atlas.view;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.atlas.view.service.AtlasViewService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.HabitPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;

/** Shared seeding and request helpers of the typed-answer integration tests. */
abstract class AbstractAtlasViewIT extends AbstractIntegrationTest {

    @Autowired protected AtlasViewService views;
    @Autowired protected AtlasDataUseService dataUse;
    @Autowired protected OwnerToday ownerToday;
    @Autowired protected DatabasePopulator users;
    @Autowired protected SleepLogPopulator sleep;
    @Autowired protected CheckInPopulator checkIns;
    @Autowired protected HabitPopulator habits;

    @Autowired protected io.mrkuhne.mezo.feature.chataction.repository.ChatActionRepository cardRepository;
    @Autowired protected io.mrkuhne.mezo.support.populator.AiConversationPopulator conversationPopulator;
    @Autowired protected io.mrkuhne.mezo.support.populator.AiMessagePopulator messagePopulator;

    /** A pending water card of {@code owner} (the way the chat would have stored it). */
    protected UUID card(UUID owner, String status) {
        var conversation = conversationPopulator.conversation(owner);
        var message = messagePopulator.message(conversation, "assistant", "Beírjam a vizet?");
        var card = new io.mrkuhne.mezo.feature.chataction.entity.ChatActionEntity();
        card.setCreatedBy(owner);
        card.setConversationId(conversation.getId());
        card.setMessageId(message.getId());
        card.setType("water");
        card.setPayload(Map.of("amountMl", 250, "date", today().toString()));
        card.setStatus(status);
        card.setExpiresAt(java.time.Instant.now().plus(java.time.Duration.ofHours(6)));
        return cardRepository.saveAndFlush(card).getId();
    }

    protected UUID newOwner() {
        return users.populateUser("view-" + UUID.randomUUID().toString().substring(0, 8) + "@test.local");
    }

    protected LocalDate today() {
        return ownerToday.today();
    }

    /** Sleep rows for {@code days} days ending today, every one {@code hours}; days in {@code gaps} (offset back from today) are left out. */
    protected void seedSleep(UUID owner, int fromDaysAgo, int toDaysAgo, double hours, int quality, int... gaps) {
        for (int ago = fromDaysAgo; ago >= toDaysAgo; ago--) {
            final int a = ago;
            if (java.util.Arrays.stream(gaps).anyMatch(g -> g == a)) {
                continue;
            }
            sleep.createSleepLog(owner, today().minusDays(ago), BigDecimal.valueOf(hours), quality);
        }
    }

    protected static AtlasBlockRequest req(String kind, Object... kv) {
        Map<String, Object> params = new HashMap<>();
        for (int i = 0; i < kv.length; i += 2) {
            params.put((String) kv[i], kv[i + 1]);
        }
        return new AtlasBlockRequest(kind, params);
    }

    protected AtlasViewService.Composed compose(UUID owner, AtlasBlockRequest... requests) {
        return views.compose(owner, List.of(requests), List.of(), 12);
    }

    protected static double num(Object o) {
        return ((Number) o).doubleValue();
    }

    @SuppressWarnings("unchecked")
    protected static Map<String, Object> map(Object o) {
        return (Map<String, Object>) o;
    }

    protected static AtlasBlock only(AtlasViewService.Composed c) {
        org.assertj.core.api.Assertions.assertThat(c.response().getBlocks()).as("blocks; refusals=%s", c.refusals()).hasSize(1);
        return c.response().getBlocks().getFirst();
    }
}
