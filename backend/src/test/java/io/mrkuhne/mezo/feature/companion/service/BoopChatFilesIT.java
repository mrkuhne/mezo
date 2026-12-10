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
}
