package io.mrkuhne.mezo.feature.atlas.twin.service.source;

import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasTwinEdge;
import io.mrkuhne.mezo.api.dto.AtlasTwinHistoryItem;
import io.mrkuhne.mezo.api.dto.AtlasTwinRelated;
import io.mrkuhne.mezo.api.dto.AtlasTwinUsage;
import io.mrkuhne.mezo.api.dto.AtlasTwinUsageRecentInner;
import io.mrkuhne.mezo.api.dto.FactUsageResponse;
import io.mrkuhne.mezo.api.dto.UpdateFactRequest;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.twin.PreferenceClassifier;
import io.mrkuhne.mezo.feature.atlas.twin.TwinAction;
import io.mrkuhne.mezo.feature.atlas.twin.TwinCategory;
import io.mrkuhne.mezo.feature.atlas.twin.TwinContext;
import io.mrkuhne.mezo.feature.atlas.twin.TwinDetailParts;
import io.mrkuhne.mezo.feature.atlas.twin.TwinDomains;
import io.mrkuhne.mezo.feature.atlas.twin.TwinEvidence;
import io.mrkuhne.mezo.feature.atlas.twin.TwinItem;
import io.mrkuhne.mezo.feature.atlas.twin.TwinNodes;
import io.mrkuhne.mezo.feature.atlas.twin.TwinSource;
import io.mrkuhne.mezo.feature.atlas.twin.config.TwinProperties;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.reflection.service.KnowledgeObservationService;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.service.FactUsageService;
import io.mrkuhne.mezo.feature.companion.service.ForgetService;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.people.repository.PersonFactRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/**
 * The owner's confirmed facts ({@code knowledge_fact}) as twin nodes. Every action goes through the services that own
 * the store: confirm and edit through {@link KnowledgeFactService}, forgetting (with its veto) through {@link ForgetService}.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_TWIN_SWITCH, FeaturesConfiguration.COMPANION_SWITCH}, havingValue = "true")
public class FactSource implements TwinSource {

    public static final String STORE = "knowledge_fact";
    static final int MAX_TEXT = 500;

    private final KnowledgeFactRepository repository;
    private final KnowledgeFactService facts;
    private final ForgetService forget;
    private final PersonFactRepository personFacts;
    private final ObjectProvider<KnowledgeObservationService> observation;
    private final ObjectProvider<FactUsageService> usage;
    private final TwinProperties properties;

    @Override
    public String kind() {
        return EvidenceRefs.FACT;
    }

    @Override
    public List<TwinItem> items(TwinContext ctx) {
        return repository.findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(ctx.owner()).stream()
            .map(f -> toItem(ctx, f)).toList();
    }

    @Override
    public Optional<TwinItem> item(TwinContext ctx, String localId) {
        return parse(localId).flatMap(id -> repository.findByIdAndCreatedByAndDeletedFalse(id, ctx.owner()))
            .map(f -> toItem(ctx, f));
    }

    static Optional<UUID> parse(String localId) {
        try {
            return Optional.of(UUID.fromString(localId));
        } catch (IllegalArgumentException e) {
            return Optional.empty();
        }
    }

    TwinItem toItem(TwinContext ctx, KnowledgeFactEntity f) {
        boolean muted = f.getMutedReason() != null;
        boolean fromPattern = KnowledgeFactEntity.SOURCE_PATTERN.equals(f.getSource());
        boolean preference = !fromPattern && PreferenceClassifier.isPreference(f.getFactText());
        String category = muted ? TwinCategory.RETIRED
            : fromPattern ? TwinCategory.CONFIRMED_INSIGHT : preference ? TwinCategory.PREFERENCE : TwinCategory.STATED_FACT;
        String source = muted ? "retired" : preference ? "preference"
            : fromPattern || f.getOwnerConfirmedAt() != null || Set.of("weekly_review", "merge", "person_fact").contains(f.getSource())
                ? "user_confirmed" : "user_stated";
        String confirmation = !muted ? "confirmed" : switch (f.getMutedReason()) {
            case KnowledgeFactEntity.MUTED_USER, KnowledgeFactEntity.MUTED_REFUTED -> "rejected";
            default -> "corrected";
        };
        List<AtlasEvidenceRef> refs = new ArrayList<>();
        refs.add(EvidenceRefs.fact(f.getId(), f.getFactText()));
        if (fromPattern && f.getProvenance() != null && f.getProvenance().patternId() != null) {
            refs.add(EvidenceRefs.pattern(f.getProvenance().patternId(), f.getFactText()));
        }
        String detail = ctx.t("Forrás: ", "Source: ") + f.getSource()
            + (f.getReinforcementCount() > 0
                ? ctx.t(" · " + f.getReinforcementCount() + " megerősítés", " · reinforced " + f.getReinforcementCount() + " times") : "");
        TwinNodes.Builder b = TwinNodes.node(kind(), f.getId().toString(), category, f.getFactText(), STORE)
            .detail(detail).status(muted ? "muted" : "active").retiredReason(f.getMutedReason())
            .provenance(TwinNodes.provenance(source, STORE + ":" + f.getSource(), f.getCreatedAt(),
                TwinNodes.latest(f.getLastReinforcedAt(), f.getMutedAt(), f.getOwnerConfirmedAt()),
                TwinNodes.endOfDay(f.getValidTo(), ctx.zone()), confirmation, null))
            .evidence(refs).updatedAt(TwinNodes.latest(f.getLastReinforcedAt(), f.getMutedAt(), f.getOwnerConfirmedAt()))
            .domains(TwinDomains.ofFactCategory(f.getCategory()));
        return (muted
            ? b.actions(TwinAction.CONFIRM, TwinAction.DELETE)
            : b.actions(TwinAction.CONFIRM, TwinAction.REJECT, TwinAction.CORRECT, TwinAction.DELETE)).build();
    }

    @Override
    public Optional<TwinItem> act(TwinContext ctx, TwinItem item, TwinAction action, String text) {
        UUID id = UUID.fromString(item.node().getId().substring(kind().length() + 1));
        switch (action) {
            case CONFIRM -> {
                if (item.node().getRetiredReason() != null) {
                    facts.update(ctx.owner(), id, UpdateFactRequest.builder().includeInPrompt(true).build());
                }
                facts.confirm(ctx.owner(), id);
            }
            case REJECT -> facts.update(ctx.owner(), id, UpdateFactRequest.builder().includeInPrompt(false).build());
            case CORRECT -> facts.update(ctx.owner(), id, UpdateFactRequest.builder().factText(validText(text)).build());
            case DELETE -> forget.forgetFact(ctx.owner(), id);
            default -> throw TwinSource.unsupported();
        }
        return item(ctx, id.toString());
    }

    static String validText(String text) {
        String stripped = text == null ? "" : text.strip();
        if (stripped.isEmpty() || stripped.length() > MAX_TEXT) {
            throw new SystemRuntimeErrorException(SystemMessage.error("ATLAS_TWIN_TEXT_INVALID").build(), HttpStatus.BAD_REQUEST);
        }
        return stripped;
    }

    @Override
    public TwinDetailParts detail(TwinContext ctx, TwinItem item) {
        UUID id = UUID.fromString(item.node().getId().substring(kind().length() + 1));
        KnowledgeFactEntity f = repository.findByIdAndCreatedByAndDeletedFalse(id, ctx.owner()).orElseThrow(TwinSource::notFound);
        var evidence = observation.getIfAvailable() == null ? List.<io.mrkuhne.mezo.api.dto.AtlasTwinEvidenceItem>of()
            : TwinEvidence.fromObservation(observation.getObject().factEvidence(ctx.owner(), id));
        List<AtlasTwinHistoryItem> history = new ArrayList<>();
        history.add(TwinEvidence.history(f.getCreatedAt(), "created", ctx.t("Megjegyezve", "Remembered"), f.getSource()));
        if (f.getOwnerConfirmedAt() != null) {
            history.add(TwinEvidence.history(f.getOwnerConfirmedAt(), "confirmed", ctx.t("Megerősítetted", "You confirmed it"), null));
        }
        if (f.getMutedAt() != null) {
            history.add(TwinEvidence.history(f.getMutedAt(), "muted", ctx.t("Kikapcsolva", "Switched off"), f.getMutedReason()));
        }
        history.sort(java.util.Comparator.comparing(AtlasTwinHistoryItem::getAt));
        List<AtlasTwinRelated> related = new ArrayList<>();
        if (f.getProvenance() != null && f.getProvenance().patternId() != null && KnowledgeFactEntity.SOURCE_PATTERN.equals(f.getSource())) {
            related.add(AtlasTwinRelated.builder().id("pattern:" + f.getProvenance().patternId()).kind("pattern")
                .label(ctx.t("A megfigyelés, amiből lett", "The observation it came from")).relation("promoted_from").build());
        }
        return new TwinDetailParts(evidence, usageOf(ctx, id), history, related);
    }

    private AtlasTwinUsage usageOf(TwinContext ctx, UUID id) {
        FactUsageService service = usage.getIfAvailable();
        if (service == null) {
            return null;
        }
        Optional<FactUsageResponse> row = service.usage(ctx.owner(), properties.usageDays()).stream()
            .filter(u -> id.equals(u.getFactId())).findFirst();
        Map<String, Integer> places = new HashMap<>();
        row.ifPresent(u -> {
            places.put("morning", u.getPlaces().getMorning());
            places.put("chat", u.getPlaces().getChat());
            places.put("weekly", u.getPlaces().getWeekly());
            places.put("learning", u.getPlaces().getLearning());
            places.put("background", u.getPlaces().getBackground());
            places.put("daySummary", u.getPlaces().getDaySummary());
        });
        return AtlasTwinUsage.builder().windowDays(properties.usageDays()).total(row.map(FactUsageResponse::getTotal).orElse(0))
            .lastUsedAt(row.map(FactUsageResponse::getLastUsedAt).orElse(null)).places(places)
            .recent(row.map(u -> u.getRecent().stream().map(p -> AtlasTwinUsageRecentInner.builder().date(p.getDate())
                .place(p.getPlace()).question(p.getQuestion()).build()).toList()).orElse(List.of()))
            .build();
    }

    @Override
    public List<AtlasTwinEdge> links(TwinContext ctx, Map<String, TwinItem> listed) {
        List<AtlasTwinEdge> edges = new ArrayList<>();
        for (KnowledgeFactEntity f : repository.findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(ctx.owner())) {
            if (f.getSourcePersonFactId() == null || !listed.containsKey("fact:" + f.getId())) {
                continue;
            }
            personFacts.findByIdAndCreatedByAndDeletedFalse(f.getSourcePersonFactId(), ctx.owner()).ifPresent(pf -> {
                String to = "person:" + pf.getPersonId();
                if (listed.containsKey(to)) {
                    edges.add(AtlasTwinEdge.builder().id("derived:fact:" + f.getId() + ">" + to).fromId("fact:" + f.getId())
                        .toId(to).kind("about_person").origin("derived").build());
                }
            });
        }
        return edges;
    }
}
