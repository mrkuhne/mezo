package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.CreateConversationRequest;
import io.mrkuhne.mezo.feature.companion.entity.ChatFileReadMode;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.io.ByteArrayOutputStream;
import java.util.UUID;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * mezo-r36n9.314 (Boop chat 1c): files sent with a chat question. Not @Transactional: the note is written after commit.
 * Fixtures are invented (built in-test).
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.companion.conversation.enabled=true")
class BoopChatFilesIT extends AbstractIntegrationTest {

    @Autowired ChatFileService chatFileService;
    @Autowired ConversationService conversationService;
    @Autowired DatabasePopulator databasePopulator;
    @Autowired ChatService chatService;
    @Autowired ChatStreamService chatStreamService;
    @Autowired ChatPhotoService chatPhotoService;
    @Autowired io.mrkuhne.mezo.common.image.ImageStore imageStore;
    @Autowired io.mrkuhne.mezo.feature.companion.repository.ChatFileRepository fileRepository;
    @Autowired io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm fakeLlm;

    static MockMultipartFile pdf(String name, int pages) throws Exception {
        try (PDDocument doc = new PDDocument()) {
            for (int i = 0; i < pages; i++) doc.addPage(new PDPage());
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            doc.save(out);
            return new MockMultipartFile("file", name, "application/pdf", out.toByteArray());
        }
    }

    static MockMultipartFile text(String name, String content) {
        return new MockMultipartFile("file", name, "text/plain", content.getBytes(java.nio.charset.StandardCharsets.UTF_8));
    }

    UUID user(String tag) {
        return databasePopulator.populateUser("files-" + tag + "-" + UUID.randomUUID() + "@test.local");
    }

    UUID conversation(UUID user) {
        return conversationService.create(user, CreateConversationRequest.builder()
                .channel(CreateConversationRequest.ChannelEnum.BOOP).title("Külön szál").build()).getId();
    }

    @Test
    void testUpload_shouldStoreFileWithReadingMode() throws Exception {
        UUID user = user("upload");
        UUID conversation = conversation(user);
        var stored = chatFileService.upload(user, conversation, pdf("lelet-peldaul.pdf", 2));
        assertThat(stored.getReadMode()).isEqualTo(ChatFileReadMode.FILE);
        assertThat(stored.getPageCount()).isEqualTo(2);
        assertThat(stored.getName()).isEqualTo("lelet-peldaul.pdf");
        var plan = chatFileService.upload(user, conversation, text("terv.txt", "Hétfő: guggolás 5×5"));
        assertThat(plan.getReadMode()).isEqualTo(ChatFileReadMode.TEXT);
        assertThat(chatFileService.get(user, plan.getId())).isPresent();
    }

    @Test
    void testUpload_shouldReject_whenOver20MbOrUnsupportedTypeOrUnreadable() {
        UUID user = user("guard");
        UUID conversation = conversation(user);
        var big = new MockMultipartFile("file", "nagy.txt", "text/plain", new byte[(int) ChatFileService.MAX_BYTES + 1]);
        assertThatThrownBy(() -> chatFileService.upload(user, conversation, big))
                .isInstanceOfSatisfying(SystemRuntimeErrorException.class, e -> assertThat(e.getStatus()).isEqualTo(HttpStatus.BAD_REQUEST));
        assertThatThrownBy(() -> chatFileService.upload(user, conversation,
                new MockMultipartFile("file", "a.zip", "application/zip", new byte[] {1, 2})))
                .isInstanceOfSatisfying(SystemRuntimeErrorException.class, e -> assertThat(e.getStatus()).isEqualTo(HttpStatus.BAD_REQUEST));
        assertThatThrownBy(() -> chatFileService.upload(user, conversation,
                new MockMultipartFile("file", "rossz.pdf", "application/pdf", "nem pdf".getBytes())))
                .isInstanceOfSatisfying(SystemRuntimeErrorException.class, e -> assertThat(e.getStatus()).isEqualTo(HttpStatus.BAD_REQUEST));
    }

    @Test
    void testGet_shouldReturnEmpty_whenOtherOwner() throws Exception {
        UUID user = user("owner");
        UUID other = user("other");
        var stored = chatFileService.upload(user, conversation(user), text("etrend.txt", "Reggeli: zabkása"));
        assertThat(chatFileService.get(other, stored.getId())).isEmpty();
        assertThatThrownBy(() -> chatFileService.upload(other, conversation(user), text("x.txt", "x")))
                .isInstanceOf(SystemRuntimeErrorException.class);
    }

    private java.util.List<String> docsSince(int mark) {
        var all = fakeLlm.turnDocuments();
        return all.subList(mark, all.size()).stream().filter(s -> !s.isEmpty()).distinct().toList();
    }

    private io.mrkuhne.mezo.api.dto.SendMessageRequest ask(String text, UUID fileId) {
        return io.mrkuhne.mezo.api.dto.SendMessageRequest.builder().content(text).fileId(fileId).build();
    }

    @Test
    void testAsk_shouldShowFile_keepItForFollowUps_replaceItWithANewer_andNoteIt() throws Exception {
        UUID user = user("turns");
        UUID conversation = conversation(user);
        var lelet = chatFileService.upload(user, conversation, pdf("lelet-peldaul.pdf", 2));

        int mark = fakeLlm.turnDocuments().size();
        chatService.sendMessage(user, conversation, ask("Mit gondolsz erről?", lelet.getId()));
        assertThat(docsSince(mark)).containsExactly("lelet-peldaul.pdf|pdf");

        mark = fakeLlm.turnDocuments().size();
        chatService.sendMessage(user, conversation, ask("És a második oldal?", null));
        assertThat(docsSince(mark)).containsExactly("lelet-peldaul.pdf|pdf");

        var terv = chatFileService.upload(user, conversation, text("terv-peldaul.txt", "Hétfő: guggolás 5×5"));
        mark = fakeLlm.turnDocuments().size();
        chatStreamService.streamMessage(user, conversation, ask("Ez jó terv?", terv.getId())).collectList().block();
        assertThat(docsSince(mark)).containsExactly("terv-peldaul.txt|text");

        org.awaitility.Awaitility.await().atMost(java.time.Duration.ofSeconds(10))
                .until(() -> fileRepository.findRefs(user, java.util.List.of(lelet.getId())).getFirst().getFileNote() != null);
        var listed = conversationService.listMessages(user, conversation).stream()
                .filter(m -> "user".equals(m.getRole()) && m.getFile() != null).toList();
        assertThat(listed).extracting(m -> m.getFile().getName()).containsExactly("lelet-peldaul.pdf", "terv-peldaul.txt");
        assertThat(listed.getFirst().getFile().getPages()).isEqualTo(2);
    }

    @Test
    void testAsk_shouldReject_whenFileOfAnotherConversationOrOwner() throws Exception {
        UUID user = user("guard-ask");
        UUID first = conversation(user);
        UUID second = conversation(user);
        var file = chatFileService.upload(user, first, text("a.txt", "a"));
        assertThatThrownBy(() -> chatService.sendMessage(user, second, ask("Ez mi?", file.getId())))
                .isInstanceOf(SystemRuntimeErrorException.class);
        UUID other = user("guard-ask-other");
        assertThatThrownBy(() -> chatService.sendMessage(other, conversation(other), ask("Ez mi?", file.getId())))
                .isInstanceOfSatisfying(SystemRuntimeErrorException.class, e -> assertThat(e.getStatus()).isEqualTo(HttpStatus.NOT_FOUND));
    }

    @Test
    void testDeleteConversation_shouldDeleteFilesAndChatPhotos_butNeverAMealPhoto() throws Exception {
        UUID user = user("delete");
        UUID thread = conversation(user);
        var file = chatFileService.upload(user, thread, text("etrend-peldaul.txt", "Reggeli: zabkása"));
        chatService.sendMessage(user, thread, ask("Jó ez az étrend?", file.getId()));
        UUID meal = imageStore.put(user, BoopChatPhotosITSupport.png(), "image/png").id();

        // a meal photo id can never ride a chat question
        assertThatThrownBy(() -> chatService.sendMessage(user, thread, io.mrkuhne.mezo.api.dto.SendMessageRequest.builder()
                .content("Ez mi?").photoIds(java.util.List.of(meal)).build()))
                .isInstanceOfSatisfying(SystemRuntimeErrorException.class, e -> assertThat(e.getStatus()).isEqualTo(HttpStatus.NOT_FOUND));

        conversationService.delete(user, thread);
        assertThat(chatFileService.get(user, file.getId())).isEmpty();
        assertThat(imageStore.get(user, meal)).isPresent();
    }

    @Test
    void testDeleteUnsent_shouldDeleteAbandonedUploads_andRefuseSentOnes() throws Exception {
        UUID user = user("unsent");
        UUID conversation = conversation(user);
        var sent = chatFileService.upload(user, conversation, text("a.txt", "a"));
        chatService.sendMessage(user, conversation, ask("Mi ez?", sent.getId()));
        var abandoned = chatFileService.upload(user, conversation, text("b.txt", "b"));
        chatFileService.deleteUnsent(user, abandoned.getId());
        assertThat(chatFileService.get(user, abandoned.getId())).isEmpty();
        assertThatThrownBy(() -> chatFileService.deleteUnsent(user, sent.getId()))
                .isInstanceOfSatisfying(SystemRuntimeErrorException.class, e -> assertThat(e.getStatus()).isEqualTo(HttpStatus.CONFLICT));

        UUID photo = chatPhotoService.upload(user, conversation, BoopChatPhotosITSupport.multipartPng());
        chatPhotoService.deleteUnsent(user, photo);
        assertThat(imageStore.get(user, photo)).isEmpty();
    }
}
