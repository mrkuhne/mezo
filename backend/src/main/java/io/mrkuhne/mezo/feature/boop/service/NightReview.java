package io.mrkuhne.mezo.feature.boop.service;

import java.util.List;

/** Atlas's written evaluation of one night (mezo-r36n9.595); {@code tonight} is null when there is nothing to say. */
public record NightReview(String headline, List<String> paragraphs, String tonight, boolean aiWords) {

    public NightReview {
        paragraphs = List.copyOf(paragraphs);
    }
}
