package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.reflection.entity.TextSignalEntity;
import io.mrkuhne.mezo.feature.companion.reflection.repository.TextSignalRepository;
import io.mrkuhne.mezo.feature.companion.reflection.service.ChatDaySignalService;
import io.mrkuhne.mezo.feature.companion.reflection.service.TextSignalCatchUpService;
import io.mrkuhne.mezo.feature.journal.entity.JournalEntryEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.CreatedAtBackdater;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.PausePopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;

/**
 * "Most ne tanulj" (mezo-rrjxe, T12): the reflection pass reads nothing from a paused local day - the text-signal
 * catch-up skips its notes, the chat-day signal is never extracted - while the control day right next to it is.
 * Gated classes covered here: KnowledgeRecheckService, PatternDetectionService.
 */
@ActiveProfiles("companion-fake")
class LearningPauseReflectionIT extends AbstractIntegrationTest {

    private static final LocalDate TODAY = LocalDate.now();
    private static final LocalDate PAUSED = TODAY.minusDays(1);
    private static final LocalDate CONTROL = TODAY.minusDays(2);

    @Autowired private TextSignalCatchUpService catchUp;
    @Autowired private ChatDaySignalService chatDay;
    @Autowired private TextSignalRepository signals;
    @Autowired private JournalPopulator journal;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private PausePopulator pauses;
    @Autowired private CreatedAtBackdater backdater;
    @Autowired private UserPopulator users;

    private void pauseThe(UUID owner, LocalDate day) {
        pauses.closed(owner, day.atStartOfDay(LearningPauseService.ZONE).toInstant(),
                day.plusDays(1).atStartOfDay(LearningPauseService.ZONE).toInstant());
    }

    @Test
    void theTextSignalCatchUp_skipsAPausedDaysNotes_andReadsTheControlDay() {
        UUID owner = users.createUser().getId();
        pauseThe(owner, PAUSED);
        JournalEntryEntity paused = journal.createEntry(owner, PAUSED, "Annával sétáltunk, jó nap volt.",
                JournalEntryEntity.SOURCE_QUICKINPUT);
        JournalEntryEntity control = journal.createEntry(owner, CONTROL, "Annával sétáltunk, jó nap volt.",
                JournalEntryEntity.SOURCE_QUICKINPUT);

        catchUp.catchUp(owner, TODAY);

        assertThat(signals.findByCreatedByAndSourceKindAndSourceIdAndDeletedFalse(
                owner, TextSignalEntity.SOURCE_JOURNAL, control.getId())).isNotEmpty();
        assertThat(signals.findByCreatedByAndSourceKindAndSourceIdAndDeletedFalse(
                owner, TextSignalEntity.SOURCE_JOURNAL, paused.getId())).isEmpty();
    }

    @Test
    void theChatDaySignal_isNeverExtractedForAPausedDay_butIsForTheControlDay() {
        UUID owner = users.createUser().getId();
        pauseThe(owner, PAUSED);
        AiConversationEntity c = conversations.conversation(owner);
        AiMessageEntity pausedMsg = messages.message(c, AiMessageEntity.ROLE_USER, "Fáradt vagyok, de jó kedvem van.");
        AiMessageEntity controlMsg = messages.message(c, AiMessageEntity.ROLE_USER, "Fáradt vagyok, de jó kedvem van.");
        backdater.backdate("ai_message", pausedMsg.getId(),
                PAUSED.atTime(12, 0).atZone(ZoneId.systemDefault()).toInstant());
        backdater.backdate("ai_message", controlMsg.getId(),
                CONTROL.atTime(12, 0).atZone(ZoneId.systemDefault()).toInstant());

        assertThat(chatDay.extractDay(owner, PAUSED)).isEmpty();
        assertThat(chatDay.extractDay(owner, CONTROL)).isPresent();
    }
}
