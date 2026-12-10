package io.mrkuhne.mezo.feature.character.service.szakertok;

import io.mrkuhne.mezo.feature.character.service.CharacterExpertCatalog;
import java.util.List;
import java.util.Map;

/**
 * The experts the owner sees on the Szakértők row and page (mezo-r36n9.362): all seven domain experts (owner decision
 * 2026-12-10). The Szkeptikus is a verdict role whose opinions are remarks about the other experts, so it stays out.
 */
public final class SzakertokCatalog {

    /** The shown expert keys, in the council's order. */
    public static final List<String> SHOWN = CharacterExpertCatalog.EXPERTS.stream()
            .map(CharacterExpertCatalog.Expert::key).toList();

    /** „az Edződ”, „a Szomnológusod” — how Boop names the expert to the owner (decision #5, one voice). */
    private static final Map<String, String> YOURS = Map.of(
            "edzo", "az Edződ",
            "szomnologus", "a Szomnológusod",
            "taplalkozo", "a Táplálkozód",
            "pszichologus", "a Pszichológusod",
            "doki", "a Dokid",
            "drill", "a Drilled",
            "antropologus", "az Antropológusod");

    private SzakertokCatalog() {}

    public static boolean shown(String expertKey) {
        return SHOWN.contains(expertKey);
    }

    /** The expert in possessive form with article, e.g. „az Edződ”; the plain key for an unknown expert. */
    public static String yours(String expertKey) {
        return YOURS.getOrDefault(expertKey, expertKey);
    }
}
