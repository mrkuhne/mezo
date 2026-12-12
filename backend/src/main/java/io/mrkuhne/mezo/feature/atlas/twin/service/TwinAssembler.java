package io.mrkuhne.mezo.feature.atlas.twin.service;

import io.mrkuhne.mezo.api.dto.AtlasTwin;
import io.mrkuhne.mezo.api.dto.AtlasTwinCategorySummary;
import io.mrkuhne.mezo.api.dto.AtlasTwinEdge;
import io.mrkuhne.mezo.api.dto.AtlasTwinNode;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasLanguage;
import io.mrkuhne.mezo.feature.atlas.twin.TwinCategory;
import io.mrkuhne.mezo.feature.atlas.twin.TwinContext;
import io.mrkuhne.mezo.feature.atlas.twin.TwinItem;
import io.mrkuhne.mezo.feature.atlas.twin.TwinNodes;
import io.mrkuhne.mezo.feature.atlas.twin.TwinSource;
import io.mrkuhne.mezo.feature.atlas.twin.config.TwinProperties;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphEdgeEntity;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphEdgeEvidence;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphNodeEntity;
import io.mrkuhne.mezo.feature.companion.graph.service.GraphPromotionService;
import io.mrkuhne.mezo.feature.companion.graph.service.GraphService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The read model: asks every {@link TwinSource} for its items, drops what the owner switched off in the data-use
 * domains (and says so in the summary), sorts, pages, and links the nodes of the page with the stored graph edges and the
 * links the stores already hold. No table of its own; nothing is written here.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_TWIN_SWITCH, FeaturesConfiguration.COMPANION_SWITCH}, havingValue = "true")
public class TwinAssembler {

    public static final int SCHEMA_VERSION = 1;

    private final List<TwinSource> sources;
    private final AtlasDataUseService dataUse;
    private final AtlasLanguage language;
    private final OwnerToday ownerToday;
    private final TwinProperties properties;
    private final ObjectProvider<GraphService> graph;

    public TwinContext context(UUID owner) {
        return new TwinContext(owner, ownerToday.now(), ownerToday.today(), ownerToday.zone(), language.of(owner));
    }

    /** What one read of the twin saw: the items the owner allows, and per category the switched-off domains that hid some. */
    public record Picture(List<TwinItem> visible, Map<String, Set<String>> withheld) {
        public Map<String, TwinItem> byId() {
            Map<String, TwinItem> map = new LinkedHashMap<>();
            visible.forEach(i -> map.putIfAbsent(i.node().getId(), i));
            return map;
        }
    }

    public Picture picture(TwinContext ctx) {
        Map<String, Boolean> allowed = dataUse.all(ctx.owner());
        List<TwinItem> visible = new ArrayList<>();
        Map<String, Set<String>> withheld = new HashMap<>();
        for (TwinSource source : sources) {
            for (TwinItem item : source.items(ctx)) {
                List<String> blocked = item.domains().stream().filter(d -> Boolean.FALSE.equals(allowed.get(d))).toList();
                if (blocked.isEmpty()) {
                    visible.add(item);
                } else {
                    withheld.computeIfAbsent(item.node().getCategory(), k -> new java.util.TreeSet<>()).addAll(blocked);
                }
            }
        }
        return new Picture(visible, withheld);
    }

    /** Whether the owner lets Atlas use every domain this item came from. */
    public boolean allowed(UUID owner, TwinItem item) {
        Map<String, Boolean> allowed = dataUse.all(owner);
        return item.domains().stream().noneMatch(d -> Boolean.FALSE.equals(allowed.get(d)));
    }

    @Transactional(readOnly = true)
    public AtlasTwin assemble(UUID owner, String category, String q, Integer limit, Integer offset) {
        TwinContext ctx = context(owner);
        Picture picture = picture(ctx);
        String needle = q == null || q.isBlank() ? null : q.strip().toLowerCase(Locale.ROOT);
        List<TwinItem> matching = picture.visible().stream().filter(i -> needle == null || matches(i.node(), needle)).toList();

        List<AtlasTwinCategorySummary> summary = new ArrayList<>();
        for (String c : TwinCategory.ALL) {
            Set<String> domains = picture.withheld().getOrDefault(c, Set.of());
            summary.add(AtlasTwinCategorySummary.builder().category(c)
                .count((int) matching.stream().filter(i -> c.equals(i.node().getCategory())).count())
                .withheld(!domains.isEmpty()).withheldDomains(new ArrayList<>(domains)).build());
        }

        List<AtlasTwinNode> sorted = matching.stream().filter(i -> category == null || category.equals(i.node().getCategory()))
            .map(TwinItem::node)
            .sorted(Comparator.comparing(AtlasTwinNode::getUpdatedAt, Comparator.nullsLast(Comparator.<OffsetDateTime>reverseOrder()))
                .thenComparing(AtlasTwinNode::getLabel).thenComparing(AtlasTwinNode::getId))
            .toList();
        int size = Math.min(limit == null ? properties.defaultPage() : limit, properties.maxPage());
        int from = Math.min(offset == null ? 0 : offset, sorted.size());
        List<AtlasTwinNode> page = sorted.subList(from, Math.min(sorted.size(), from + size));

        Set<String> pageIds = page.stream().map(AtlasTwinNode::getId).collect(Collectors.toSet());
        Map<String, TwinItem> pageItems = new LinkedHashMap<>();
        picture.byId().forEach((id, item) -> {
            if (pageIds.contains(id)) {
                pageItems.put(id, item);
            }
        });
        return AtlasTwin.builder().schemaVersion(SCHEMA_VERSION).disclaimer(disclaimer(ctx)).summary(summary)
            .nodes(new ArrayList<>(page)).edges(new ArrayList<>(edges(ctx, pageItems))).total(sorted.size())
            .generatedAt(TwinNodes.at(ctx.now())).build();
    }

    static boolean matches(AtlasTwinNode node, String needle) {
        return node.getLabel().toLowerCase(Locale.ROOT).contains(needle)
            || (node.getDetail() != null && node.getDetail().toLowerCase(Locale.ROOT).contains(needle));
    }

    public static String disclaimer(TwinContext ctx) {
        return ctx.t("Ez Atlas munkaképe rólad: amit a naplóidból, méréseidből és szavaidból összerakott. Nem orvosi modell és nem jóslat.",
            "This is Atlas's working picture of you, built from your logs, measurements and words. It is not a medical model and not a prediction.");
    }

    /** Links between the listed nodes only: the derived ones every source holds in columns, then the stored graph edges. */
    public List<AtlasTwinEdge> edges(TwinContext ctx, Map<String, TwinItem> listed) {
        Map<String, AtlasTwinEdge> out = new LinkedHashMap<>();
        for (TwinSource source : sources) {
            for (AtlasTwinEdge e : source.links(ctx, listed)) {
                out.putIfAbsent(e.getId(), e);
            }
        }
        for (AtlasTwinEdge e : graphEdges(ctx, listed)) {
            out.putIfAbsent(e.getId(), e);
        }
        return new ArrayList<>(out.values());
    }

    private List<AtlasTwinEdge> graphEdges(TwinContext ctx, Map<String, TwinItem> listed) {
        GraphService service = graph.getIfAvailable();
        if (service == null || listed.size() < 2) {
            return List.of();
        }
        Map<UUID, String> twinIdByNode = new HashMap<>();
        for (GraphNodeEntity node : service.listActive(ctx.owner())) {
            String twinId = twinIdOf(node);
            if (twinId != null && listed.containsKey(twinId)) {
                twinIdByNode.put(node.getId(), twinId);
            }
        }
        if (twinIdByNode.size() < 2) {
            return List.of();
        }
        Map<String, AtlasTwinEdge> out = new LinkedHashMap<>();
        Set<UUID> seen = new HashSet<>();
        for (List<GraphEdgeEntity> edges : service.touchingEdgesByNode(ctx.owner(), twinIdByNode.keySet()).values()) {
            for (GraphEdgeEntity e : edges) {
                String from = twinIdByNode.get(e.getFromNodeId());
                String to = twinIdByNode.get(e.getToNodeId());
                if (from == null || to == null || !seen.add(e.getId())) {
                    continue;
                }
                List<GraphEdgeEvidence> evidence = e.getEvidence();
                String note = evidence == null || evidence.isEmpty() ? null : evidence.getLast().note();
                out.put("graph:" + e.getId(), AtlasTwinEdge.builder().id("graph:" + e.getId()).fromId(from).toId(to).kind(e.getKind())
                    .origin("graph").weight(e.getWeight()).note(TwinNodes.cut(note, 300)).lastReinforcedAt(TwinNodes.at(e.getLastReinforcedAt()))
                    .build());
            }
        }
        return new ArrayList<>(out.values());
    }

    /** The twin id a graph node mirrors: only the three source kinds the twin lists (pattern, knowledge fact, person). */
    static String twinIdOf(GraphNodeEntity node) {
        if (node.getSourceKind() == null || node.getSourceId() == null) {
            return null;
        }
        return switch (node.getSourceKind()) {
            case GraphPromotionService.SOURCE_PATTERN -> "pattern:" + node.getSourceId();
            case GraphPromotionService.SOURCE_FACT -> "fact:" + node.getSourceId();
            case GraphPromotionService.SOURCE_PERSON -> "person:" + node.getSourceId();
            default -> null;
        };
    }

    /** The one item for a node id, or empty when it does not exist for this owner or its domain is switched off. */
    public Optional<ResolvedItem> resolve(TwinContext ctx, String kind, String id) {
        for (TwinSource source : sources) {
            if (!source.kind().equals(kind)) {
                continue;
            }
            Optional<TwinItem> item = source.item(ctx, id).filter(i -> allowed(ctx.owner(), i));
            if (item.isPresent()) {
                return Optional.of(new ResolvedItem(source, item.get()));
            }
        }
        return Optional.empty();
    }

    public record ResolvedItem(TwinSource source, TwinItem item) {
    }
}
