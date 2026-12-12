package io.mrkuhne.mezo.feature.atlas.vision.service;

/** The owner-visible text in his language: {@code hu} or {@code en}. */
final class Texts {

    private Texts() {
    }

    static String pick(String language, String hu, String en) {
        return "en".equals(language) ? en : hu;
    }
}
