package io.mrkuhne.mezo.feature.journal.service;

import java.util.Map;

/** The Hungarian names of the life areas a gratitude entry can carry. */
public final class LifeAreaWords {

    private static final Map<String, String> WORDS = Map.ofEntries(
        Map.entry("mindfulness", "jelenlét"),
        Map.entry("mindset", "szemlélet"),
        Map.entry("cooking", "főzés"),
        Map.entry("financial", "pénzügyek"),
        Map.entry("productivity", "produktivitás"),
        Map.entry("learning", "tanulás"),
        Map.entry("connection", "kapcsolatok"),
        Map.entry("recovery", "regeneráció"));

    private LifeAreaWords() {
    }

    /** Null for no area or an unknown one. */
    public static String of(String lifeArea) {
        return lifeArea == null ? null : WORDS.get(lifeArea);
    }
}
