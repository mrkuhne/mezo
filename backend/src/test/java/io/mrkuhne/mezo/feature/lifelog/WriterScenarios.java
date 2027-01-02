package io.mrkuhne.mezo.feature.lifelog;

import io.mrkuhne.mezo.api.dto.CreateConversationRequest;
import io.mrkuhne.mezo.api.dto.CreateConversationRequest.ChannelEnum;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.boop.service.NightScenario;
import io.mrkuhne.mezo.feature.character.entity.TeamChatThreadEntity;
import io.mrkuhne.mezo.feature.character.service.CharacterObservationService;
import io.mrkuhne.mezo.feature.character.service.CharacterReplyEvaluation;
import io.mrkuhne.mezo.feature.character.service.chat.TeamChatReplyVoiceWriter;
import io.mrkuhne.mezo.feature.character.service.chat.TeamChatVoiceWriter;
import io.mrkuhne.mezo.feature.character.service.szakertok.SzakertokProposer;
import io.mrkuhne.mezo.feature.companion.flags.service.FlagKey;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.companion.service.ConversationService;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.proactive.entity.DiagnosisEntity;
import io.mrkuhne.mezo.feature.proactive.service.DiagnosisGenerator;
import io.mrkuhne.mezo.support.populator.CharacterReplyPopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.EnumMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Consumer;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestComponent;

/** What makes the experts, the cause finder, the night's words and the chat's inner steps ask the model ({@link PromptCaptureIT}). */
@TestComponent
public class WriterScenarios {

    /** The fake model repeats his words, and the answer may not speak of a dose: it is asked again. */
    static final String ABOUT_A_DOSE = "Szerinted emeljük a retatrutidot?";

    private static final List<String> THE_RAISE = List.of("Terhelés 7 nap átlagban: 610 perc-ekvivalens");

    @Autowired private NightScenario nights;
    @Autowired private DiagnosisGenerator diagnoses;
    @Autowired private SzakertokProposer experts;
    @Autowired private CharacterObservationService observations;
    @Autowired private JournalPopulator journal;
    @Autowired private CharacterReplyEvaluation replies;
    @Autowired private CharacterReplyPopulator character;
    @Autowired private TeamChatVoiceWriter teamChat;
    @Autowired private TeamChatReplyVoiceWriter teamChatReplies;
    @Autowired private ChatService chat;
    @Autowired private ConversationService conversations;
    @Autowired private SleepLogPopulator sleeps;
    @Autowired private CheckInPopulator checkIns;

    private final LocalDate today = LocalDate.now(FactSamples.ZONE);

    Map<AiFeature, Consumer<UUID>> all() {
        Map<AiFeature, Consumer<UUID>> all = new EnumMap<>(AiFeature.class);
        all.put(AiFeature.NIGHT_REVIEW, o -> nights.writes(o, today));
        all.put(AiFeature.DIAGNOSIS, o -> {
            daysBefore(o, 42);
            diagnoses.generate(o, today, DiagnosisEntity.PHENOMENON_FATIGUE);
        });
        all.put(AiFeature.EXPERT_EXPERIMENT, o -> {
            daysBefore(o, 12);
            character.claim(o);
            experts.proposeExperiment(o, today);
        });
        all.put(AiFeature.EXPERT_PREDICTION, o -> {
            daysBefore(o, 12);
            character.claim(o);
            experts.proposePrediction(o, today);
        });
        all.put(AiFeature.OBSERVATION, o -> {
            journal.createEntry(o, today.minusDays(1), "Fáradtan keltem.", "quickinput");
            observations.generateForDay(o, today.minusDays(1));
        });
        all.put(AiFeature.CHARACTER_REPLY,
            o -> replies.evaluate(character.savedReply(o, character.claim(o), "Csak hétköznap van így.")));
        all.put(AiFeature.TEAM_CHAT, o -> teamChat.write(o, thread(o), "OPEN", THE_RAISE, "Ma legyen könnyebb nap.", false));
        all.put(AiFeature.TEAM_CHAT_REPLY,
            o -> teamChatReplies.write(o, thread(o), List.of("Meccs volt."), THE_RAISE, null));
        all.put(AiFeature.CHAT_PLAN, o -> says(o, "Hogy aludtam az éjjel?"));
        all.put(AiFeature.CHAT_RETRY, o -> says(o, ABOUT_A_DOSE));
        return all;
    }

    /** Nights and mornings on {@code n} days before today: enough to weigh something. */
    private void daysBefore(UUID owner, int n) {
        for (int i = 1; i <= n; i++) {
            sleeps.createSleepLog(owner, today.minusDays(i), new BigDecimal("7.0"), 6);
            checkIns.createCheckIn(owner, today.minusDays(i), "08:00", 6, 4, null);
        }
    }

    private void says(UUID owner, String words) {
        chat.sendMessage(owner, conversations.create(owner, new CreateConversationRequest().channel(ChannelEnum.BOOP)).getId(),
            SendMessageRequest.builder().content(words).build());
    }

    private static TeamChatThreadEntity thread(UUID owner) {
        TeamChatThreadEntity t = new TeamChatThreadEntity();
        t.setId(UUID.randomUUID());
        t.setCreatedBy(owner);
        t.setFlagKey(FlagKey.LOAD_FUEL_MISMATCH);
        t.setOwnerCharacter("falat");
        t.setStatus("OPEN");
        t.setOpenedAt(Instant.now());
        return t;
    }
}
