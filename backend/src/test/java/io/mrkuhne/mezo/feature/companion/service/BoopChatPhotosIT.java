package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.CreateConversationRequest;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.common.image.ImageStore;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.time.Duration;
import java.util.List;
import java.util.UUID;
import javax.imageio.ImageIO;
import org.awaitility.Awaitility;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * mezo-r36n9.313 (Boop chat 1b): photos sent with a chat question — upload, the model sees them on that turn only,
 * they stay on the question row, a short note lands in the background and rides later turns' history, and they go
 * with a deleted thread. Not @Transactional: the note is written after commit.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.companion.conversation.enabled=true")
class BoopChatPhotosIT extends AbstractIntegrationTest {

    @Autowired private ChatService chatService;
    @Autowired private ChatStreamService chatStreamService;
    @Autowired private ChatPhotoService chatPhotoService;
    @Autowired private ConversationService conversationService;
    @Autowired private AiMessageRepository messageRepository;
    @Autowired private ImageStore imageStore;
    @Autowired private FakeCompanionLlm fakeLlm;
    @Autowired private DatabasePopulator databasePopulator;

    private static MockMultipartFile png() throws Exception {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        ImageIO.write(new BufferedImage(16, 12, BufferedImage.TYPE_INT_RGB), "png", out);
        return new MockMultipartFile("photo", "photo.png", "image/png", out.toByteArray());
    }

    private UUID user(String tag) {
        return databasePopulator.populateUser("photos-" + tag + "-" + UUID.randomUUID() + "@test.local");
    }

    private UUID conversation(UUID user, boolean thread) {
        return conversationService.create(user, CreateConversationRequest.builder()
                .channel(CreateConversationRequest.ChannelEnum.BOOP).title(thread ? "Külön szál" : null).build()).getId();
    }

    private AiMessageEntity questionRow(UUID conversation, UUID user, String text) {
        return messageRepository.findByConversationIdAndCreatedByAndDeletedFalseOrderByCreatedAtAsc(conversation, user)
                .stream().filter(m -> text.equals(m.getContent())).findFirst().orElseThrow();
    }

    @Test
    void testSendMessage_shouldShowPhotosToTheModelOnce_keepThemOnTheRow_andNoteThemForLaterTurns() throws Exception {
        UUID user = user("sync");
        UUID conversation = conversation(user, false);
        UUID photo = chatPhotoService.upload(user, conversation, png());
        int before = fakeLlm.turnPhotos().size();

        MessageResponse answer = chatService.sendMessage(user, conversation, SendMessageRequest.builder()
                .content("Jó ez így edzés előtt?").photoIds(List.of(photo)).build());

        assertThat(answer.getContent()).isNotBlank();
        // the answering call carried the photo on its user message
        assertThat(since(fakeLlm.turnPhotos(), before)).contains(1);
        AiMessageEntity question = questionRow(conversation, user, "Jó ez így edzés előtt?");
        assertThat(question.getPhotoIds()).containsExactly(photo);
        assertThat(conversationService.listMessages(user, conversation).stream()
                .filter(m -> "user".equals(m.getRole())).findFirst().orElseThrow().getPhotoIds()).containsExactly(photo);

        // the note lands after commit, and a later turn's history carries it instead of the bytes
        Awaitility.await().atMost(Duration.ofSeconds(10)).until(() ->
                questionRow(conversation, user, "Jó ez így edzés előtt?").getPhotoNote() != null);
        AiMessageEntity noted = questionRow(conversation, user, "Jó ez így edzés előtt?");
        assertThat(ChatPhotoService.withPhotoNote(noted, noted.getContent()))
                .isEqualTo("[Kép a kérdés mellett: Például: egy tál zabkása áfonyával és egy bögre kávé.] Jó ez így edzés előtt?");

        int mark = fakeLlm.turnPhotos().size();
        chatService.sendMessage(user, conversation, SendMessageRequest.builder().content("És mit egyek utána?").build());
        assertThat(since(fakeLlm.turnPhotos(), mark)).containsOnly(0);
        assertThat(PhotoNoteWriter.MARKER).isEqualTo(FakeCompanionLlm.PHOTO_NOTE_MARKER_MIRROR);
    }

    @Test
    void testStreamMessage_shouldShowPhotosToTheModel() throws Exception {
        UUID user = user("stream");
        UUID conversation = conversation(user, false);
        UUID photo = chatPhotoService.upload(user, conversation, png());
        int before = fakeLlm.turnPhotos().size();

        chatStreamService.streamMessage(user, conversation, SendMessageRequest.builder()
                .content("Milyen ez a kaja?").photoIds(List.of(photo)).build()).collectList().block();

        assertThat(since(fakeLlm.turnPhotos(), before)).contains(1);
        assertThat(questionRow(conversation, user, "Milyen ez a kaja?").getPhotoIds()).containsExactly(photo);
    }

    @Test
    void testValidate_shouldRejectForeignAndTooManyPhotos_andUploadShouldRejectNonImages() throws Exception {
        UUID user = user("guard");
        UUID other = user("guard-other");
        UUID conversation = conversation(user, false);
        UUID foreign = chatPhotoService.upload(other, conversation(other, false), png());

        assertThatThrownBy(() -> chatService.sendMessage(user, conversation, SendMessageRequest.builder()
                .content("Ez mi?").photoIds(List.of(foreign)).build()))
                .isInstanceOfSatisfying(SystemRuntimeErrorException.class,
                        e -> assertThat(e.getStatus()).isEqualTo(HttpStatus.NOT_FOUND));

        List<UUID> five = new java.util.ArrayList<>();
        for (int i = 0; i < 5; i++) {
            five.add(chatPhotoService.upload(user, conversation, png()));
        }
        assertThatThrownBy(() -> chatPhotoService.validate(user, five))
                .isInstanceOfSatisfying(SystemRuntimeErrorException.class,
                        e -> assertThat(e.getStatus()).isEqualTo(HttpStatus.BAD_REQUEST));

        assertThatThrownBy(() -> chatPhotoService.upload(user, conversation,
                new MockMultipartFile("photo", "x.txt", "image/png", "nem kép".getBytes())))
                .isInstanceOfSatisfying(SystemRuntimeErrorException.class,
                        e -> assertThat(e.getStatus()).isEqualTo(HttpStatus.BAD_REQUEST));
        assertThatThrownBy(() -> chatPhotoService.get(user, foreign))
                .isInstanceOfSatisfying(SystemRuntimeErrorException.class,
                        e -> assertThat(e.getStatus()).isEqualTo(HttpStatus.NOT_FOUND));
    }

    @Test
    void testDeleteConversation_shouldDeleteItsPhotos() throws Exception {
        UUID user = user("delete");
        UUID thread = conversation(user, true);
        UUID photo = chatPhotoService.upload(user, thread, png());
        chatService.sendMessage(user, thread, SendMessageRequest.builder()
                .content("Hogy kell használni ezt a gépet?").photoIds(List.of(photo)).build());
        assertThat(imageStore.get(user, photo)).isPresent();

        conversationService.delete(user, thread);

        assertThat(imageStore.get(user, photo)).isEmpty();
    }

    /** One snapshot, then the tail: reading the fake's list twice races its background callers (a call landing
     *  between the two reads made the second size larger than the first copy: IndexOutOfBounds on CI). */
    private static <T> List<T> since(List<T> snapshot, int from) {
        return snapshot.subList(from, snapshot.size());
    }
}
