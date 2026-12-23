package io.mrkuhne.mezo.feature.companion.service;

import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/**
 * Atlas 4.2 (mezo-r36n9.485.13, switch {@code sensitivity-gate}): which sensitive areas the owner opened, and so which
 * memories may stand in front of the model. Code decides, before the prompt — a model told to be discreet is not.
 * {@code health} opens for every training, food, sleep and health question, so an injury, an allergy or a medicine is
 * always there when Atlas advises on those; {@code relationship} when he names a person, a relation or his feelings;
 * {@code special} only for the very subject he names.
 *
 * @param all      no gate: everything may come up (the switch is off, or the text is his own diary page)
 * @param subjects the special subjects he named ({@link Sensitivity#subjects})
 * @param stems    word starts of his questions, for a special memory whose subject the word lists do not know
 */
public record OpenAreas(boolean all, boolean health, boolean relationship, Set<String> subjects, Set<String> stems) {

    public static final OpenAreas ALL = new OpenAreas(true, true, true, Set.of(), Set.of());
    /** A message Atlas starts by itself: his health may shape its advice, his relations and beliefs never come up. */
    public static final OpenAreas PROACTIVE = new OpenAreas(false, true, false, Set.of(), Set.of());
    /** Nothing opened: what the stable part of the prompt may carry. */
    public static final OpenAreas NONE = new OpenAreas(false, false, false, Set.of(), Set.of());

    private static final int STEM = 5;

    /** Training, food, sleep, weight and health, by folded word starts ({@code $} = the whole word). */
    private static final List<String> BODY_STARTS = List.of("edz", "gyakorlat", "sulyz", "sulyom", "sulyt$", "testsuly", "fogy", "hiz",
            "futas", "futok$", "futni$", "futhat", "futni", "fussak$", "guggol", "fekvenyom", "felhuz", "izom", "izmok", "konditer", "kondi", "sport",
            "usz", "bicikl", "nyujt", "joga", "mozog", "mozgas", "kardio", "terhel", "bemeleg",
            "eszem$", "eszek$", "eszel$", "eszik$", "egyek$", "egyel$", "ehetek$", "ehetem$", "enni$", "ettem$", "etkez", "etel", "etrend", "kaja", "ebed",
            "vacsor", "reggeliz", "reggelire", "reggelit$", "uzsonn", "nasi", "ehes", "menu", "feherj", "kalori", "szenhidr", "diet", "foz",
            "recept", "iszom$", "igyak$", "ihatok$", "inni$", "ital$", "italt$", "italok", "kave", "cukor", "edesseg", "vitamin", "kreatin", "bevasarl",
            "alv", "alsz", "alud", "ebred", "pihen", "faj$", "fajt$", "fajdal", "beteg", "serul", "gyogy", "stressz", "pulzus",
            "farad", "faraszt", "regener", "egeszs", "orvos", "allergi", "gyomr", "terd", "vall$", "vallam", "derek", "hatam$", "kozerzet", "hangulat",
            "workout", "train", "gym$", "running$", "run$", "jog$", "jogging", "lift", "exercis", "squat", "muscle", "cardio", "yoga",
            "stretch", "weight", "eat$", "eating$", "ate$", "food", "meal", "snack", "hungry", "protein", "calor", "carb", "cook",
            "drink", "breakfast", "lunch", "dinner", "coffee", "diet", "recipe", "supplement", "sleep", "slept$", "rest$",
            "pain", "hurt", "sick", "injur", "health", "tired", "stress", "recover", "allerg", "stomach", "knee",
            "shoulder", "ache", "mood", "hrv$");

    /** Feelings, which are mostly about people. */
    private static final List<String> FEELING_STARTS = List.of("erzes", "erzelm", "szomoru", "boldog", "magany",
            "egyedul$", "lelki", "feeling", "emotion", "sad$", "lonely", "happy$", "unhappy");

    public OpenAreas {
        subjects = Set.copyOf(subjects);
        stems = Set.copyOf(stems);
    }

    /**
     * What {@code questions} (his own messages of this conversation, or a tool's query) open together; {@code people}
     * are the names of the people Atlas knows of.
     */
    public static OpenAreas of(Collection<String> questions, Collection<String> people) {
        boolean health = false;
        boolean relationship = false;
        Set<String> subjects = new LinkedHashSet<>();
        Set<String> stems = new LinkedHashSet<>();
        for (String question : questions) {
            List<String> words = Sensitivity.words(question);
            health |= Sensitivity.startsAny(words, BODY_STARTS) || Sensitivity.namesHealth(question);
            relationship |= Sensitivity.startsAny(words, FEELING_STARTS) || Sensitivity.namesRelationship(question)
                    || people.stream().anyMatch(name -> names(words, name));
            subjects.addAll(Sensitivity.subjects(question));
            words.stream().filter(word -> word.length() >= STEM).map(word -> word.substring(0, STEM))
                    .forEach(stems::add);
        }
        return new OpenAreas(false, health, relationship, subjects, stems);
    }

    public OpenAreas and(OpenAreas other) {
        if (all || other.all) {
            return ALL;
        }
        Set<String> bothSubjects = new LinkedHashSet<>(subjects);
        bothSubjects.addAll(other.subjects);
        Set<String> bothStems = new LinkedHashSet<>(stems);
        bothStems.addAll(other.stems);
        return new OpenAreas(false, health || other.health, relationship || other.relationship, bothSubjects, bothStems);
    }

    /** Whether a memory with this stored label (may be {@code null}) and text may stand in the prompt. */
    public boolean allows(String label, String text) {
        if (all) {
            return true;
        }
        return switch (Sensitivity.of(label, text)) {
            case "health" -> health;
            case "relationship" -> relationship;
            case "special" -> opensSpecial(text);
            default -> true;
        };
    }

    private boolean opensSpecial(String text) {
        Set<String> about = Sensitivity.subjects(text);
        if (!about.isEmpty()) {
            return subjects.containsAll(about);
        }
        return Sensitivity.words(text).stream().filter(word -> word.length() >= STEM)
                .anyMatch(word -> stems.contains(word.substring(0, STEM)));
    }

    /**
     * What of a longer text (a day's or a week's summary) may stand in the prompt: the sentences of a closed area are
     * left out. {@code null} when nothing is left, or when the stored label is stricter than any sentence shows — then
     * the code cannot tell which one it is about.
     */
    public String allowedPart(String label, String text) {
        if (all || allows(label, text)) {
            return text;
        }
        if (Sensitivity.known(label) && !label.equals(Sensitivity.floor(text))
                && Sensitivity.of(label, text).equals(label)) {
            return null;
        }
        String kept = String.join(" ", List.of(text.split("(?<=[.!?…])\\s+|\\n+")).stream()
                .filter(sentence -> allows(null, sentence)).toList()).strip();
        return kept.isEmpty() ? null : kept;
    }

    /** The name with or without a Hungarian ending; a name's every word counts by itself if it is long enough. */
    private static boolean names(List<String> words, String name) {
        return Sensitivity.words(name).stream().filter(part -> part.length() >= 3)
                .anyMatch(part -> words.stream().anyMatch(word -> word.equals(part)
                        || word.startsWith(part) && word.length() <= part.length() + 4
                        // „Kata” → „Katával”, folded „kataval”; „Anna” → „Annanal”
                        || part.length() >= 4 && word.startsWith(part.substring(0, part.length() - 1))
                                && word.length() > part.length() && word.length() <= part.length() + 4));
    }
}
