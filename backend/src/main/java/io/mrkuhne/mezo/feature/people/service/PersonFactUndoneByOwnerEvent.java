package io.mrkuhne.mezo.feature.people.service;

import java.util.UUID;

/**
 * mezo-r36n9.485.24: the owner undid a person fact on the person's page. Published inside the undo's transaction and
 * handled there by the companion, which forgets the message the fact came from (people never imports companion).
 */
public record PersonFactUndoneByOwnerEvent(UUID userId, UUID factId) {
}
