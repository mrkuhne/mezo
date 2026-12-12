package io.mrkuhne.mezo.feature.chataction.service;

import java.util.Map;
import java.util.regex.Pattern;

/**
 * What an ingredient's name alone says about the EU-14 allergens, for foods without data of their own (an estimate on a
 * recipe card). Only plain Hungarian food words: no match means nothing is known, never that it is free of it.
 */
final class AllergenWords {

    private static final int FLAGS = Pattern.CASE_INSENSITIVE | Pattern.UNICODE_CASE | Pattern.UNICODE_CHARACTER_CLASS;
    /** Plant drinks, rice noodles, „gluténmentes": the word is there, the allergen is not. */
    private static final Map<String, Pattern> NOT = Map.of(
        "milk", word("(kókusz|mandula|zab|szója|rizs|növényi)\\s*(tej|ital|joghurt|krém|sajt)|vegán|tejmentes"),
        "gluten", word("gluténmentes|rizstészta|rizsliszt|kukoricaliszt|mandulaliszt|kukoricatortilla"),
        "eggs", word("tojásmentes|tojáspótló"));
    private static final Map<String, Pattern> WORDS = Map.ofEntries(
        Map.entry("milk", word("\\btej|\\bvaj\\b|sajt|joghurt|túró|kefir|mascarpone|mozzarella|parmezán|\\bfeta|skyr|ricotta|cheddar|gouda")),
        Map.entry("eggs", word("tojás|majonéz")),
        Map.entry("fish", word("\\bhal|lazac|tonhal|tőkehal|szardínia|szardella|makréla|pisztráng|\\bhekk|harcsa|ponty")),
        Map.entry("crustaceans", word("\\brák|garnéla|homár")),
        Map.entry("molluscs", word("kagyló|tintahal|polip")),
        Map.entry("peanuts", word("földimogyoró|mogyoróvaj")),
        Map.entry("nuts", word("mandula|\\bdió|kesu|pekán|pisztácia|makadám|\\bmogyoró(?!vaj)")),
        Map.entry("soybeans", word("szója|\\btofu|edamame|tempeh")),
        Map.entry("sesame", word("szezám|tahini")),
        Map.entry("gluten", word("búza|finomliszt|\\bliszt|kenyér|tészta|kuszkusz|bulgur|\\bárpa|\\brozs|zsemle|kifli|tortilla|spagetti|penne")),
        Map.entry("celery", word("zeller")),
        Map.entry("mustard", word("mustár")),
        Map.entry("lupin", word("csillagfürt")));

    private AllergenWords() {
    }

    private static Pattern word(String regex) {
        return Pattern.compile(regex, FLAGS);
    }

    static boolean says(String key, String name) {
        Pattern p = WORDS.get(key);
        return p != null && p.matcher(name).find() && !(NOT.containsKey(key) && NOT.get(key).matcher(name).find());
    }
}
