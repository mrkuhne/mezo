package io.mrkuhne.mezo.feature.atlas.discovery.service;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.api.dto.AtlasDiscovery;
import io.mrkuhne.mezo.api.dto.AtlasEvidencePayload;
import io.mrkuhne.mezo.api.dto.AtlasEvidencePayloadPointsInner;
import io.mrkuhne.mezo.api.dto.AtlasInsightPayload;
import io.mrkuhne.mezo.api.dto.AtlasResponse;
import io.mrkuhne.mezo.api.dto.AtlasSeries;
import io.mrkuhne.mezo.api.dto.AtlasSeriesPoint;
import io.mrkuhne.mezo.api.dto.AtlasTimeSeriesPayload;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceBag;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlocks;
import io.mrkuhne.mezo.feature.atlas.core.block.StandardBlockPayloads;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasBlockComposer;
import io.mrkuhne.mezo.feature.atlas.experiment.MetricLabels;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.ArrayList;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/** The typed blocks of a discovery: the paired day points (evidence), both variables over time, and the insight itself. */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_DISCOVERY_SWITCH, FeaturesConfiguration.COMPANION_SWITCH},
    havingValue = "true")
public class DiscoveryViewService {

    private final ObjectProvider<AtlasBlockComposer> composer;

    public AtlasResponse view(DiscoveryService.Built built, String lang) {
        AtlasDiscovery d = built.discovery();
        DiscoveryStatsService.Fit fit = built.fit();
        String xLabel = MetricLabels.of(fit.x(), lang);
        String yLabel = MetricLabels.of(fit.y(), lang);
        boolean en = "en".equals(lang);
        EvidenceBag bag = new EvidenceBag();
        d.getEvidenceRefs().forEach(bag::add);

        List<AtlasEvidencePayloadPointsInner> points = new ArrayList<>();
        List<AtlasSeriesPoint> xPoints = new ArrayList<>();
        List<AtlasSeriesPoint> yPoints = new ArrayList<>();
        for (DiscoveryStatsService.Aligned a : fit.points()) {
            points.add(AtlasEvidencePayloadPointsInner.builder().date(a.day()).x(dec(a.x())).y(dec(a.y())).build());
            xPoints.add(AtlasSeriesPoint.builder().date(a.day()).value(dec(a.x())).build());
            yPoints.add(AtlasSeriesPoint.builder().date(a.day().plusDays(fit.lag())).value(dec(a.y())).build());
        }
        AtlasEvidencePayload evidence = AtlasEvidencePayload.builder()
            .statement(d.getStatement()).sampleSize(fit.n()).coverage(d.getCoverage()).x(xLabel).y(yLabel).points(points)
            .effect(("cliffs_delta".equals(fit.measure()) ? "delta = " : "r = ") + d.getEffect().getValue().toPlainString())
            .build();
        AtlasTimeSeriesPayload series = AtlasTimeSeriesPayload.builder().from(fit.from()).to(fit.to().plusDays(fit.lag()))
            .series(List.of(
                AtlasSeries.builder().metric(fit.x().wireKey()).label(xLabel).points(xPoints).build(),
                AtlasSeries.builder().metric(fit.y().wireKey()).label(yLabel).points(yPoints).build()))
            .build();
        AtlasInsightPayload insight = AtlasInsightPayload.builder().text(d.getStatement()).basis("statistical").build();

        String fallback = d.getStatement();
        List<AtlasBlock> blocks = List.of(
            AtlasBlocks.of(StandardBlockPayloads.INSIGHT, cut(d.getTitle(), 120), fallback, insight, bag.all(), d.getUncertainty()),
            AtlasBlocks.of(StandardBlockPayloads.EVIDENCE, en ? "The days behind it" : "A mögötte álló napok", fallback, evidence,
                bag.all(), d.getUncertainty()),
            AtlasBlocks.of(StandardBlockPayloads.TIME_SERIES, xLabel + " / " + yLabel, fallback, series, bag.all(), d.getUncertainty()));
        return composer.getObject().wrap(blocks, bag.all());
    }

    private static BigDecimal dec(double v) {
        return BigDecimal.valueOf(v).setScale(3, RoundingMode.HALF_UP);
    }

    private static String cut(String s, int max) {
        return s == null ? "" : s.length() <= max ? s : s.substring(0, max - 1) + "…";
    }
}
