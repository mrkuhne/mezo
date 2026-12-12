package io.mrkuhne.mezo.feature.atlas.experiment.service;

import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasExperiment;
import io.mrkuhne.mezo.api.dto.AtlasExperimentAdherence;
import io.mrkuhne.mezo.api.dto.AtlasExperimentMetric;
import io.mrkuhne.mezo.api.dto.AtlasExperimentPeriod;
import io.mrkuhne.mezo.api.dto.AtlasPeriod;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.experiment.MetricLabels;
import io.mrkuhne.mezo.feature.atlas.experiment.entity.AtlasExperimentEntity;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.ArrayList;
import java.util.List;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/** Builds the wire {@link AtlasExperiment} of an Atlas experiment (with its computed result) or of one another feature owns. */
@Service
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_EXPERIMENT_SWITCH, FeaturesConfiguration.COMPANION_SWITCH},
    havingValue = "true")
public class ExperimentAssembler {

    public AtlasExperiment toDto(ExperimentResultService.Computed c) {
        AtlasExperimentEntity e = c.experiment();
        String lang = c.language();
        List<AtlasEvidenceRef> evidence = new ArrayList<>();
        evidence.add(EvidenceRefs.experiment(e.getId(), cut(e.getTitle(), 200)));
        if (e.getSourcePatternId() != null) {
            evidence.add(EvidenceRefs.pattern(e.getSourcePatternId(), "en".equals(lang) ? "The discovery it tests" : "A vizsgált felfedezés"));
        }
        String primary = e.getMetrics().primary();
        return AtlasExperiment.builder()
            .id(e.getId())
            .source(ExperimentCatalogService.SOURCE_ATLAS)
            .title(e.getTitle())
            .hypothesis(e.getHypothesis())
            .goal(e.getGoal())
            .protocol(e.getProtocol())
            .metrics(new ArrayList<>(e.getMetrics().itemsOrEmpty().stream().map(m -> AtlasExperimentMetric.builder()
                .metric(m.metric()).label(MetricLabels.parse(m.metric()).map(k -> MetricLabels.of(k, lang)).orElse(m.metric()))
                .primary(m.metric().equals(primary)).build()).toList()))
            .expectedDirection(e.getExpectedDirection())
            .status(c.status())
            .baseline(AtlasPeriod.builder().from(c.baselineFrom()).to(c.baselineTo()).build())
            .period(AtlasExperimentPeriod.builder().from(e.from()).to(e.to()).plannedDays(e.windowDays()).build())
            .adherence(AtlasExperimentAdherence.builder().followedDays(c.followedDays()).observedDays(c.passedDays())
                .share(BigDecimal.valueOf(Math.min(1.0, c.adherence())).setScale(2, RoundingMode.HALF_UP)).build())
            .dataQuality(c.dataQuality())
            .overlapsWith(new ArrayList<>(c.overlaps()))
            .verdict(c.verdict())
            .decision(e.getDecision())
            .followUp(e.getFollowUp())
            .sourceDiscoveryId(e.getSourcePatternId())
            .evidenceRefs(evidence)
            .editable(true)
            .build();
    }

    public AtlasExperiment toDto(ExperimentCatalogService.Foreign f, String lang) {
        List<AtlasEvidenceRef> evidence = new ArrayList<>();
        if (f.sourcePatternId() != null) {
            evidence.add(EvidenceRefs.pattern(f.sourcePatternId(), "en".equals(lang) ? "The discovery it tests" : "A vizsgált felfedezés"));
        }
        AtlasExperiment.AtlasExperimentBuilder b = AtlasExperiment.builder()
            .id(f.id())
            .source(f.source())
            .title(f.title())
            .hypothesis(cut(f.hypothesis(), 400))
            .protocol(cut(f.protocol(), 600))
            .metrics(new ArrayList<>(f.metrics().stream().map(m -> AtlasExperimentMetric.builder().metric(m)
                .label(MetricLabels.parse(m).map(k -> MetricLabels.of(k, lang)).orElse(m)).primary(false).build()).toList()))
            .status(f.status())
            .verdict(f.verdict())
            .decision(f.decision())
            .sourceDiscoveryId(f.sourcePatternId())
            .evidenceRefs(evidence)
            .editable(false);
        if (f.from() != null && f.to() != null) {
            b.period(AtlasExperimentPeriod.builder().from(f.from()).to(f.to()).plannedDays(f.plannedDays()).build());
        }
        return b.build();
    }

    private static String cut(String s, int max) {
        return s == null ? "" : s.length() <= max ? s : s.substring(0, max - 1) + "…";
    }
}
