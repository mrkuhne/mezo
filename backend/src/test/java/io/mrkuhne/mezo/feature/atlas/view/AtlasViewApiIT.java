package io.mrkuhne.mezo.feature.atlas.view;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasResponse;
import io.mrkuhne.mezo.api.dto.AtlasViewBlockRequest;
import io.mrkuhne.mezo.api.dto.AtlasViewKindList;
import io.mrkuhne.mezo.api.dto.AtlasViewMetricList;
import io.mrkuhne.mezo.api.dto.AtlasViewRequest;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;

/** HTTP round-trips through the generated AtlasViewApi. */
class AtlasViewApiIT extends ApiIntegrationTest {

    @Autowired private AppUserRepository appUserRepository;
    @Autowired private OwnerProperties ownerProperties;
    @Autowired private SleepLogPopulator sleep;
    @Autowired private io.mrkuhne.mezo.feature.companion.service.OwnerToday ownerToday;
    @Autowired private io.mrkuhne.mezo.feature.chataction.repository.ChatActionRepository cards;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService dataUse;

    private UUID ownerId() {
        return appUserRepository.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
    }

    private static AtlasViewRequest request(AtlasViewBlockRequest... blocks) {
        return AtlasViewRequest.builder().blocks(new ArrayList<>(List.of(blocks))).build();
    }

    private static AtlasViewBlockRequest block(String kind, Map<String, Object> params) {
        return AtlasViewBlockRequest.builder().kind(kind).params(params).build();
    }

    private void seed(UUID user, double hours) {
        LocalDate today = ownerToday.today();
        for (int ago = 0; ago < 7; ago++) {
            sleep.createSleepLog(user, today.minusDays(ago), BigDecimal.valueOf(hours), 7);
        }
    }

    @Test
    void testCreateView_shouldReturnTheBlocksReadFromTheOwnersData() {
        seed(ownerId(), 7.5);

        AtlasResponse r = postForBody("/api/atlas/views", request(
            block("metric", Map.of("metric", "SLEEP_DURATION_H", "days", 7)),
            block("sources", Map.of())), ownerAuthHeaders(), HttpStatus.OK, AtlasResponse.class);

        assertThat(r.getSchemaVersion()).isEqualTo(1);
        assertThat(r.getBlocks()).extracting(b -> b.getType()).containsExactly("metric", "source_list");
        assertThat(r.getEvidence()).hasSize(1);
        assertThat(r.getNarrative()).isNull();
    }

    @Test
    void testCreateView_shouldExplainARefusalInTheNarrative_andKeepTheOtherBlocks() {
        AtlasResponse r = postForBody("/api/atlas/views", request(
            block("metric", Map.of("metric", "NOPE")), block("metric", Map.of("metric", "STEPS"))),
            ownerAuthHeaders(), HttpStatus.OK, AtlasResponse.class);

        assertThat(r.getBlocks()).hasSize(1);
        assertThat(r.getNarrative()).contains("Ismeretlen mutató");
    }

    @Test
    void testCreateView_shouldReturn400_forATextKind_anEmptyList_andMoreThanTwelveBlocks() {
        HttpHeaders auth = ownerAuthHeaders();

        postForBody("/api/atlas/views", request(block("insight", Map.of("text", "Szia"))), auth, HttpStatus.BAD_REQUEST, String.class);
        postForBody("/api/atlas/views", request(), auth, HttpStatus.BAD_REQUEST, String.class);
        AtlasViewBlockRequest one = block("metric", Map.of("metric", "STEPS"));
        postForBody("/api/atlas/views", request(java.util.Collections.nCopies(13, one).toArray(AtlasViewBlockRequest[]::new)),
            auth, HttpStatus.BAD_REQUEST, String.class);
        postForBody("/api/atlas/views", Map.of("blocks", List.of(Map.of("kind", "Not A Kind!"))), auth, HttpStatus.BAD_REQUEST, String.class);
    }

    @Test
    void testCreateView_shouldReturn401_withoutAToken() {
        postForBody("/api/atlas/views", request(block("metric", Map.of("metric", "STEPS"))), null, HttpStatus.UNAUTHORIZED, String.class);
        getForBody("/api/atlas/views/kinds", null, HttpStatus.UNAUTHORIZED, String.class);
        getForBody("/api/atlas/views/metrics", null, HttpStatus.UNAUTHORIZED, String.class);
    }

    @Test
    void testCreateView_shouldShowAnotherUserOnlyHisOwnData() {
        seed(ownerId(), 7.5);
        RegisteredUser other = registerUser("Masik");

        AtlasResponse r = postForBody("/api/atlas/views", request(block("metric", Map.of("metric", "SLEEP_DURATION_H", "days", 7))),
            other.headers(), HttpStatus.OK, AtlasResponse.class);

        Map<?, ?> value = (Map<?, ?>) r.getBlocks().getFirst().getPayload().get("value");
        assertThat(value.get("formatted")).isEqualTo("–");
        assertThat(r.getBlocks().getFirst().getPayload().get("sampleSize")).isEqualTo(0);
    }

    @Test
    void testCreateView_shouldReturn404_forAnotherUsersActionCard() {
        UUID owner = ownerId();
        var conversation = conversations.conversation(owner);
        var message = messages.message(conversation, "assistant", "Beírjam?");
        var card = new io.mrkuhne.mezo.feature.chataction.entity.ChatActionEntity();
        card.setCreatedBy(owner);
        card.setConversationId(conversation.getId());
        card.setMessageId(message.getId());
        card.setType("water");
        card.setPayload(Map.of("amountMl", 250));
        card.setExpiresAt(java.time.Instant.now().plusSeconds(3600));
        UUID cardId = cards.saveAndFlush(card).getId();
        RegisteredUser other = registerUser("Harmadik");

        postForBody("/api/atlas/views", request(block("action_preview", Map.of("actionId", cardId.toString()))),
            other.headers(), HttpStatus.NOT_FOUND, String.class);
        AtlasResponse mine = postForBody("/api/atlas/views", request(block("action_preview", Map.of("actionId", cardId.toString()))),
            ownerAuthHeaders(), HttpStatus.OK, AtlasResponse.class);

        assertThat(mine.getBlocks().getFirst().getPayload()).containsEntry("status", "pending");
    }

    @Test
    void testKinds_shouldListEveryKindWithItsBlockType_andFlagTheTextKinds() {
        AtlasViewKindList kinds = getForBody("/api/atlas/views/kinds", ownerAuthHeaders(), HttpStatus.OK, AtlasViewKindList.class);

        assertThat(kinds.getKinds()).extracting(k -> k.getKind()).contains("metric", "time_series", "relationship", "sources", "insight");
        // the kinds other capabilities serve through the same block SPI are advertised while they are switched on
        assertThat(kinds.getKinds()).extracting(k -> k.getKind())
            .contains("discovery", "experiment_result", "review_summary", "twin_node", "import_preview").doesNotHaveDuplicates();
        assertThat(kinds.getKinds().stream().filter(k -> "twin_node".equals(k.getKind())).findFirst().orElseThrow().getBlockType())
            .isEqualTo("insight");
        assertThat(kinds.getKinds().stream().filter(k -> "relationship".equals(k.getKind())).findFirst().orElseThrow().getBlockType())
            .isEqualTo("evidence");
        assertThat(kinds.getKinds().stream().filter(k -> !k.getDataKind()).map(k -> k.getKind()).toList())
            .containsExactlyInAnyOrder("insight", "recommendation", "question", "choice");
    }

    @Test
    void testMetrics_shouldShowWhichDomainsTheOwnerSwitchedOff() {
        dataUse.set(ownerId(), Map.of("sleep", false));

        AtlasViewMetricList metrics = getForBody("/api/atlas/views/metrics", ownerAuthHeaders(), HttpStatus.OK, AtlasViewMetricList.class);

        assertThat(metrics.getMetrics().stream().filter(m -> "sleep".equals(m.getDomain()))).isNotEmpty().allMatch(m -> !m.getAllowed());
        assertThat(metrics.getMetrics().stream().filter(m -> "STEPS".equals(m.getKey())).findFirst().orElseThrow().getAllowed()).isTrue();
        assertThat(metrics.getMetrics()).extracting(m -> m.getKey()).doesNotContain("WEEKEND");
    }
}
