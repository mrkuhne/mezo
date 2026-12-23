package io.mrkuhne.mezo.feature.character.service;

import io.mrkuhne.mezo.feature.companion.service.Sensitivity;
import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.character.config.CharacterProperties;
import io.mrkuhne.mezo.feature.character.config.CharacterCouncilProperties;
import io.mrkuhne.mezo.feature.character.entity.CharacterClaimEntity;
import io.mrkuhne.mezo.feature.character.entity.CharacterDimensionEntity;
import io.mrkuhne.mezo.feature.character.repository.CharacterClaimRepository;
import io.mrkuhne.mezo.feature.character.repository.CharacterDimensionRepository;
import io.mrkuhne.mezo.feature.companion.CharacterPromptSource;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.IntStream;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * Renders the [Karakter] dossier block for the companion system prompt (Karakter spec §8,
 * mezo-1gim.8): CORE dimensions in catalog order, then the META self-audit dimension, then
 * CHAPTER dimensions by createdAt, each as an optional one-line portrait digest (first sentence, flattened and
 * capped 160 chars, only once the dimension's maturity clears {@code portraitMinMaturity} — the
 * full prose stays a UI concern) followed by its qualifying ACTIVE claims, each flattened to one
 * line and capped so model-authored text can never forge an extra bullet or a fake dimension
 * header inside the block, human confidence words only (never the raw decimal — the
 * Minták/PortraitWriter precedent), ranked by {@code confidence × exp(-ageDays/τ)} so a fresher
 * weaker claim can still lead (mirrors {@code MemoryRecallService}'s similarity × recency decay).
 * A dimension with neither a qualifying digest nor a qualifying claim is omitted entirely; the
 * whole block is capped at {@code maxTotalChars} by dropping any dimension block that would blow
 * the budget WHOLE (never mid-line) — an oversized dimension is skipped, not fatal to the ones
 * after it, so the result never needs a truncation marker and never loses the whole dossier over
 * one crowded dimension.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.CHARACTER_SWITCH, FeaturesConfiguration.COMPANION_SWITCH},
        havingValue = "true")
public class CharacterPromptAssembler implements CharacterPromptSource {

    /** Same "\n\n[Blokk] (magyarázat):\n" shape as the facts/[Emlékek]/[Összefüggések] headers —
     *  the parenthetical also supplies the facts-vs-claims + ÉRZÉKENY tone rule (spec §3, §8)
     *  that would otherwise never reach the chat prompt itself. */
    private static final String HEADER = "\n\n[Karakter — amit eddig megtudtam {{NÉV}} személyéről] (értelmezések,"
            + " nem tények; az ÉRZÉKENY jelöléssel ellátott állításokat tükörként vagy kérdésként"
            + " hozd fel, sosem ítélkezve; az önvizsgálat sorai a saját találati arányomról szólnak —"
            + " ezekhez tartsd magad, ne ígérj magabiztosabban, mint amit igazolnak):\n";
    private static final String OPENED_HEADER = "\n\n[Karakter — a kérdés területéhez; értelmezések, nem tények]\n";
    private static final String CORE_KIND = "CORE";
    private static final String ACTIVE_STATUS = "ACTIVE";
    private static final int PORTRAIT_DIGEST_MAX_CHARS = 160;
    /** Per-claim flatten cap — generous for a one-sentence observation, small enough that one
     *  runaway claim can't eat the dimension's whole share of {@code maxTotalChars}. */
    private static final int CLAIM_TEXT_MAX_CHARS = 300;

    /** Recency half-life for the confidence x recency ranking (mirrors
     *  {@code CompanionProperties.Recall#decayDays}'s shape) — not spec-tunable, so a plain
     *  constant rather than another *Properties knob. */
    private static final int RECENCY_DECAY_DAYS = 60;

    private static final Map<String, Integer> CORE_ORDER = IntStream.range(0, CharacterCoreCatalog.CORE.size())
            .boxed()
            .collect(Collectors.toMap(i -> CharacterCoreCatalog.CORE.get(i).key(), i -> i));

    private final CharacterDimensionRepository dimensionRepository;
    private final CharacterClaimRepository claimRepository;
    private final CharacterProperties properties;
    private final CharacterCouncilProperties councilProperties;
    private final PromptPersona promptPersona;
    private final io.mrkuhne.mezo.feature.character.repository.CharacterReplyRepository replies;

    @Override
    public String render(UUID userId) {
        return render(userId, OpenAreas.ALL);
    }

    @Override
    public String render(UUID userId, OpenAreas areas) {
        List<CharacterDimensionEntity> dimensions = orderedDimensions(userId);

        CharacterProperties.Prompt config = properties.prompt();
        Instant now = Instant.now();
        List<String> blocks = new ArrayList<>();
        for (CharacterDimensionEntity dimension : dimensions) {
            String block = renderDimensionBlock(userId, dimension, config, now, areas);
            if (block != null) {
                blocks.add(block);
            }
        }

        String header = promptPersona.render(userId, HEADER);
        StringBuilder result = new StringBuilder(header);
        for (String block : blocks) {
            if (result.length() + block.length() > config.maxTotalChars()) {
                // One oversized dimension must never suppress the ones after it — skip just this
                // block WHOLE (never mid-line) and keep scanning (I3, mezo-1gim.8 final review).
                continue;
            }
            result.append(block);
        }
        for (var reply : replies.findTop5ByCreatedByOrderByCreatedAtDesc(userId)) {
            if (!areas.allows(null, reply.getSourceText() + "\n" + reply.getText())) {
                continue;
            }
            String line = replyLine(reply);
            if (result.length() + line.length() <= config.maxTotalChars()) result.append(line);
        }
        return result.length() == header.length() ? "" : result.toString();
    }

    @Override
    public List<Claim> claims(UUID userId) {
        return claims(userId, OpenAreas.ALL);
    }

    @Override
    public List<Claim> claims(UUID userId, OpenAreas areas) {
        CharacterProperties.Prompt config = properties.prompt();
        Instant now = Instant.now();
        LocalDate today = now.atZone(ZoneId.of(councilProperties.zone())).toLocalDate();
        List<Claim> out = new ArrayList<>();
        // the same budget walk as render(): a dimension block render() skips is not offered either
        int length = promptPersona.render(userId, HEADER).length();
        for (CharacterDimensionEntity dimension : orderedDimensions(userId)) {
            String block = renderDimensionBlock(userId, dimension, config, now, areas);
            if (block == null || length + block.length() > config.maxTotalChars()) {
                continue;
            }
            length += block.length();
            // the self-audit is not an expert's view of him; sensitive claims are never quoted back verbatim
            if (CharacterCoreCatalog.KIND_META.equals(dimension.getKind())) {
                continue;
            }
            var active = claimRepository.findByCreatedByAndDimensionIdAndStatusOrderByConfidenceDesc(
                    userId, dimension.getId(), ACTIVE_STATUS).stream().filter(claim -> allows(areas, claim)).toList();
            String expert = expertName(dimension);
            for (CharacterClaimEntity claim : qualifyingClaims(active, config, now, today)) {
                if (!Boolean.TRUE.equals(claim.getSensitive())) {
                    out.add(new Claim(claim.getId(), expert, oneLine(claim.getText(), CLAIM_TEXT_MAX_CHARS)));
                }
            }
        }
        return out;
    }

    @Override
    public String renderOpened(UUID userId, OpenAreas always, OpenAreas areas) {
        if (always.all()) {
            return "";
        }
        CharacterProperties.Prompt config = properties.prompt();
        Instant now = Instant.now();
        LocalDate today = now.atZone(ZoneId.of(councilProperties.zone())).toLocalDate();
        StringBuilder result = new StringBuilder(OPENED_HEADER);
        for (CharacterDimensionEntity dimension : orderedDimensions(userId)) {
            var opened = claimRepository.findByCreatedByAndDimensionIdAndStatusOrderByConfidenceDesc(
                            userId, dimension.getId(), ACTIVE_STATUS).stream()
                    .filter(claim -> !allows(always, claim) && allows(areas, claim)).toList();
            for (CharacterClaimEntity claim : qualifyingClaims(opened, config, now, today)) {
                String line = claimLine(claim);
                if (result.length() + line.length() <= config.maxTotalChars() / 2) {
                    result.append(line);
                }
            }
        }
        for (var reply : replies.findTop5ByCreatedByOrderByCreatedAtDesc(userId)) {
            String said = reply.getSourceText() + "\n" + reply.getText();
            String line = replyLine(reply);
            if (!always.allows(null, said) && areas.allows(null, said)
                    && result.length() + line.length() <= config.maxTotalChars() / 2) {
                result.append(line);
            }
        }
        return result.length() == OPENED_HEADER.length() ? "" : result.toString();
    }

    /**
     * Atlas 4.2: an expert's claim is an observation, so what it says of his sleep or load is no secret. One the council
     * itself marked sensitive counts as special unless its words name another area.
     */
    private static boolean allows(OpenAreas areas, CharacterClaimEntity claim) {
        if (areas.all()) {
            return true;
        }
        if (!Boolean.TRUE.equals(claim.getSensitive())) {
            return areas.allowsObservation(null, claim.getText());
        }
        String named = Sensitivity.floor(claim.getText());
        return areas.allows(Sensitivity.NONE.equals(named) ? Sensitivity.SPECIAL : named, claim.getText());
    }

    /** The expert's display name; the dimension title when the key is missing or unknown. */
    private static String expertName(CharacterDimensionEntity dimension) {
        if (dimension.getExpertKey() == null) {
            return dimension.getTitle();
        }
        try {
            return CharacterExpertCatalog.byKey(dimension.getExpertKey()).displayName();
        } catch (RuntimeException e) {
            return dimension.getTitle();
        }
    }

    private List<CharacterDimensionEntity> orderedDimensions(UUID userId) {
        return dimensionRepository.findByCreatedBy(userId).stream()
                .sorted(Comparator
                        .comparing((CharacterDimensionEntity d) -> kindRank(d.getKind()))
                        .thenComparing(d -> CORE_KIND.equals(d.getKind())
                                ? CORE_ORDER.getOrDefault(d.getKey(), Integer.MAX_VALUE) : 0)
                        .thenComparing(CharacterDimensionEntity::getCreatedAt))
                .toList();
    }

    /** CORE (catalog order) → META (the self-audit) → CHAPTER (createdAt), round-4 spec §4.2. */
    private static int kindRank(String kind) {
        if (CORE_KIND.equals(kind)) {
            return 0;
        }
        return CharacterCoreCatalog.KIND_META.equals(kind) ? 1 : 2;
    }

    private static String claimLine(CharacterClaimEntity claim) {
        return "- (" + CharacterConfidenceWords.word(claim.getConfidence())
                + (Boolean.TRUE.equals(claim.getSensitive()) ? ", ÉRZÉKENY" : "") + ") "
                + oneLine(claim.getText(), CLAIM_TEXT_MAX_CHARS) + '\n';
    }

    private static String replyLine(io.mrkuhne.mezo.feature.character.entity.CharacterReplyEntity reply) {
        return "- Felhasználói önbeszámoló (" + oneLine(reply.getSourceText(), 160) + "): "
                    + oneLine(reply.getText(), 500) + "\n";
    }

    /** Null when this dimension has nothing worth rendering (no digest AND no qualifying claim). */
    private String renderDimensionBlock(UUID userId, CharacterDimensionEntity dimension,
                                         CharacterProperties.Prompt config, Instant now, OpenAreas areas) {
        LocalDate today = now.atZone(ZoneId.of(councilProperties.zone())).toLocalDate();
        var active = claimRepository.findByCreatedByAndDimensionIdAndStatusOrderByConfidenceDesc(
                userId, dimension.getId(), ACTIVE_STATUS);
        // A stored portrait may summarize a now-expired or not-yet-applicable claim. Omit the
        // digest conservatively until a rebuild; current qualifying claims remain usable.
        // Atlas 4.2: the same when one of its claims, or the digest itself, belongs to a closed area.
        List<CharacterClaimEntity> visible = active.stream().filter(claim -> allows(areas, claim)).toList();
        String digest = active.stream().allMatch(claim -> claim.appliesOn(today)) && visible.size() == active.size()
                ? portraitDigest(dimension, config.portraitMinMaturity()) : null;
        if (digest != null && !areas.allowsObservation(null, digest)) {
            digest = null;
        }
        List<CharacterClaimEntity> claims = qualifyingClaims(visible, config, now, today);
        if (digest == null && claims.isEmpty()) {
            return null;
        }
        StringBuilder block = new StringBuilder(dimensionHeaderLine(dimension, digest)).append('\n');
        for (CharacterClaimEntity claim : claims) {
            block.append(claimLine(claim));
        }
        return block.toString();
    }

    private static String dimensionHeaderLine(CharacterDimensionEntity dimension, String digest) {
        String label = dimension.getExpertKey() == null ? dimension.getTitle() : expertLabel(dimension);
        return digest == null ? label + ":" : label + ": " + digest;
    }

    /** {@code "<title> (<expert display name>)"} — falls back to the bare title on a stale/unknown
     *  {@code expertKey} instead of throwing, so a dossier data problem can never 500 a chat turn
     *  (I5, mezo-1gim.8 final review): {@link CharacterExpertCatalog#byKey} throws on a miss. */
    private static String expertLabel(CharacterDimensionEntity dimension) {
        try {
            return dimension.getTitle() + " (" + CharacterExpertCatalog.byKey(dimension.getExpertKey()).displayName() + ")";
        } catch (RuntimeException e) {
            log.warn("Unknown character expert key '{}' on dimension '{}' — omitting the expert label",
                    dimension.getExpertKey(), dimension.getKey(), e);
            return dimension.getTitle();
        }
    }

    /** Flattens model-authored text to one line (all whitespace runs, including embedded
     *  newlines, collapsed to a single space) and caps it — the same treatment
     *  {@code PromptMemoryAssembler.oneLine} gives recalled memory content — so a claim or
     *  portrait sentence can never forge an extra bullet or a fake dimension header inside the
     *  block (I2, mezo-1gim.8 final review). */
    private static String oneLine(String text, int maxChars) {
        if (text == null) {
            return "";
        }
        String flat = text.strip().replaceAll("\\s+", " ");
        return flat.length() > maxChars ? flat.substring(0, maxChars) + "…" : flat;
    }

    private List<CharacterClaimEntity> qualifyingClaims(List<CharacterClaimEntity> active,
                                                          CharacterProperties.Prompt config, Instant now, LocalDate today) {
        return active.stream()
                .filter(claim -> claim.appliesOn(today))
                .filter(claim -> claim.getConfidence().compareTo(config.minConfidence()) >= 0)
                .sorted(Comparator.comparingDouble((CharacterClaimEntity claim) -> recencyScore(claim, now)).reversed())
                .limit(config.maxClaimsPerDimension())
                .toList();
    }

    /** {@code confidence × exp(-ageDays/τ)} — a fresher, less-confident claim can still lead. */
    private static double recencyScore(CharacterClaimEntity claim, Instant now) {
        double confidence = claim.getConfidence().doubleValue();
        long ageDays = Math.max(0, Duration.between(claim.getUpdatedAt(), now).toDays());
        return confidence * Math.exp(-(double) ageDays / RECENCY_DECAY_DAYS);
    }

    /** The portrait's first sentence (split on {@code ". "} after flattening all whitespace,
     *  including embedded newlines, to single spaces — so a sentence ending {@code ".\n"} still
     *  splits correctly instead of dragging the next paragraph into the digest), capped at 160
     *  chars — never the whole prose, which stays the UI's job — or {@code null} below
     *  {@code minMaturity} or with no portrait yet. */
    private static String portraitDigest(CharacterDimensionEntity dimension, int minMaturity) {
        Short maturity = dimension.getMaturity();
        if (maturity == null || maturity < minMaturity) {
            return null;
        }
        String portrait = dimension.getPortrait();
        if (portrait == null || portrait.isBlank()) {
            return null;
        }
        String flat = portrait.strip().replaceAll("\\s+", " ");
        int splitAt = flat.indexOf(". ");
        String firstSentence = splitAt >= 0 ? flat.substring(0, splitAt + 1) : flat;
        return oneLine(firstSentence, PORTRAIT_DIGEST_MAX_CHARS);
    }
}
