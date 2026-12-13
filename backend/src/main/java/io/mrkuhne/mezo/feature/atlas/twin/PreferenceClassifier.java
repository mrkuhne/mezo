package io.mrkuhne.mezo.feature.atlas.twin;

import java.util.List;
import java.util.Locale;

/**
 * The stored fact categories are only train | fuel | health | life, so "this fact is a preference" is derived here.
 * Rule (documented in contracts/twin.md): a stated fact whose text, lower-cased, contains one of the preference
 * markers below — what the owner likes, dislikes, prefers, avoids or is allergic to — is shown as a
 * {@code preference}; everything else stays a {@code stated_fact}. A pure text rule: it never calls a model and
 * never changes the stored fact.
 */
public final class PreferenceClassifier {

    private static final List<String> MARKERS = List.of(
        // hu
        "szeret", "kedvel", "imád", "utál", "preferál", "inkább", "kedvenc", "nem eszik", "nem iszik", "kerüli",
        "nem bírja", "allergi", "érzékeny", "kéri", "nem kér",
        // en
        "likes", "dislikes", "loves", "hates", "prefers", "favorite", "favourite", "avoids", "allergic",
        "does not eat", "doesn't eat", "doesn't like", "does not like", "can't stand");

    private PreferenceClassifier() {
    }

    public static boolean isPreference(String text) {
        if (text == null) {
            return false;
        }
        String lower = text.toLowerCase(Locale.ROOT);
        return MARKERS.stream().anyMatch(lower::contains);
    }
}
