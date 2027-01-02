package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import io.mrkuhne.mezo.feature.companion.memory.config.MemoryPlatformProperties;
import io.mrkuhne.mezo.feature.companion.repository.ForgetPropagationQuery;
import io.mrkuhne.mezo.feature.companion.repository.ForgetPropagationQuery.Turn;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import io.mrkuhne.mezo.feature.people.repository.MentionRepository;
import io.mrkuhne.mezo.feature.people.repository.PersonFactRepository;
import io.mrkuhne.mezo.feature.people.service.MentionDetectionService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Collection;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.regex.Pattern;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * mezo-r36n9.485.24 ({@code forget-complete}): the earlier chat turns that restate something forgotten. A fact names only
 * the message it was LEARNED from; an answer that repeated it, or a message that merely reinforced it, has no link to
 * it — so the turns are read. Each message and answer is cut into sentences and clauses: a whole answer is about many
 * things, and one sentence of it would never come near the forgotten text's vector.
 *
 * <p>A piece counts when it contains the forgotten text word for word or is close to it ({@link #restates}) — unless
 * something he still wants known (a current fact, a living detail about a person the turn names, an open proposal) is at
 * least as close to it: then it is that one's sentence. A forgotten detail about a person is stored without the name, so
 * it counts only in a turn that names that person. Reads only; throws when the embedding provider is down (the
 * propagation job is retried).
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class RestatingTurns {

    /** Turns read per forget, the closest first. */
    static final int MAX_TURNS = 500;
    /**
     * Cosine from which a piece restates the forgotten text, measured on real vectors of invented turns
     * (AtlasRestatingTurnsTest). Lower than the relearn veto on purpose: that one silently drops what he says NOW, this
     * one takes an old turn out of the memory search, and a rewording left behind brings the forgotten thing back.
     */
    public static final double SIMILARITY = 0.70;
    private static final int MIN_WORDS = 2;
    private static final Set<String> DENIAL = Set.of("nem", "sem", "ne", "se", "sosem", "soha");

    /** A clause ends at a comma, semicolon, colon or dash that is followed by a space („2,5 liter” is one number). */
    private static final Pattern CLAUSE = Pattern.compile("[,;:]\\s+|\\s+[–—-]\\s+");
    private static final Pattern MARKUP = Pattern.compile("[*_#`>|]+");
    private static final Pattern NOT_WORD = Pattern.compile("[^\\p{L}\\p{N}]+");

    private final ForgetPropagationQuery query;
    private final EmbeddingPort embeddingPort;
    private final KnowledgeFactRepository facts;
    private final LearnedFactRepository proposals;
    private final PersonFactRepository personFacts;
    private final MentionRepository mentions;
    private final ObjectProvider<MentionDetectionService> mentionDetection;
    private final OwnerToday ownerToday;
    private final MemoryPlatformProperties platform;
    private final AtlasMemoryProperties atlas;
    private final LlmCallContextHolder llmCallContextHolder;

    /**
     * The user messages whose turn restates a forgotten text of {@code vetoIds}, and the days whose summary quotes one of
     * them: a day's summary knows a chat turn only through the people mentions found in it.
     */
    public record Found(List<UUID> userMessageIds, Set<LocalDate> days) {
        static final Found NONE = new Found(List.of(), Set.of());
    }

    /** Something he still wants known; {@code person} null = about himself. */
    private record Living(String text, UUID person) {
    }

    /** @param before the moment of the forget: what he says later is no earlier turn */
    public Found find(UUID userId, Collection<UUID> vetoIds, Instant before) {
        List<String> forgotten = query.vetoKeys(userId, vetoIds);
        if (!atlas.forgetCompleteActive() || forgotten.isEmpty()) {
            return Found.NONE;
        }
        List<Turn> turns = query.visibleTurnsClosestTo(userId, vetoIds, platform.servingEmbeddingVersion(), before,
                MAX_TURNS);
        if (turns.size() == MAX_TURNS) {
            log.info("Forget sweep of user {} read the {} closest turns only", userId, MAX_TURNS);
        }
        List<PersonFactEntity> details = personFacts.findByCreatedByAndDeletedFalse(userId);
        Map<String, Set<UUID>> about = new HashMap<>(); // the forgotten texts that are a taken-back detail of someone
        details.stream().filter(f -> !f.isActive()).forEach(f -> {
            String key = MemoryForgetVetoEntity.factTextVetoKey(f.getFactText());
            if (forgotten.contains(key)) {
                about.computeIfAbsent(key, k -> new HashSet<>()).add(f.getPersonId());
            }
        });
        MentionDetectionService names = details.isEmpty() ? null : mentionDetection.getIfAvailable();
        Function<String, Set<UUID>> matcher = names == null ? text -> Set.of() : names.personMatcher(userId);

        Map<UUID, List<String>> pieces = new HashMap<>();
        Map<UUID, Set<UUID>> named = new HashMap<>();
        for (Turn turn : turns) {
            named.put(turn.messageId(), matcher.apply(turn.said() + "\n" + turn.answered()));
            Set<String> own = new LinkedHashSet<>(pieces(turn.said()));
            own.addAll(pieces(turn.answered()));
            pieces.put(turn.messageId(), List.copyOf(own));
        }
        Map<String, float[]> vectors = embed(forgotten, pieces.values().stream().flatMap(List::stream).toList());
        Map<UUID, Map<String, Double>> close = new LinkedHashMap<>(); // turn -> its pieces that say a forgotten text
        for (Turn turn : turns) {
            Set<UUID> who = named.get(turn.messageId());
            List<String> asked = forgotten.stream()
                    .filter(f -> !about.containsKey(f) || about.get(f).stream().anyMatch(who::contains)).toList();
            // a forgotten text of several sentences lies in no single piece: the whole message or answer is looked at
            asked.stream().filter(f -> contains(turn.said(), f) || contains(turn.answered(), f))
                    .filter(f -> pieces.get(turn.messageId()).stream().noneMatch(piece -> contains(piece, f)))
                    .forEach(f -> close.computeIfAbsent(turn.messageId(), id -> new HashMap<>()).put(f, 1.0));
            for (String piece : pieces.get(turn.messageId())) {
                double best = asked.stream().mapToDouble(f -> score(f, piece, vectors)).max().orElse(-1);
                if (best >= 0) {
                    close.computeIfAbsent(turn.messageId(), id -> new HashMap<>()).put(piece, best);
                }
            }
        }
        List<UUID> hits = close.isEmpty() ? List.of() : notLiving(userId, forgotten, details, named, close, vectors);
        if (hits.isEmpty()) {
            return Found.NONE;
        }
        log.info("Forget sweep of user {}: {} of {} earlier turn(s) restate it", userId, hits.size(), turns.size());
        Set<LocalDate> days = new LinkedHashSet<>();
        mentions.findByCreatedByAndSourceRefKindAndSourceRefIdInAndDeletedFalse(userId, ChatMentionListener.SOURCE_REF_KIND,
                hits).forEach(m -> days.add(m.getTs().atZone(ownerToday.zone()).toLocalDate()));
        return new Found(hits, days);
    }

    /** How much {@code piece} says {@code forgotten}: 1 word for word, its cosine when close enough, else -1. */
    private double score(String forgotten, String piece, Map<String, float[]> vectors) {
        if (contains(piece, forgotten)) {
            return 1;
        }
        double cosine = FactNeighbourLookup.dot(vectors.get(piece), vectors.get(forgotten));
        return restates(forgotten, piece, cosine, atlas.forgetVetoSimilarity()) ? cosine : -1;
    }

    /** The turns of {@code close} with a piece that nothing he still wants known says as well. */
    private List<UUID> notLiving(UUID userId, List<String> forgotten, List<PersonFactEntity> details,
                                 Map<UUID, Set<UUID>> named, Map<UUID, Map<String, Double>> close,
                                 Map<String, float[]> vectors) {
        LocalDate today = ownerToday.today();
        List<Living> living = new ArrayList<>();
        facts.findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(userId).stream()
                .filter(KnowledgeFactEntity::isIncludeInPrompt).filter(f -> CurrentFactRule.isCurrent(f, today))
                .forEach(f -> living.add(new Living(MemoryForgetVetoEntity.factTextVetoKey(f.getFactText()), null)));
        details.stream().filter(PersonFactEntity::isActive).forEach(f ->
                living.add(new Living(MemoryForgetVetoEntity.factTextVetoKey(f.getFactText()), f.getPersonId())));
        List<String> open = proposals.findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(userId)
                .stream().map(p -> MemoryForgetVetoEntity.factTextVetoKey(p.getCandidateText())).distinct().toList();
        Map<String, float[]> livingVectors = embed(living.stream().map(Living::text).toList(), open);
        livingVectors.putAll(vectors);
        // an open proposal that itself says the forgotten thing protects nothing
        open.stream().filter(p -> forgotten.stream().allMatch(f -> score(f, p, livingVectors) < 0))
                .forEach(p -> living.add(new Living(p, null)));
        List<UUID> hits = new ArrayList<>();
        close.forEach((turn, said) -> {
            List<String> wanted = living.stream().filter(l -> l.person() == null || named.get(turn).contains(l.person()))
                    .map(Living::text).toList();
            if (said.entrySet().stream().anyMatch(e -> wanted.stream()
                    .noneMatch(w -> saysAsWell(w, e.getKey(), e.getValue(), forgotten, livingVectors)))) {
                hits.add(turn);
            }
        });
        return hits;
    }

    /**
     * Whether {@code wanted} is said by {@code piece} at least as well as the forgotten text. A piece that holds the
     * forgotten text word for word is the wanted one's only when it holds that too, and that one includes the other
     * („reggelente futsz” / „reggelente futsz 5 km-t”).
     */
    private boolean saysAsWell(String wanted, String piece, double similarity, List<String> forgotten,
                               Map<String, float[]> vectors) {
        if (similarity < 1) {
            return FactNeighbourLookup.dot(vectors.get(piece), vectors.get(wanted)) >= similarity;
        }
        return contains(piece, wanted) && forgotten.stream().filter(f -> contains(piece, f))
                .allMatch(f -> contains(wanted, f));
    }

    /**
     * Whether {@code piece} at {@code cosine} says the {@code forgotten} text again. Under the relearn veto a piece whose
     * numbers or negation differ is another statement („napi 3 kávé” / „napi 2 kávé”); its opposite is one at any value.
     */
    public static boolean restates(String forgotten, String piece, double cosine, double veto) {
        return cosine >= veto && !FactNeighbourLookup.negationDiffers(forgotten, piece)
                || cosine >= SIMILARITY && !FactNeighbourLookup.saidDiffers(forgotten, piece);
    }

    private Map<String, float[]> embed(List<String> first, List<String> rest) {
        Set<String> distinct = new LinkedHashSet<>(first);
        distinct.addAll(rest);
        List<String> texts = List.copyOf(distinct);
        Map<String, float[]> out = new HashMap<>();
        for (int from = 0; from < texts.size(); from += FactNeighbourLookup.EMBED_CHUNK) {
            List<String> batch = texts.subList(from, Math.min(from + FactNeighbourLookup.EMBED_CHUNK, texts.size()));
            List<float[]> vectors = llmCallContextHolder.runWith(
                    LlmCallContext.of(AiFeature.MEMORY_EMBEDDING, "forget_check"),
                    () -> embeddingPort.embedDocuments(batch));
            for (int i = 0; i < batch.size(); i++) {
                out.put(batch.get(i), vectors.get(i));
            }
        }
        return out;
    }

    /** The sentences of {@code text} and, where a sentence has several, its clauses; each as a veto key is written. */
    public static List<String> pieces(String text) {
        Set<String> out = new LinkedHashSet<>();
        for (String line : text == null ? new String[0] : text.split("\\R")) {
            for (String sentence : RememberIntent.sentencesOf(MARKUP.matcher(line).replaceAll(" "))) {
                add(out, sentence);
                for (String clause : CLAUSE.split(sentence)) {
                    add(out, clause);
                }
            }
        }
        return List.copyOf(out);
    }

    private static void add(Set<String> out, String piece) {
        String key = MemoryForgetVetoEntity.factTextVetoKey(piece.strip().replaceAll("[.!?…]+$", ""));
        if (words(key).split(" ").length >= MIN_WORDS) {
            out.add(key);
        }
    }

    /**
     * Whether {@code text} holds the forgotten text's words in a row (a one-word one is never matched this way), not
     * denied right before them („nem szereted a sajtot”).
     */
    static boolean contains(String text, String forgotten) {
        String needle = " " + words(forgotten) + " ";
        if (!needle.strip().contains(" ")) {
            return false;
        }
        String in = " " + words(text) + " ";
        for (int at = in.indexOf(needle); at >= 0; at = in.indexOf(needle, at + 1)) {
            String before = in.substring(0, at).strip();
            if (!DENIAL.contains(before.substring(before.lastIndexOf(' ') + 1))) {
                return true;
            }
        }
        return false;
    }

    private static String words(String text) {
        return text == null ? "" : NOT_WORD.matcher(MemoryForgetVetoEntity.normalizeFactText(text)).replaceAll(" ").strip();
    }
}
