package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.entity.ChatFileEntity;
import io.mrkuhne.mezo.feature.companion.repository.ChatFileRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.io.IOException;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

/**
 * Boop chat 1c (mezo-r36n9.314): files sent with a chat question. Upload checks the conversation is the caller's,
 * the kind and the 20 MB cap, then reads the file once ({@link ChatFileReader}); every read is owner-scoped.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class ChatFileService {

    public static final long MAX_OFFICE_BYTES = 10L * 1024 * 1024;
    static final long MAX_BYTES = 20L * 1024 * 1024;
    private static final int MAX_NAME = 200;

    private final ChatFileRepository files;
    private final ChatFileReader reader;
    private final ConversationService conversations;

    /** Not one transaction: parsing a long file must not hold a database connection (save has its own). */
    public ChatFileEntity upload(UUID userId, UUID conversationId, MultipartFile file) {
        conversations.getOwned(userId, conversationId);
        if (file == null || file.isEmpty()) throw error("COMPANION_FILE_UNREADABLE");
        if (file.getSize() > MAX_BYTES) throw error("COMPANION_FILE_TOO_LARGE");
        String name = cleanName(file.getOriginalFilename());
        ChatFileReader.Kind kind = ChatFileReader.kindOf(file.getContentType(), name);
        if (kind == null) throw error("COMPANION_FILE_UNSUPPORTED");
        // a Word / Excel file inflates ~10x when opened: kept small so it cannot exhaust the server's memory
        if (ChatFileReader.isOffice(kind) && file.getSize() > MAX_OFFICE_BYTES) throw error("COMPANION_OFFICE_TOO_LARGE");
        byte[] bytes;
        try {
            bytes = file.getBytes();
        } catch (IOException e) {
            throw error("COMPANION_FILE_UNREADABLE");
        }
        ChatFileReader.ReadResult read = reader.read(bytes, kind);
        ChatFileEntity entity = new ChatFileEntity();
        entity.setId(UUID.randomUUID());
        entity.setCreatedBy(userId);
        entity.setConversationId(conversationId);
        entity.setName(name);
        entity.setMimeType(mimeOf(kind));
        entity.setSizeBytes(bytes.length);
        entity.setPageCount(read.pages());
        entity.setReadMode(read.mode());
        entity.setExtractedText(read.text());
        entity.setUnreadNote(read.unreadNote());
        entity.setModelBytes(read.modelBytes() == bytes ? null : read.modelBytes());
        entity.setBytes(bytes);
        return files.save(entity);
    }

    @Transactional(readOnly = true)
    public Optional<ChatFileEntity> get(UUID userId, UUID fileId) {
        return files.findByIdAndCreatedBy(fileId, userId);
    }

    /** The id a question may carry: the caller's file of that conversation; null stays null. */
    @Transactional(readOnly = true)
    public UUID validate(UUID userId, UUID conversationId, UUID fileId) {
        if (fileId == null) return null;
        var owner = files.findOwner(userId, fileId).orElseThrow(ChatFileService::notFound);
        if (!owner.getConversationId().equals(conversationId)) throw error("COMPANION_FILE_UNSUPPORTED");
        return fileId;
    }

    /**
     * What the answering call gets (mezo-r36n9.314): the file this question carries, else the one the newest question
     * of the conversation carried — the PDF in FILE mode, the text in TEXT mode; never the bytes it does not need.
     */
    @Transactional(readOnly = true)
    public Optional<io.mrkuhne.mezo.feature.companion.llm.TurnImages.TurnDocument> documentInView(
            UUID userId, UUID conversationId, UUID fileId) {
        UUID id = fileId != null ? fileId : files.findIdInView(userId, conversationId).orElse(null);
        if (id == null) return Optional.empty();
        return files.findDoc(userId, id).map(d -> new io.mrkuhne.mezo.feature.companion.llm.TurnImages.TurnDocument(
                d.getName(), "FILE".equals(d.getReadMode()) ? d.getPdf() : null,
                "FILE".equals(d.getReadMode()) ? null : d.getExtractedText(), d.getUnreadNote()));
    }

    /** The note writer's input (no original bytes in TEXT mode). */
    @Transactional(readOnly = true)
    public Optional<ChatFileRepository.Doc> doc(UUID userId, UUID fileId) {
        return files.findDoc(userId, fileId);
    }

    /** The download: name, type and the original bytes only. */
    @Transactional(readOnly = true)
    public Optional<ChatFileRepository.Blob> blob(UUID userId, UUID fileId) {
        return files.findBlob(userId, fileId);
    }

    @Transactional
    public void deleteAllOfConversation(UUID userId, UUID conversationId) {
        files.deleteAllOfConversation(userId, conversationId);
    }

    /** An upload no question carried (the question was dropped) — deleted on request; a sent one stays. */
    @Transactional
    public void deleteUnsent(UUID userId, UUID fileId) {
        files.findOwner(userId, fileId).orElseThrow(ChatFileService::notFound);
        if (files.isReferenced(fileId)) throw error("COMPANION_UPLOAD_IN_USE", HttpStatus.CONFLICT);
        files.deleteOwned(userId, fileId);
    }

    /** The history marker a question with a file carries, so later turns know what it was. */
    public static String marker(String name, String note) {
        return "[Fájl: " + io.mrkuhne.mezo.feature.companion.llm.TurnImages.TurnDocument.safe(name)
                + (note == null || note.isBlank() ? "" : " — " + io.mrkuhne.mezo.feature.companion.llm.TurnImages.TurnDocument.safe(note.strip())) + "]";
    }

    /** Fills the transient history marker of every row that carried a file (one query, no bytes). */
    @Transactional(readOnly = true)
    public void markFiles(UUID userId, java.util.List<io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity> rows) {
        var ids = rows.stream().map(io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity::getFileId)
                .filter(java.util.Objects::nonNull).collect(java.util.stream.Collectors.toSet());
        if (ids.isEmpty()) return;
        var refs = files.findRefs(userId, ids).stream()
                .collect(java.util.stream.Collectors.toMap(ChatFileRepository.FileRef::getId, r -> r));
        for (var row : rows) {
            var ref = row.getFileId() == null ? null : refs.get(row.getFileId());
            if (ref != null) row.setFileMarker(marker(ref.getName(), ref.getFileNote()));
        }
    }

    static String cleanName(String raw) {
        String name = raw == null ? "" : raw.replace('\\', '/');
        name = name.substring(name.lastIndexOf('/') + 1).replaceAll("[\\p{Cntrl}]", "").strip();
        if (name.isEmpty()) name = "fájl";
        return name.length() > MAX_NAME ? name.substring(0, MAX_NAME) : name;
    }

    static String mimeOf(ChatFileReader.Kind kind) {
        return switch (kind) {
            case PDF -> "application/pdf";
            case DOCX -> "application/vnd.openxmlformats-officedocument.wordprocessingml.document";
            case XLSX -> "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
            case CSV -> "text/csv";
            case MD -> "text/markdown";
            case TXT -> "text/plain";
        };
    }

    private static SystemRuntimeErrorException error(String code) {
        return error(code, HttpStatus.BAD_REQUEST);
    }

    private static SystemRuntimeErrorException error(String code, HttpStatus status) {
        return new SystemRuntimeErrorException(SystemMessage.error(code).build(), status);
    }

    private static SystemRuntimeErrorException notFound() {
        return error("RESOURCE_NOT_FOUND", HttpStatus.NOT_FOUND);
    }
}
