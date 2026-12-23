package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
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

    private static final Set<String> OWN_OBSERVATION =
            Set.of(KnowledgeFactEntity.SOURCE_PATTERN, KnowledgeFactEntity.SOURCE_WEEKLY_REVIEW);
    /** What a prompt line starts with before its text: indent, bullet or number, tag, date. */
    private static final java.util.regex.Pattern LINE_HEAD = java.util.regex.Pattern.compile(
            "\\s*(?:- |\\d+: )?(?:\\[[^\\]\\n]*] )?(?:\\d{4}-\\d{2}-\\d{2}: )?");

    /** Training, food, sleep, weight and health, by folded word starts ({@code $} = the whole word). */
    private static final List<String> BODY_STARTS = List.of("edz", "eddz", "gyakorlat", "sulyz", "sulyom", "sulyt$", "testsuly", "fogy", "hiz",
            "futas", "futok$", "futni$", "futhat", "futni", "futott", "fuss", "setal", "turaz", "emeljek$", "emelni$", "emelek$", "bicepsz", "tricepsz", "mellez", "guggol", "fekvenyom", "felhuz", "izom", "izmok", "konditer", "kondi", "sport",
            "usz", "bicikl", "nyujt", "joga", "mozog", "mozgas", "kardio", "terhel", "bemeleg",
            "eszem$", "eszek$", "eszel$", "eszik$", "eszunk$", "egyek$", "egyem$", "egyel$", "egyunk$", "ehetek$", "ehetem$", "enni$", "ettem$", "etkez", "etel", "etrend", "kaja", "ebed",
            "vacsor", "reggeliz", "reggelire", "reggelit$", "uzsonn", "nasi", "ehes", "menu", "feherj", "kalori", "szenhidr", "diet", "foz",
            "recept", "iszom$", "igyak$", "igyam$", "igyunk$", "iszok$", "ihatok$", "inni$", "ital$", "italt$", "italok", "kave", "cukor", "edesseg", "vitamin", "kreatin", "bevasarl",
            "alv", "alsz", "alud", "lefek", "fekud", "feksz", "ebred", "pihen", "faj$", "fajt$", "fajdal", "beteg", "serul", "gyogy", "stressz", "pulzus",
            "farad", "faraszt", "regener", "egeszs", "orvos", "allergi", "gyomr", "terd", "vall$", "vallam", "derek", "hatam$", "kozerzet", "hangulat",
            "turan$", "turara$", "tura$", "futovers", "maraton", "ugrokotel", "ugralo", "lepcsoz", "hike", "hiking", "race$",
            "marathon", "rope$", "stair", "warmup", "szedul", "hanying", "kohog", "lazas", "felsotest", "alsotest", "workout", "bench", "upper", "body$", "dizz", "nause", "fever", "cough", "train", "gym$", "running$", "run$", "jog$", "jogging", "lift", "exercis", "squat", "muscle", "cardio", "yoga",
            "stretch", "weight", "eat$", "eating$", "ate$", "food", "meal", "snack", "hungry", "protein", "calor", "carb", "cook",
            "drink", "breakfast", "lunch", "dinner", "coffee", "diet", "recipe", "supplement", "sleep", "slept$", "rest$",
            "pain", "hurt", "sick", "injur", "health", "tired", "stress", "recover", "allerg", "stomach", "knee",
            "shoulder", "ache", "mood", "hrv$");

    /** Feelings, which are mostly about people. */
    private static final List<String> FEELING_STARTS = List.of("erzes", "erzelm", "maganelet", "szomoru", "boldog", "magany",
            "egyedul$", "lelki", "feeling", "emotion", "sad$", "lonely", "happy$", "unhappy");

    private static final List<String> BODY_PHRASES = List.of("warm up", "work out");
    private static final List<String> FEELING_PHRASES = List.of("private life", "personal life", "love life",
            "home is hard", "hard at home", "nehez otthon", "otthon nehez", "otthoni gondok");

    public OpenAreas {
        subjects = Set.copyOf(subjects);
        stems = Set.copyOf(stems);
    }

    /**
     * What {@code questions} (his own messages of this conversation, or a tool's query) open together; {@code person}:
     * one of the people Atlas knows of is named in them.
     */
    public static OpenAreas of(Collection<String> questions, boolean person) {
        boolean health = false;
        boolean relationship = person;
        Set<String> subjects = new LinkedHashSet<>();
        Set<String> stems = new LinkedHashSet<>();
        for (String question : questions) {
            List<String> words = Sensitivity.words(question);
            health |= Sensitivity.startsAny(words, BODY_STARTS) || Sensitivity.hasPhrase(words, BODY_PHRASES)
                    || Sensitivity.namesHealth(question);
            relationship |= Sensitivity.startsAny(words, FEELING_STARTS)
                    || Sensitivity.hasPhrase(words, FEELING_PHRASES) || Sensitivity.namesRelationship(question);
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
            // „A testvére Győrben lakik” tells nothing about how they stand: it is no secret
            case "relationship" -> relationship || Sensitivity.plainKin(text);
            case "special" -> opensSpecial(text);
            default -> true;
        };
    }

    /**
     * The same for one of Atlas's own observations: what it measured about his sleep, heart rate or load is no secret,
     * nor is that he is in a better mood after a family lunch; a quarrel or a belief is one whoever wrote it.
     */
    public boolean allowsObservation(String label, String text) {
        String verdict = Sensitivity.of(label, text);
        return Sensitivity.HEALTH.equals(verdict)
                || Sensitivity.RELATIONSHIP.equals(verdict) && Sensitivity.calmKin(text) || allows(label, text);
    }

    /** The same by where a fact comes from: a pattern or a weekly review is Atlas's own observation. */
    public boolean allows(String label, String source, String text) {
        return source != null && OWN_OBSERVATION.contains(source) ? allowsObservation(label, text) : allows(label, text);
    }

    public boolean allows(KnowledgeFactEntity fact) {
        return all || allows(fact.getSensitivity(), fact.getSource(), fact.getFactText());
    }

    /**
     * A whole block without what a closed area holds, line by line: of a line only the sentences about it are left out,
     * its bullet, number and date stay. The words alone decide — a block carries no labels.
     */
    public String allowedLines(String block) {
        if (all || block == null || block.isEmpty()) {
            return block;
        }
        StringBuilder kept = new StringBuilder();
        for (String line : block.split("(?<=\n)")) {
            if (allows(null, line)) {
                kept.append(line);
                continue;
            }
            java.util.regex.Matcher head = LINE_HEAD.matcher(line);
            String prefix = head.lookingAt() ? head.group() : "";
            String rest = allowedPart(null, line.substring(prefix.length()).strip());
            if (rest != null && allows(null, prefix)) {
                kept.append(prefix).append(rest).append(line.endsWith("\n") ? "\n" : "");
            }
        }
        return kept.toString();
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
}
