package io.mrkuhne.mezo.feature.companion.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.util.UUID;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * mezo-r36n9.329: marks a {@code stored_image} as uploaded through the chat. Only these may ride a question and only
 * these go with a deleted conversation — a meal or recipe photo never does.
 */
@Getter
@Setter
@NoArgsConstructor
@Entity
@Table(name = "chat_photo_upload")
public class ChatPhotoUploadEntity {

    @Id
    @Column(name = "image_id", columnDefinition = "uuid")
    private UUID imageId;

    @Column(name = "created_by", nullable = false, updatable = false)
    private UUID createdBy;

    public ChatPhotoUploadEntity(UUID imageId, UUID createdBy) {
        this.imageId = imageId;
        this.createdBy = createdBy;
    }
}
