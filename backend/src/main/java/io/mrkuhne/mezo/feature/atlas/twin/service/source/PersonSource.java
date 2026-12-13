package io.mrkuhne.mezo.feature.atlas.twin.service.source;

import io.mrkuhne.mezo.api.dto.AtlasTwinEvidenceItem;
import io.mrkuhne.mezo.api.dto.AtlasTwinRelated;
import io.mrkuhne.mezo.api.dto.PersonDecisionRequest;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.twin.TwinAction;
import io.mrkuhne.mezo.feature.atlas.twin.TwinCategory;
import io.mrkuhne.mezo.feature.atlas.twin.TwinContext;
import io.mrkuhne.mezo.feature.atlas.twin.TwinDetailParts;
import io.mrkuhne.mezo.feature.atlas.twin.TwinItem;
import io.mrkuhne.mezo.feature.atlas.twin.TwinNodes;
import io.mrkuhne.mezo.feature.atlas.twin.TwinSource;
import io.mrkuhne.mezo.feature.people.entity.PersonEntity;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import io.mrkuhne.mezo.feature.people.repository.PersonFactRepository;
import io.mrkuhne.mezo.feature.people.repository.PersonRepository;
import io.mrkuhne.mezo.feature.people.service.PeopleService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/** The people in the owner's inner circle. A candidate the extractor proposed is a hypothesis until he accepts it. */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_TWIN_SWITCH, FeaturesConfiguration.COMPANION_SWITCH}, havingValue = "true")
public class PersonSource implements TwinSource {

    public static final String STORE = "person";

    private final PersonRepository persons;
    private final PersonFactRepository personFacts;
    private final PeopleService people;

    @Override
    public String kind() {
        return EvidenceRefs.PERSON;
    }

    @Override
    public List<TwinItem> items(TwinContext ctx) {
        return persons.findAllByCreatedByAndDeletedFalseOrderByNameAsc(ctx.owner()).stream().map(p -> toItem(ctx, p)).toList();
    }

    @Override
    public Optional<TwinItem> item(TwinContext ctx, String localId) {
        return FactSource.parse(localId).flatMap(id -> persons.findByIdAndCreatedByAndDeletedFalse(id, ctx.owner()))
            .map(p -> toItem(ctx, p));
    }

    TwinItem toItem(TwinContext ctx, PersonEntity p) {
        boolean candidate = "candidate".equals(p.getStatus());
        boolean archived = "archived".equals(p.getStatus());
        String category = candidate ? TwinCategory.HYPOTHESIS : archived ? TwinCategory.RETIRED : TwinCategory.STATED_FACT;
        String source = candidate ? "model_hypothesis" : archived ? "retired"
            : "extractor".equals(p.getSourceKind()) ? "user_confirmed" : "user_stated";
        String detail = TwinNodes.cut(p.getRelationshipHu()
            + (p.getContactCadenceLabel() == null ? "" : " · " + p.getContactCadenceLabel())
            + (p.getNotes() == null || p.getNotes().isBlank() ? "" : " · " + p.getNotes()), TwinNodes.MAX_DETAIL);
        TwinNodes.Builder b = TwinNodes.node(kind(), p.getId().toString(), category,
                p.getName() + " (" + p.getRelationshipHu() + ")", STORE)
            .detail(detail).status(p.getStatus()).retiredReason(archived ? "archived" : null)
            .provenance(TwinNodes.provenance(source, STORE + ":" + p.getSourceKind(), p.getCreatedAt(), null, null,
                candidate ? "unconfirmed" : "confirmed", null))
            .evidence(List.of(EvidenceRefs.person(p.getId(), p.getName()))).domains(Set.of("people"));
        return (candidate ? b.actions(TwinAction.CONFIRM, TwinAction.REJECT) : b.actions(TwinAction.DELETE)).build();
    }

    @Override
    public Optional<TwinItem> act(TwinContext ctx, TwinItem item, TwinAction action, String text) {
        UUID id = UUID.fromString(item.node().getId().substring(kind().length() + 1));
        switch (action) {
            case CONFIRM -> people.decidePerson(ctx.owner(), id, PersonDecisionRequest.builder().decision("accept").build());
            case REJECT -> people.decidePerson(ctx.owner(), id, PersonDecisionRequest.builder().decision("reject").build());
            case DELETE -> people.deletePerson(ctx.owner(), id);
            default -> throw TwinSource.unsupported();
        }
        return item(ctx, id.toString());
    }

    @Override
    public TwinDetailParts detail(TwinContext ctx, TwinItem item) {
        UUID id = UUID.fromString(item.node().getId().substring(kind().length() + 1));
        List<AtlasTwinRelated> related = new ArrayList<>();
        for (PersonFactEntity f : personFacts.findByCreatedByAndPersonIdAndDeletedFalseOrderByCreatedAtDesc(ctx.owner(), id)) {
            related.add(AtlasTwinRelated.builder().id("fact:" + f.getId()).kind("fact").label(TwinNodes.cut(f.getFactText(), 300))
                .relation("about_person").build());
        }
        List<AtlasTwinEvidenceItem> evidence = List.of(AtlasTwinEvidenceItem.builder().id("person:" + id).kind("text")
            .label(item.node().getLabel()).build());
        return new TwinDetailParts(evidence, null, List.of(), related);
    }
}
