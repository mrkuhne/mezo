package io.mrkuhne.mezo.feature.chataction.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.ChatAction;
import io.mrkuhne.mezo.api.dto.CheckInResponse;
import io.mrkuhne.mezo.api.dto.LogWeightRequest;
import io.mrkuhne.mezo.api.dto.SaveCheckInRequest;
import io.mrkuhne.mezo.api.dto.UpdateJournalEntryRequest;
import io.mrkuhne.mezo.feature.biometrics.checkin.service.CheckInService;
import io.mrkuhne.mezo.feature.biometrics.weight.service.WeightLogService;
import io.mrkuhne.mezo.feature.dayclose.service.DayCloseService;
import io.mrkuhne.mezo.feature.journal.service.JournalService;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

class ChatActionLogsIT extends AbstractChatActionIT {

    @Autowired private WeightLogService weights;
    @Autowired private JournalService journal;
    @Autowired private CheckInService checkIns;
    @Autowired private DayCloseService dayClose;

    private UUID user;
    private LocalDate day;

    @BeforeEach
    void setUp() {
        user = users.populateUser("logs-" + UUID.randomUUID() + "@test.local");
        day = today.today();
    }

    private ChatAction confirm(ChatAction card) {
        ChatAction done = actions.confirm(user, card.getId(), null);
        assertThat(done.getStatus()).as("reason: %s", done.getReason()).isEqualTo("done");
        return done;
    }

    private CheckInResponse slot(String time) {
        return checkIns.listForDay(user, day).stream().filter(c -> time.equals(c.getSlotTime())).findFirst().orElse(null);
    }

    @Test
    void testWeight_shouldBeLoggedAndTakenBack_whenConfirmedAndUndone() {
        weights.log(user, LogWeightRequest.builder().date(day.minusDays(1)).weightKg(new BigDecimal("80.5")).build());
        ChatAction card = propose(user, "propose_weight", "{\"weightKg\":80.1}");
        assertThat(card.getPayload()).containsEntry("lastKg", 80.5).containsEntry("lastDate", day.minusDays(1).toString());

        confirm(card);
        assertThat(weights.list(user)).hasSize(2);
        actions.undo(user, card.getId());
        assertThat(weights.list(user)).singleElement()
            .satisfies(w -> assertThat(w.getValue()).isEqualByComparingTo("80.5"));
    }

    @Test
    void testJournal_shouldNotBeDeleted_whenItWasRewrittenSince() {
        ChatAction card = propose(user, "propose_journal", "{\"text\":\"Jó nap volt.\"}");
        confirm(card);
        var entry = journal.list(user, day, day).getFirst();
        assertThat(entry.getText()).isEqualTo("Jó nap volt.");

        journal.update(user, entry.getId(), new UpdateJournalEntryRequest().text("Mégsem volt jó."));
        assertThatThrownBy(() -> actions.undo(user, card.getId())).hasMessage(ChatActionErrors.CHANGED);
        journal.update(user, entry.getId(), new UpdateJournalEntryRequest().text("Jó nap volt."));
        assertThat(actions.undo(user, card.getId()).getStatus()).isEqualTo("undone");
        assertThat(journal.list(user, day, day)).isEmpty();
    }

    @Test
    void testCheckIn_shouldJoinTheSlotAndRestoreIt_whenTheSlotHadAnswers() {
        checkIns.save(user, new SaveCheckInRequest().date(day).slotTime("10:00").state("done").energy(4).mood(6).note("reggeli"));
        ChatAction card = propose(user, "propose_checkin",
            "{\"energy\":7,\"stress\":3,\"note\":\"jobb\",\"slotTime\":\"10:00\"}");
        confirm(card);

        assertThat(slot("10:00")).satisfies(c -> {
            assertThat(c.getEnergy()).isEqualTo(7);
            assertThat(c.getStress()).isEqualTo(3);
            assertThat(c.getMood()).isEqualTo(6);
            assertThat(c.getNote()).isEqualTo("reggeli\njobb");
        });
        actions.undo(user, card.getId());
        assertThat(slot("10:00")).satisfies(c -> {
            assertThat(c.getEnergy()).isEqualTo(4);
            assertThat(c.getStress()).isNull();
            assertThat(c.getNote()).isEqualTo("reggeli");
        });
    }

    @Test
    void testCheckIn_shouldEmptyTheSlotAndLeaveItWritable_whenItWasEmptyBefore() {
        ChatAction card = propose(user, "propose_checkin", "{\"energy\":7,\"slotTime\":\"10:00\"}");
        confirm(card);
        actions.undo(user, card.getId());
        assertThat(slot("10:00")).isNull();
        checkIns.save(user, new SaveCheckInRequest().date(day).slotTime("10:00").state("done").energy(5));
        assertThat(slot("10:00").getEnergy()).isEqualTo(5);
    }

    @Test
    void testCheckIn_shouldNotOverwrite_whenTheSlotWasFilledInAgainSince() {
        ChatAction card = propose(user, "propose_checkin", "{\"energy\":7,\"slotTime\":\"10:00\"}");
        confirm(card);
        checkIns.save(user, new SaveCheckInRequest().date(day).slotTime("10:00").state("done").energy(2));
        assertThatThrownBy(() -> actions.undo(user, card.getId())).hasMessage(ChatActionErrors.CHANGED);
        assertThat(slot("10:00").getEnergy()).isEqualTo(2);
    }

    @Test
    void testDayClose_shouldCloseTheDayAndOpenItAgain_whenConfirmedAndUndone() {
        checkIns.save(user, new SaveCheckInRequest().date(day).slotTime("20:00").state("done").mood(5));
        ChatAction card = propose(user, "propose_day_close",
            "{\"dayBalance\":8,\"eveningEnergy\":6,\"journalText\":\"Sokat sétáltam.\"}");
        confirm(card);
        assertThat(dayClose.get(user, day)).hasValueSatisfying(c -> {
            assertThat(c.getEveningEnergy()).isEqualTo(6);
            assertThat(c.getJournalText()).isEqualTo("Sokat sétáltam.");
        });
        assertThat(slot("20:00").getDayRating()).isEqualTo(8);

        actions.undo(user, card.getId());
        assertThat(dayClose.get(user, day)).isEmpty();
        assertThat(journal.list(user, day, day)).isEmpty();
        assertThat(slot("20:00")).satisfies(c -> {
            assertThat(c.getDayRating()).isNull();
            assertThat(c.getMood()).isEqualTo(5);
        });
        confirm(propose(user, "propose_day_close", "{\"dayBalance\":4}"));
    }

    @Test
    void testDayClose_shouldExpire_whenTheDayWasClosedSince() {
        ChatAction card = propose(user, "propose_day_close", "{\"dayBalance\":8}");
        ChatAction other = propose(user, "propose_day_close", "{\"dayBalance\":3}");
        confirm(other);

        ChatAction late = actions.confirm(user, card.getId(), null);
        assertThat(late.getStatus()).isEqualTo("expired");
        assertThat(late.getReason()).isEqualTo("Ezt a napot már lezártad.");
        assertThat(slot("20:00").getDayRating()).isEqualTo(3);
        assertThatThrownBy(() -> actions.confirm(user, propose(user, "propose_water", "{\"amountMl\":100}").getId(),
            Map.of("amountMl", "sok"))).hasMessage("VALIDATION_INVALID_VALUE");
    }
}
