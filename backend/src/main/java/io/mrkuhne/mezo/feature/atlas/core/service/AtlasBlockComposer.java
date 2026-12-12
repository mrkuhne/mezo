package io.mrkuhne.mezo.feature.atlas.core.service;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasResponse;
import io.mrkuhne.mezo.api.dto.AtlasUncertainty;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResolver;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResult;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasComposition;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasResolveContext;
import io.mrkuhne.mezo.feature.atlas.core.config.AtlasProperties;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceBag;
import io.mrkuhne.mezo.feature.atlas.core.stats.UncertaintyRules;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Service;

/**
 * Builds a typed answer from block requests: every request goes to the resolver of its kind, every resulting block is
 * validated, and only valid blocks reach the response. A request that cannot be served becomes a refusal (a plain
 * reason for the model), never an error.
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class AtlasBlockComposer {

    static final int SCHEMA_VERSION = 1;

    private final ObjectProvider<AtlasBlockResolver> resolvers;
    private final AtlasBlockValidator validator;
    private final AtlasProperties properties;
    private final UncertaintyRules uncertaintyRules;
    private final OwnerToday ownerToday;
    private final AtlasLanguage language;

    public AtlasComposition compose(UUID owner, List<AtlasBlockRequest> requests) {
        return compose(owner, requests,
            new AtlasResolveContext(ownerToday.today(), ownerToday.zone(), language.of(owner)));
    }

    public AtlasComposition compose(UUID owner, List<AtlasBlockRequest> requests, AtlasResolveContext context) {
        Map<String, AtlasBlockResolver> byKind = resolverMap();
        int max = properties.blocks().maxPerResponse();
        List<AtlasBlock> blocks = new ArrayList<>();
        EvidenceBag evidence = new EvidenceBag();
        List<String> digests = new ArrayList<>();
        List<String> refusals = new ArrayList<>();

        for (AtlasBlockRequest request : requests == null ? List.<AtlasBlockRequest>of() : requests) {
            String kind = request == null ? null : request.kind();
            if (blocks.size() >= max) {
                refusals.add("block_limit:" + kind);
                continue;
            }
            AtlasBlockResolver resolver = kind == null ? null : byKind.get(kind);
            if (resolver == null) {
                refusals.add("unknown_kind:" + kind);
                continue;
            }
            AtlasBlockResult result;
            try {
                result = resolver.resolve(owner, request, context);
            } catch (RuntimeException e) {
                log.warn("Atlas block resolver failed: kind={} error={}", kind, e.getClass().getSimpleName());
                refusals.add("resolver_failed:" + kind);
                continue;
            }
            if (result == null || result.block() == null) {
                refusals.add(result != null && result.refusal() != null ? result.refusal() : "no_block:" + kind);
                continue;
            }
            AtlasBlock block = result.block();
            if (block.getId() == null || block.getId().isBlank() || usedIds(blocks).contains(block.getId())) {
                block.setId(nextId(blocks));
            }
            List<String> violations = validator.violations(block);
            if (!violations.isEmpty()) {
                log.warn("Atlas block dropped: kind={} type={} violations={}", kind, block.getType(), codes(violations));
                refusals.add("block_invalid:" + kind + ":" + String.join(";", violations));
                continue;
            }
            blocks.add(block);
            result.evidence().forEach(evidence::add);
            if (result.digest() != null && !result.digest().isBlank()) {
                digests.add(result.digest());
            }
        }
        return new AtlasComposition(build(blocks, evidence), digests, refusals);
    }

    /** For callers that build blocks themselves; the blocks are validated like composed ones and an invalid one is dropped. */
    public AtlasResponse wrap(List<AtlasBlock> blocks, List<AtlasEvidenceRef> evidence) {
        int max = properties.blocks().maxPerResponse();
        List<AtlasBlock> kept = new ArrayList<>();
        for (AtlasBlock block : blocks == null ? List.<AtlasBlock>of() : blocks) {
            if (kept.size() >= max) {
                break;
            }
            if (block != null && (block.getId() == null || block.getId().isBlank() || usedIds(kept).contains(block.getId()))) {
                block.setId(nextId(kept));
            }
            List<String> violations = validator.violations(block);
            if (!violations.isEmpty()) {
                log.warn("Atlas block dropped: type={} violations={}", block == null ? null : block.getType(), codes(violations));
                continue;
            }
            kept.add(block);
        }
        EvidenceBag bag = new EvidenceBag();
        if (evidence != null) {
            evidence.forEach(bag::add);
        }
        return build(kept, bag);
    }

    public Set<String> knownKinds() {
        return new LinkedHashSet<>(resolverMap().keySet());
    }

    private AtlasResponse build(List<AtlasBlock> blocks, EvidenceBag evidence) {
        for (AtlasBlock block : blocks) {
            List<String> refs = block.getEvidenceRefs() == null ? List.of() : block.getEvidenceRefs();
            block.setEvidenceRefs(new ArrayList<>(refs.stream().filter(evidence::contains).toList()));
        }
        List<AtlasUncertainty> uncertainties = blocks.stream().map(AtlasBlock::getUncertainty)
            .filter(java.util.Objects::nonNull).toList();
        return AtlasResponse.builder()
            .responseId(UUID.randomUUID())
            .schemaVersion(SCHEMA_VERSION)
            .blocks(blocks)
            .evidence(evidence.all())
            .suggestedActions(new ArrayList<>())
            .followUpQuestions(new ArrayList<>())
            .uncertainty(uncertainties.isEmpty() ? null : uncertaintyRules.worst(uncertainties))
            .generatedAt(OffsetDateTime.ofInstant(ownerToday.now(), ZoneOffset.UTC))
            .build();
    }

    private Map<String, AtlasBlockResolver> resolverMap() {
        Map<String, AtlasBlockResolver> byKind = new LinkedHashMap<>();
        resolvers.orderedStream().forEach(r -> r.kinds().forEach(kind -> {
            if (byKind.putIfAbsent(kind, r) != null) {
                log.warn("Atlas block kind {} is answered by two resolvers; the first one wins", kind);
            }
        }));
        return byKind;
    }

    private static Set<String> usedIds(List<AtlasBlock> blocks) {
        Set<String> ids = new HashSet<>();
        blocks.forEach(b -> ids.add(b.getId()));
        return ids;
    }

    private static String nextId(List<AtlasBlock> blocks) {
        Set<String> used = usedIds(blocks);
        int n = blocks.size() + 1;
        while (used.contains("b" + n)) {
            n++;
        }
        return "b" + n;
    }

    /** The violation codes without the part after the first colon, so no model text lands in a log line. */
    private static List<String> codes(List<String> violations) {
        return violations.stream().map(v -> v.contains(":") ? v.substring(0, v.indexOf(':')) : v).toList();
    }
}
