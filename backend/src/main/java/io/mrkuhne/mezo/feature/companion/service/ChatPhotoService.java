package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.common.image.ImageStore;
import io.mrkuhne.mezo.common.image.StoredImage;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.feature.companion.CompanionLlm.InlineImage;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.io.IOException;
import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

/**
 * Boop chat 1b (mezo-r36n9.313): the photos the user sends with a chat question. They live in the shared
 * owner-scoped {@link ImageStore} (like meal photos); a message keeps their ids. Upload checks the
 * conversation is the caller's; every read is owner-scoped, a foreign id behaves like a missing one.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class ChatPhotoService {

    /** At most this many photos ride one question (the contract's maxItems). */
    public static final int MAX_PER_MESSAGE = 4;

    private final ImageStore images;
    private final io.mrkuhne.mezo.feature.companion.repository.ChatPhotoUploadRepository uploads;
    private final ConversationService conversations;

    @Transactional
    public UUID upload(UUID userId, UUID conversationId, MultipartFile photo) {
        conversations.getOwned(userId, conversationId);
        // Reject oversize on the declared size BEFORE the body is read into memory.
        if (photo == null || photo.isEmpty() || photo.getSize() > ImageStore.MAX_BYTES) {
            throw invalid();
        }
        byte[] bytes;
        try {
            bytes = photo.getBytes();
        } catch (IOException e) {
            throw invalid();
        }
        UUID id = images.put(userId, bytes, photo.getContentType()).id();
        uploads.save(new io.mrkuhne.mezo.feature.companion.entity.ChatPhotoUploadEntity(id, userId)); // mezo-r36n9.329
        return id;
    }

    /** mezo-r36n9.329: an abandoned chat upload (no question carried it) is deleted on request. */
    @Transactional
    public void deleteUnsent(UUID userId, UUID photoId) {
        if (!uploads.existsByImageIdAndCreatedBy(photoId, userId)) throw notFound();
        if (uploads.isReferenced(userId, photoId)) {
            throw new SystemRuntimeErrorException(
                SystemMessage.error("COMPANION_UPLOAD_IN_USE").build(), HttpStatus.CONFLICT);
        }
        images.deleteAll(userId, List.of(photoId));
        uploads.deleteById(photoId);
    }

    @Transactional(readOnly = true)
    public StoredImage get(UUID userId, UUID photoId) {
        return images.get(userId, photoId).orElseThrow(ChatPhotoService::notFound);
    }

    /**
     * The ids a question may carry: de-duplicated, at most {@link #MAX_PER_MESSAGE}, each one the caller's.
     * Null or empty → an empty list (a plain text question).
     */
    @Transactional(readOnly = true)
    public List<UUID> validate(UUID userId, Collection<UUID> photoIds) {
        if (photoIds == null || photoIds.isEmpty()) {
            return List.of();
        }
        List<UUID> ids = new ArrayList<>(new LinkedHashSet<>(photoIds));
        if (ids.size() > MAX_PER_MESSAGE) {
            throw new SystemRuntimeErrorException(
                SystemMessage.error("COMPANION_TOO_MANY_PHOTOS").build(), HttpStatus.BAD_REQUEST);
        }
        for (UUID id : ids) {
            // mezo-r36n9.329: only a photo uploaded through the chat may ride a question (never a meal photo)
            if (!uploads.existsByImageIdAndCreatedBy(id, userId) || images.get(userId, id).isEmpty()) {
                throw notFound();
            }
        }
        return ids;
    }

    /** The bytes for the model, in the order sent; a photo deleted meanwhile is skipped. */
    @Transactional(readOnly = true)
    public List<InlineImage> load(UUID userId, List<UUID> photoIds) {
        if (photoIds == null || photoIds.isEmpty()) {
            return List.of();
        }
        List<InlineImage> out = new ArrayList<>();
        for (UUID id : photoIds) {
            images.get(userId, id).ifPresent(img -> out.add(new InlineImage(img.bytes(), img.contentType())));
        }
        return out;
    }

    /** Deletes only the chat-uploaded ones among {@code photoIds} (mezo-r36n9.329). */
    @Transactional
    public void deleteAll(UUID userId, Collection<UUID> photoIds) {
        if (photoIds == null || photoIds.isEmpty()) return;
        List<UUID> tagged = uploads.findTagged(userId, photoIds);
        images.deleteAll(userId, tagged);
        uploads.deleteAllById(tagged);
    }

    /**
     * A history row's text for the model: a question that carried photos gets a short marker with their note,
     * so a later turn can refer to "the photo from before" without the bytes being sent again.
     */
    public static String withPhotoNote(io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity row, String text) {
        if (row.getFileMarker() != null) {
            text = row.getFileMarker() + " " + text; // mezo-r36n9.314
        }
        if (row.getPhotoIds().isEmpty()) {
            return text;
        }
        String note = row.getPhotoNote();
        String marker = note == null || note.isBlank()
            ? "[" + row.getPhotoIds().size() + " kép a kérdés mellett]"
            : "[Kép a kérdés mellett: " + note.strip() + "]";
        return marker + " " + text;
    }

    private static SystemRuntimeErrorException invalid() {
        return new SystemRuntimeErrorException(
            SystemMessage.error("COMPANION_PHOTO_INVALID").build(), HttpStatus.BAD_REQUEST);
    }

    private static SystemRuntimeErrorException notFound() {
        return new SystemRuntimeErrorException(
            SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND);
    }
}
