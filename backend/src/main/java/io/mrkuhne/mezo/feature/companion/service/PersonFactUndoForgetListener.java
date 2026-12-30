package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.people.service.PersonFactUndoneByOwnerEvent;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Component;

/**
 * mezo-r36n9.485.24: the undo on the person's page forgets where the fact came from ({@link
 * ForgetService#forgetUndonePersonFact}, switch {@code forget-complete}). Synchronous, in the undo's own transaction: the
 * fact and its source message go together or not at all.
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class PersonFactUndoForgetListener {

    private final ForgetService forgetService;

    @EventListener
    public void onUndone(PersonFactUndoneByOwnerEvent event) {
        forgetService.forgetUndonePersonFact(event.userId(), event.factId());
    }
}
