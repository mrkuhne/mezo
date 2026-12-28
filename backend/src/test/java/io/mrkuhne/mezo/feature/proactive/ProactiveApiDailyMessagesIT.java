package io.mrkuhne.mezo.feature.proactive;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.DailyMessageResponse;
import io.mrkuhne.mezo.api.dto.DailyMessagesResponse;
import io.mrkuhne.mezo.api.dto.FeedMessageResponse;
import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEnvelope;
import io.mrkuhne.mezo.feature.proactive.repository.CompanionMessageRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.CompanionMessagePopulator;
import io.mrkuhne.mezo.support.populator.DailySummaryPopulator;
import java.time.LocalDate;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.ActiveProfiles;

/** {@code GET /api/proactive/daily-messages} (mezo-r36n9.574): one day's three messages and the days that have any. */
@ActiveProfiles("companion-fake")
class ProactiveApiDailyMessagesIT extends ApiIntegrationTest {

    @Autowired private CompanionMessagePopulator messages;
    @Autowired private CompanionMessageRepository repository;
    @Autowired private DailySummaryPopulator summaries;

    private final LocalDate today = LocalDate.now();

    private DailyMessagesResponse read(RegisteredUser user, String query) {
        return getForBody("/api/proactive/daily-messages" + query, user.headers(), HttpStatus.OK, DailyMessagesResponse.class);
    }

    @Test
    void read_shouldReturnOnlyTheThreeMessages_inTheOrderOfTheDay() {
        RegisteredUser user = registerUser("Daily Messages");
        messages.createMessage(user.id(), today, "evening", "Este", List.of("c"));
        messages.createMessage(user.id(), today, "sleep", "Alvás", List.of("x"));
        messages.createMessage(user.id(), today, "advice", "Tanács", List.of("y"));
        var midday = messages.createMessage(user.id(), today, "midday", "Dél", List.of("b", "b2"));
        midday.setContent(new CompanionMessageEnvelope("Dél", List.of("b", "b2"), List.of()).withLead("Egy mondat."));
        repository.saveAndFlush(midday);
        messages.createMessage(user.id(), today, "morning", "Reggel", List.of("a"));

        DailyMessagesResponse day = read(user, "");

        assertThat(day.getDate()).isEqualTo(today);
        assertThat(day.getMessages()).extracting(m -> m.getPart().getValue()).containsExactly("morning", "midday", "evening");
        assertThat(day.getMessages()).extracting(DailyMessageResponse::getTitle).containsExactly("Reggel", "Dél", "Este");
        assertThat(day.getMessages()).extracting(DailyMessageResponse::getLead).containsExactly(null, "Egy mondat.", null);
        assertThat(day.getMessages().get(1).getBody()).containsExactly("b", "b2");
    }

    @Test
    void read_shouldListTheDaysToGoBackTo_ofThisAccountOnly() {
        RegisteredUser user = registerUser("Days");
        RegisteredUser other = registerUser("Other Days");
        messages.createMessage(user.id(), today.minusDays(40), "morning", "r", List.of("a"));
        messages.createMessage(user.id(), today.minusDays(3), "evening", "e", List.of("a"));
        messages.createMessage(user.id(), today.minusDays(3), "midday", "d", List.of("a"));
        messages.createMessage(user.id(), today.minusDays(2), "weight", "s", List.of("a"));
        messages.createMessage(other.id(), today.minusDays(1), "morning", "x", List.of("x"));

        DailyMessagesResponse day = read(user, "?date=" + today.minusDays(3));

        assertThat(day.getDays()).containsExactly(today.minusDays(40), today.minusDays(3));
        assertThat(day.getMessages()).hasSize(2);
        assertThat(read(user, "?date=" + today.minusDays(1)).getMessages()).isEmpty();
    }

    @Test
    void read_shouldSayAtlas_whenAnOldTextSaysMezo_andLeaveTheStoredTextAlone() {
        RegisteredUser user = registerUser("Old Name");
        var row = messages.createMessage(user.id(), today, "morning", "Mezo · reggel",
            List.of("A Mezo szerint a mezociklusod jól halad, és a Mezo-üzenet erről szól."));

        DailyMessageResponse message = read(user, "").getMessages().getFirst();

        assertThat(message.getTitle()).isEqualTo("Atlas · reggel");
        assertThat(message.getBody()).containsExactly("Az Atlas szerint a mezociklusod jól halad, és az Atlas-üzenet erről szól.");
        assertThat(repository.findById(row.getId()).orElseThrow().getContent().eyebrow()).isEqualTo("Mezo · reggel");
    }

    /** Opening the app never starts a paid call: neither read may write a message (approved plan, 2026-12-28). */
    @Test
    void reads_shouldNeverMakeAMessage_whenTodayHasNone() {
        RegisteredUser user = registerUser("No Paid Read");
        summaries.summary(user.id(), today.minusDays(1), "Tegnap pihenőnap volt.");

        assertThat(read(user, "").getMessages()).isEmpty();
        assertThat(getForList("/api/proactive/feed", user.headers(), HttpStatus.OK, FeedMessageResponse.class)).isEmpty();

        assertThat(repository.findByCreatedByAndMessageDateOrderByGeneratedAtAsc(user.id(), today)).isEmpty();
    }
}
