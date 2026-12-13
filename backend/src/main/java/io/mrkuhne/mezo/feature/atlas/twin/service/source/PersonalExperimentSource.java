package io.mrkuhne.mezo.feature.atlas.twin.service.source;

import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.experiment.service.ExperimentPeriodReader;
import io.mrkuhne.mezo.feature.atlas.experiment.service.ExperimentPeriodReader.Known;
import io.mrkuhne.mezo.feature.atlas.twin.TwinCategory;
import io.mrkuhne.mezo.feature.atlas.twin.TwinContext;
import io.mrkuhne.mezo.feature.atlas.twin.TwinDomains;
import io.mrkuhne.mezo.feature.atlas.twin.TwinItem;
import io.mrkuhne.mezo.feature.atlas.twin.TwinNodes;
import io.mrkuhne.mezo.feature.atlas.twin.TwinSource;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * The owner's personal experiments (the Atlas experiment store) as twin nodes, so what he is testing, what a finished
 * test showed and what he decided is part of the one picture. Read-only here: every action on an experiment belongs to
 * the experiment screen. It shares the {@code experiment} kind with {@link ExperimentSource}; the ids are UUIDs of two
 * different stores and cannot collide. Without the experiment capability the source lists nothing (mezo-r36n9.420).
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_TWIN_SWITCH, FeaturesConfiguration.COMPANION_SWITCH}, havingValue = "true")
public class PersonalExperimentSource implements TwinSource {

    public static final String STORE = "atlas_experiment";

    private final ObjectProvider<ExperimentPeriodReader> experiments;

    @Override
    public String kind() {
        return EvidenceRefs.EXPERIMENT;
    }

    @Override
    public List<TwinItem> items(TwinContext ctx) {
        ExperimentPeriodReader reader = experiments.getIfAvailable();
        return reader == null ? List.of() : reader.known(ctx.owner()).stream().map(e -> toItem(ctx, e)).toList();
    }

    @Override
    public Optional<TwinItem> item(TwinContext ctx, String localId) {
        ExperimentPeriodReader reader = experiments.getIfAvailable();
        return reader == null ? Optional.empty()
            : FactSource.parse(localId).flatMap(id -> reader.known(ctx.owner(), id)).map(e -> toItem(ctx, e));
    }

    TwinItem toItem(TwinContext ctx, Known e) {
        boolean aborted = "aborted".equals(e.state());
        boolean completed = "completed".equals(e.state());
        boolean kept = "keep".equals(e.decision());
        boolean dropped = "drop".equals(e.decision());
        boolean retired = aborted || dropped;
        String category = retired ? TwinCategory.RETIRED : completed
            ? (kept ? TwinCategory.CONFIRMED_INSIGHT : TwinCategory.STATISTICAL_OBSERVATION) : TwinCategory.HYPOTHESIS;
        String source = retired ? "retired" : kept ? "user_confirmed" : completed ? "statistical" : "user_stated";
        String confirmation = retired ? "rejected" : completed && !kept ? "unconfirmed" : "confirmed";
        List<String> parts = new ArrayList<>();
        if (e.hypothesis() != null && !e.hypothesis().isBlank()) {
            parts.add(e.hypothesis().strip());
        }
        parts.add(ctx.t("Időszak: ", "Period: ") + e.from() + " – " + e.to() + ".");
        if (e.verdict() != null) {
            parts.add(ctx.t("Eredmény: ", "Result: ") + verdict(ctx, e.verdict()) + ".");
        }
        List<AtlasEvidenceRef> refs = new ArrayList<>();
        refs.add(EvidenceRefs.experiment(e.id(), e.title()));
        if (e.sourcePatternId() != null) {
            refs.add(EvidenceRefs.pattern(e.sourcePatternId(), e.title()));
        }
        return TwinNodes.node(kind(), e.id().toString(), category, e.title(), STORE)
            .detail(TwinNodes.cut(String.join(" ", parts), 1000)).status(e.state())
            .retiredReason(aborted ? "aborted" : dropped ? "dropped" : null)
            .provenance(TwinNodes.provenance(source, STORE, e.createdAt(), e.decidedAt(),
                "running".equals(e.state()) ? TwinNodes.endOfDay(e.to(), ctx.zone()) : null, confirmation, null))
            .evidence(refs).updatedAt(e.decidedAt()).domains(TwinDomains.ofSeries(e.metrics().toArray(String[]::new))).build();
    }

    private static String verdict(TwinContext ctx, String verdict) {
        return switch (verdict) {
            case "supported" -> ctx.t("a mért irány a várt volt", "the measured direction was the expected one");
            case "not_supported" -> ctx.t("a mérés nem a várt irányba mozdult", "the measurement did not move the expected way");
            case "no_change" -> ctx.t("nem látszott változás", "no change showed");
            case "insufficient_data" -> ctx.t("kevés volt az adat", "there was too little data");
            case "not_followed" -> ctx.t("a protokollt kevés napon követted", "the protocol was followed on too few days");
            default -> ctx.t("nem dönthető el", "it cannot be decided");
        };
    }
}
