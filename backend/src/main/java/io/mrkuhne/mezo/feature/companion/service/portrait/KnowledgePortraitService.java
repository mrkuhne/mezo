package io.mrkuhne.mezo.feature.companion.service.portrait;

import io.mrkuhne.mezo.feature.companion.service.CurrentFactRule;
import io.mrkuhne.mezo.api.dto.KnowledgePortraitResponse;
import io.mrkuhne.mezo.api.dto.PortraitGroupResponse;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgePortraitEntity;
import io.mrkuhne.mezo.feature.companion.entity.PortraitGroup;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgePortraitRepository;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.people.entity.PersonEntity;
import io.mrkuhne.mezo.feature.people.repository.PersonRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;

import org.springframework.dao.DataIntegrityViolationException;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

/**
 * "Mit tud rólam Boop" (mezo-r36n9.319): serves the stored portrait, regenerating it on read when the
 * facts moved ({@link PortraitRefreshRule}). A model failure or an unusable answer never surfaces as an
 * error: the stored row (or nothing) is served instead.
 *
 * <p>Reads carry no transaction — the model call must not hold a connection; the one write is a single
 * repository save.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class KnowledgePortraitService {

    /** Below this many usable facts there is nothing honest to say. */
    static final int MIN_FACTS = 3;
    static final int MAX_FACTS = 40;
    private static final LlmCallContext CONTEXT = LlmCallContext.of(AiFeature.KNOWLEDGE_PORTRAIT);

    private final KnowledgeFactRepository factRepository;
    private final CurrentFactRule currentFactRule;
    private final KnowledgePortraitRepository portraitRepository;
    private final PersonRepository personRepository;
    private final CompanionLlm companionLlm;
    private final LlmCallContextHolder llmCallContextHolder;

    public KnowledgePortraitResponse get(UUID userId) {
        PortraitInput input = input(userId);
        if (input.facts().size() < MIN_FACTS) {
            return KnowledgePortraitResponse.builder().text(null).groups(List.of()).generatedAt(null).build();
        }
        Optional<KnowledgePortraitEntity> stored = portraitRepository.findById(userId);
        String fingerprint = PortraitFingerprint.of(input);
        Map<String, String> digest = PortraitFingerprint.digest(input);
        Instant now = Instant.now();
        boolean regenerate = PortraitRefreshRule.shouldRegenerate(
                stored.map(s -> new PortraitRefreshRule.Stored(s.getFingerprint(), s.getInputDigest(), s.getGeneratedAt())),
                fingerprint, digest, now);
        if (!regenerate) {
            return respond(stored.orElse(null));
        }
        PortraitParser.Parsed parsed = generate(input);
        if (parsed == null || parsed.isEmpty()) {
            return respond(stored.orElse(null));
        }
        KnowledgePortraitEntity row = stored.orElseGet(KnowledgePortraitEntity::new);
        row.setUserId(userId);
        row.setText(parsed.text());
        row.setGroups(parsed.groups());
        row.setInputDigest(digest);
        row.setFingerprint(fingerprint);
        row.setGeneratedAt(now);
        try {
            return respond(portraitRepository.saveAndFlush(row));
        } catch (DataIntegrityViolationException e) {
            // Two first reads at once: the other one stored the row first — serve that one.
            return respond(portraitRepository.findById(userId).orElse(null));
        }
    }

    private PortraitInput input(UUID userId) {
        List<PortraitInput.FactLine> facts = factRepository
                .findByCreatedByAndIncludeInPromptTrueAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(
                        userId, PageRequest.of(0, MAX_FACTS))
                .stream()
                .filter(currentFactRule::passes) // Atlas 1.2
                .map(f -> new PortraitInput.FactLine(f.getId(), f.getCategory(), f.getFactText()))
                .toList();
        List<PortraitInput.PersonLine> people = personRepository
                .findAllByCreatedByAndDeletedFalseOrderByNameAsc(userId).stream()
                .filter(p -> "active".equals(p.getStatus()))
                .map((PersonEntity p) -> new PortraitInput.PersonLine(p.getName(), p.getRelationshipHu()))
                .toList();
        return new PortraitInput(facts, people);
    }

    /** Null when the model call itself failed. */
    private PortraitParser.Parsed generate(PortraitInput input) {
        Set<UUID> known = input.facts().stream().map(PortraitInput.FactLine::id).collect(Collectors.toSet());
        try {
            String raw = llmCallContextHolder.runWith(CONTEXT,
                    () -> companionLlm.complete(PortraitPrompt.system(), PortraitPrompt.user(input)));
            return PortraitParser.parse(raw, known);
        } catch (RuntimeException e) {
            log.warn("portrait generation failed, serving the stored one: {}", e.toString());
            return null;
        }
    }

    private static KnowledgePortraitResponse respond(KnowledgePortraitEntity row) {
        if (row == null) {
            return KnowledgePortraitResponse.builder().text(null).groups(List.of()).generatedAt(null).build();
        }
        List<PortraitGroupResponse> groups = row.getGroups().stream().map(KnowledgePortraitService::toResponse).toList();
        return KnowledgePortraitResponse.builder()
                .text(row.getText())
                .groups(groups)
                .generatedAt(row.getGeneratedAt().atOffset(ZoneOffset.UTC))
                .build();
    }

    private static PortraitGroupResponse toResponse(PortraitGroup g) {
        return PortraitGroupResponse.builder()
                .topic(g.topic()).name(g.name()).art(g.art()).factIds(g.factIds()).build();
    }
}
