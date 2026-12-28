package io.mrkuhne.mezo.feature.proactive;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.FeedMessageResponse;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.proactive.entity.AdviceActionKey;
import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEntity;
import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEnvelope;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.CompanionMessagePopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.ActiveProfiles;
import tools.jackson.databind.JsonNode;

/**
 * HTTP-level companion-feed read (unified {@code GET /api/proactive/feed}): the persisted rows only. The read
 * never generates (mezo-r36n9.574); {@code ProactiveApiDailyMessagesIT} pins that.
 */
@ActiveProfiles("companion-fake")
class ProactiveApiFeedIT extends ApiIntegrationTest {

    @Autowired private CompanionMessagePopulator companionMessagePopulator;
    @Autowired private AppUserRepository appUserRepository;
    @Autowired private OwnerProperties ownerProperties;

    private UUID ownerId() {
        return appUserRepository.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
    }

    @Test
    void testGetFeed_shouldReturnEmptyList_whenNoMessagesAndNoNarrativeMemory() {
        List<FeedMessageResponse> feed = getForList(
                "/api/proactive/feed", ownerAuthHeaders(), HttpStatus.OK, FeedMessageResponse.class);

        assertThat(feed).isEmpty();
    }

    @Test
    void testGetFeed_shouldReturnMessagesInGeneratedOrder_whenRowsExist() {
        LocalDate today = LocalDate.now(); // read ONCE — both rows and the assert below share it
        CompanionMessageEntity morningRow = companionMessagePopulator.createMessage(ownerId(), today,
                CompanionMessageEntity.KIND_MORNING, "Jó reggelt", List.of("Mai terv."));
        CompanionMessageEntity sleepRow = companionMessagePopulator.createMessage(ownerId(), today,
                CompanionMessageEntity.KIND_SLEEP, "Jó alvás", List.of("Pihenten kelsz."));

        List<FeedMessageResponse> feed = getForList(
                "/api/proactive/feed", ownerAuthHeaders(), HttpStatus.OK, FeedMessageResponse.class);

        assertThat(feed).extracting(FeedMessageResponse::getKind)
                .containsExactly(FeedMessageResponse.KindEnum.MORNING, FeedMessageResponse.KindEnum.SLEEP);
        assertThat(feed.get(0).getDate()).isEqualTo(today);
        assertThat(feed.get(0).getEyebrow()).isEqualTo("Jó reggelt");
        assertThat(feed.get(0).getBody()).containsExactly("Mai terv.");
        assertThat(feed.get(0).getRefs()).isEmpty();
        assertThat(feed.get(0).getGeneratedAt()).isNotNull();
        assertThat(feed.get(0).getId()).isEqualTo(morningRow.getId());
        assertThat(feed.get(1).getEyebrow()).isEqualTo("Jó alvás");
        assertThat(feed.get(1).getBody()).containsExactly("Pihenten kelsz.");
        assertThat(feed.get(1).getId()).isEqualTo(sleepRow.getId());
    }

    /**
     * mezo-wtl0: a flag- or setup-sourced advice card ships its EVIDENCE on the wire and no
     * suggestion list. The frontend renders the suggestions as a bullet list directly under the
     * body, and since the body is generated FROM those suggestions, that list was the library
     * sentence appearing a second time under its own paraphrase. Facts are a different thing —
     * they are the „Miből gondolom" evidence, which the body never repeats.
     */
    @Test
    void testGetFeed_shouldExposeTheAdviceCardsFacts_andNoSuggestions() {
        companionMessagePopulator.createAdvice(ownerId(), LocalDate.now(), "sleep_debt",
                "sleep_recover_tonight", "Mezo · észrevétel", "kártya szöveg",
                List.of("Alvásadósság: 1,6 óra/éjszaka"), List.of(), Instant.now());

        List<FeedMessageResponse> feed = getForList(
                "/api/proactive/feed", ownerAuthHeaders(), HttpStatus.OK, FeedMessageResponse.class);

        assertThat(feed).hasSize(1);
        assertThat(feed.get(0).getKind()).isEqualTo(FeedMessageResponse.KindEnum.ADVICE);
        assertThat(feed.get(0).getFacts()).containsExactly("Alvásadósság: 1,6 óra/éjszaka");
        assertThat(feed.get(0).getSuggestions()).isNotNull().isEmpty();
        assertThat(feed.get(0).getFlagKey()).isEqualTo("sleep_debt");
    }

    /** The once-ever QUESTION card (mezo-d58h.7.5) is the one {@code advice} row that still puts
     *  suggestions on the wire: they are its two one-tap ANSWERS, which the frontend reads as the
     *  answer key rather than rendering as a bullet list. Losing them here would leave a question
     *  on screen with nothing to tap. */
    @Test
    void testGetFeed_shouldExposeTheQuestionCardsAnswersAsSuggestions() {
        companionMessagePopulator.createQuestion(ownerId(), LocalDate.now(),
                "question_feature_abandonment", "Mezo · kérdés",
                "Tudatosan tetted félre, vagy csak kikopott? 👍 / 👎",
                List.of("Az elmúlt 30 napban nem volt bejegyzés."),
                List.of("👍 — igen", "👎 — nem"), Instant.now());

        List<FeedMessageResponse> feed = getForList(
                "/api/proactive/feed", ownerAuthHeaders(), HttpStatus.OK, FeedMessageResponse.class);

        assertThat(feed).hasSize(1);
        assertThat(feed.get(0).getKind()).isEqualTo(FeedMessageResponse.KindEnum.ADVICE);
        assertThat(feed.get(0).getSuggestions()).containsExactly("👍 — igen", "👎 — nem");
        assertThat(feed.get(0).getFacts()).containsExactly("Az elmúlt 30 napban nem volt bejegyzés.");
    }

    @Test
    void testGetFeed_shouldExposeTheAdviceCardsActions() {
        companionMessagePopulator.createAdviceWithActions(ownerId(), LocalDate.now(), "sleep_debt",
                "sleep_recover_tonight", "Mezo · észrevétel", "kártya szöveg",
                List.of("tény"), List.of("javaslat"),
                List.of(new CompanionMessageEnvelope.Action(
                        AdviceActionKey.SHIFT_SLEEP_ANCHOR, "Horgony −30 perc", Map.of("minutes", -30))),
                null, Instant.now());

        // Raw body FIRST — params-value-type integrity (mezo-d58h.5 review finding) can only be
        // pinned at the JSON level: a numeric-vs-string mixup round-trips CLEANLY through the
        // DTO's Map<String,Object> in either direction, so a DTO-only assertion could pass even
        // if the wire actually carried "-30" (a quoted string) instead of -30 (a number). The
        // apply layer (a later task) reads this value as a number; the wire must actually carry one.
        String rawBody = getForBody(
                "/api/proactive/feed", ownerAuthHeaders(), HttpStatus.OK, String.class);
        JsonNode paramsNode = objectMapper.readTree(rawBody).get(0).get("actions").get(0).get("params");
        assertThat(paramsNode.get("minutes").isNumber())
                .withFailMessage("expected a JSON number, got: %s", paramsNode.get("minutes"))
                .isTrue();
        assertThat(paramsNode.get("minutes").asInt()).isEqualTo(-30);

        List<FeedMessageResponse> feed = getForList(
                "/api/proactive/feed", ownerAuthHeaders(), HttpStatus.OK, FeedMessageResponse.class);

        assertThat(feed).hasSize(1);
        assertThat(feed.get(0).getActions()).hasSize(1);
        assertThat(feed.get(0).getActions().get(0).getKey().getValue())
                .isEqualTo(AdviceActionKey.SHIFT_SLEEP_ANCHOR);
        assertThat(feed.get(0).getActions().get(0).getLabel()).isEqualTo("Horgony −30 perc");
        assertThat(feed.get(0).getActions().get(0).getParams()).containsEntry("minutes", -30);
        assertThat(feed.get(0).getApplied()).isNull();
    }
}
