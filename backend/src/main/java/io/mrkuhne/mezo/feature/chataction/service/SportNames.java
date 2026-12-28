package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.feature.train.service.SportKindNames;

/** The sport kinds a chat action may name, in the words of {@link SportKindNames}. */
final class SportNames {

    private SportNames() {
    }

    static String of(String wire) {
        return SportKindNames.of(wire);
    }

    /** A kind the model named, checked: a wrong one would be logged with a wrong estimate. */
    static String require(ActionPayload in) {
        String sport = in.requireText("sport").toLowerCase(java.util.Locale.ROOT);
        if (!SportKindNames.isKnown(sport)) {
            throw ChatActionErrors.field("sport");
        }
        return sport;
    }
}
