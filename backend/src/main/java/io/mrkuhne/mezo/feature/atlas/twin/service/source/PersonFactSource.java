package io.mrkuhne.mezo.feature.atlas.twin.service.source;

import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasTwinEdge;
import io.mrkuhne.mezo.api.dto.AtlasTwinEvidenceItem;
import io.mrkuhne.mezo.api.dto.AtlasTwinHistoryItem;
import io.mrkuhne.mezo.api.dto.AtlasTwinRelated;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.twin.TwinAction;
import io.mrkuhne.mezo.feature.atlas.twin.TwinCategory;
import io.mrkuhne.mezo.feature.atlas.twin.TwinContext;
import io.mrkuhne.mezo.feature.atlas.twin.TwinDetailParts;
import io.mrkuhne.mezo.feature.atlas.twin.TwinEvidence;
import io.mrkuhne.mezo.feature.atlas.twin.TwinItem;
import io.mrkuhne.mezo.feature.atlas.twin.TwinNodes;
import io.mrkuhne.mezo.feature.atlas.twin.TwinSource;
import io.mrkuhne.mezo.feature.people.entity.PersonEntity;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import io.mrkuhne.mezo.feature.people.repository.PersonFactRepository;
import io.mrkuhne.mezo.feature.people.repository.PersonRepository;
import io.mrkuhne.mezo.feature.people.service.PersonFactService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * What the owner said about the people around him ({@code person_fact}): shares the {@code fact:<uuid>} namespace with
 * the knowledge facts (the uuids cannot collide). The store keeps a level word, never a number, and a withdrawn fact
 * stays as a veto row — so it is listed as retired.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_TWIN_SWITCH, FeaturesConfiguration.COMPANION_SWITCH}, havingValue = "true")
public class PersonFactSource implements TwinSource {

    public static final String STORE = "person_fact";

    private final PersonFactRepository personFacts;
    private final PersonRepository persons;
    private final ObjectProvider<PersonFactService> service;

    @Override
    public String kind() {
        return EvidenceRefs.FACT;
    }

    @Override
    public List<TwinItem> items(TwinContext ctx) {
        Map<UUID, PersonEntity> people = persons.findAllByCreatedByAndDeletedFalseOrderByNameAsc(ctx.owner()).stream()
            .collect(Collectors.toMap(PersonEntity::getId, Function.identity()));
        List<TwinItem> out = new ArrayList<>();
        for (PersonEntity p : people.values()) {
            for (PersonFactEntity f : personFacts.findByCreatedByAndPersonIdAndDeletedFalseOrderByCreatedAtDesc(ctx.owner(), p.getId())) {
                out.add(toItem(ctx, f, p));
            }
        }
        return out;
    }

    @Override
    public Optional<TwinItem> item(TwinContext ctx, String localId) {
        return FactSource.parse(localId).flatMap(id -> personFacts.findByIdAndCreatedByAndDeletedFalse(id, ctx.owner()))
            .flatMap(f -> persons.findByIdAndCreatedByAndDeletedFalse(f.getPersonId(), ctx.owner()).map(p -> toItem(ctx, f, p)));
    }

    TwinItem toItem(TwinContext ctx, PersonFactEntity f, PersonEntity person) {
        boolean active = f.isActive();
        String category = !active ? TwinCategory.RETIRED
            : PersonFactEntity.KIND_PREFERENCE.equals(f.getKind()) ? TwinCategory.PREFERENCE : TwinCategory.STATED_FACT;
        String source = !active ? "retired" : PersonFactEntity.KIND_PREFERENCE.equals(f.getKind()) ? "preference" : "user_stated";
        List<AtlasEvidenceRef> refs = List.of(EvidenceRefs.fact(f.getId(), f.getFactText()), EvidenceRefs.person(person.getId(), person.getName()));
        TwinNodes.Builder b = TwinNodes.node(kind(), f.getId().toString(), category, f.getFactText(), STORE)
            .detail(person.getName() + " · " + f.getKind()).status(active ? "active" : "withdrawn")
            .retiredReason(active ? null : "withdrawn").confidenceLevel(f.getConfidence())
            .provenance(TwinNodes.provenance(source, STORE + ":" + f.getSourceRefKind(), f.getCreatedAt(), f.getSeenAt(), null,
                active ? "unconfirmed" : "rejected", null))
            .evidence(refs).updatedAt(f.getSeenAt()).domains(Set.of("people"));
        return (active && service.getIfAvailable() != null ? b.actions(TwinAction.REJECT, TwinAction.CORRECT) : b).build();
    }

    @Override
    public Optional<TwinItem> act(TwinContext ctx, TwinItem item, TwinAction action, String text) {
        UUID id = UUID.fromString(item.node().getId().substring(kind().length() + 1));
        PersonFactEntity f = personFacts.findByIdAndCreatedByAndDeletedFalse(id, ctx.owner()).orElseThrow(TwinSource::notFound);
        PersonFactService svc = service.getIfAvailable();
        if (svc == null) {
            throw TwinSource.unsupported();
        }
        switch (action) {
            case REJECT -> svc.undo(ctx.owner(), f.getPersonId(), id);
            case CORRECT -> svc.update(ctx.owner(), f.getPersonId(), id, null, FactSource.validText(text));
            default -> throw TwinSource.unsupported();
        }
        return item(ctx, id.toString());
    }

    @Override
    public TwinDetailParts detail(TwinContext ctx, TwinItem item) {
        UUID id = UUID.fromString(item.node().getId().substring(kind().length() + 1));
        PersonFactEntity f = personFacts.findByIdAndCreatedByAndDeletedFalse(id, ctx.owner()).orElseThrow(TwinSource::notFound);
        List<AtlasTwinEvidenceItem> evidence = List.of(AtlasTwinEvidenceItem.builder()
            .id(f.getSourceRefKind() + ":" + f.getSourceRefId()).kind("record").source(f.getSourceRefKind())
            .label(ctx.t("Ebből a forrásból jött", "Taken from this source") + ": " + f.getSourceRefKind())
            .ref(f.getSourceRefKind() + ":" + f.getSourceRefId()).date(f.getCreatedAt() == null ? null
                : java.time.LocalDate.ofInstant(f.getCreatedAt(), ctx.zone())).build());
        List<AtlasTwinHistoryItem> history = new ArrayList<>();
        history.add(TwinEvidence.history(f.getCreatedAt(), "created", ctx.t("Megjegyezve", "Remembered"), f.getSourceRefKind()));
        if (f.getSeenAt() != null) {
            history.add(TwinEvidence.history(f.getSeenAt(), "seen", ctx.t("Láttad", "You saw it"), null));
        }
        List<AtlasTwinRelated> related = List.of(AtlasTwinRelated.builder().id("person:" + f.getPersonId()).kind("person")
            .label(ctx.t("A személy", "The person")).relation("about_person").build());
        return new TwinDetailParts(evidence, null, history, related);
    }

    @Override
    public List<AtlasTwinEdge> links(TwinContext ctx, Map<String, TwinItem> listed) {
        List<AtlasTwinEdge> edges = new ArrayList<>();
        for (PersonEntity p : persons.findAllByCreatedByAndDeletedFalseOrderByNameAsc(ctx.owner())) {
            for (PersonFactEntity f : personFacts.findByCreatedByAndPersonIdAndDeletedFalseOrderByCreatedAtDesc(ctx.owner(), p.getId())) {
                String from = "fact:" + f.getId();
                String to = "person:" + p.getId();
                if (listed.containsKey(from) && listed.containsKey(to)) {
                    edges.add(AtlasTwinEdge.builder().id("derived:" + from + ">" + to).fromId(from).toId(to)
                        .kind("about_person").origin("derived").build());
                }
            }
        }
        return edges;
    }
}
