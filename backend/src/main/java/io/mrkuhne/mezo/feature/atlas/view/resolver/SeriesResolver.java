package io.mrkuhne.mezo.feature.atlas.view.resolver;

import io.mrkuhne.mezo.api.dto.AtlasDistributionPayload;
import io.mrkuhne.mezo.api.dto.AtlasDistributionPayloadBucketsInner;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasSeries;
import io.mrkuhne.mezo.api.dto.AtlasSeriesPoint;
import io.mrkuhne.mezo.api.dto.AtlasTimeSeriesPayload;
import io.mrkuhne.mezo.api.dto.AtlasUncertainty;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResult;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlocks;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasResolveContext;
import io.mrkuhne.mezo.feature.atlas.core.block.StandardBlockPayloads;
import io.mrkuhne.mezo.feature.atlas.core.stats.AtlasStats;
import io.mrkuhne.mezo.feature.atlas.core.stats.Baseline;
import io.mrkuhne.mezo.feature.atlas.view.metric.MetricInfo;
import io.mrkuhne.mezo.feature.atlas.view.metric.ViewFormat;
import io.mrkuhne.mezo.feature.atlas.view.metric.ViewPeriod;
import io.mrkuhne.mezo.feature.atlas.view.service.ViewToolkit;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/** {@code time_series} (gaps stay gaps) and {@code distribution}. */
@Component
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_VIEW_SWITCH, havingValue = "true")
public class SeriesResolver extends ScopedResolver {

    private static final int BUCKETS = 5;

    public SeriesResolver(ViewToolkit kit) {
        super(kit);
    }

    @Override
    public Set<String> kinds() {
        return Set.of("time_series", "distribution");
    }

    @Override
    protected AtlasBlockResult doResolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        return "time_series".equals(request.kind()) ? timeSeries(owner, request, context) : distribution(owner, request, context);
    }

    private AtlasBlockResult timeSeries(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        String lang = lang(context);
        var periods = kit.props().periods();
        ViewPeriod period = kit.period(request, context, periods.defaultSeriesDays(), periods.maxSeriesDays());
        if (period == null) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "A időszak kezdete a vége után van.", "The period starts after it ends."));
        }
        List<MetricInfo> infos = new ArrayList<>();
        for (String key : List.of("metric", "metric2")) {
            if (request.text(key).isEmpty()) {
                continue;
            }
            ViewToolkit.Ask ask = kit.ask(owner, request.text(key).get(), lang);
            if (!ask.ok()) {
                return AtlasBlockResult.refused(ask.refusal());
            }
            infos.add(ask.info());
        }
        if (infos.isEmpty()) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "Hiányzik a mutató neve.", "The metric name is missing."));
        }
        List<AtlasSeries> series = new ArrayList<>();
        List<AtlasEvidenceRef> evidence = new ArrayList<>();
        List<AtlasUncertainty> uncertainties = new ArrayList<>();
        List<String> digests = new ArrayList<>();
        BigDecimal baseline = null;
        for (int i = 0; i < infos.size(); i++) {
            MetricInfo info = infos.get(i);
            int baselineDays = kit.props().baselineDays();
            Map<LocalDate, Double> data = kit.read(owner, info, period.from().minusDays(i == 0 ? baselineDays : 0), period.to());
            ViewToolkit.Stat stat = kit.stat(data, period);
            List<AtlasSeriesPoint> points = new ArrayList<>();
            LocalDate minDay = null;
            LocalDate maxDay = null;
            for (LocalDate d = period.from(); !d.isAfter(period.to()); d = d.plusDays(1)) {
                Double v = data.get(d);
                AtlasSeriesPoint.AtlasSeriesPointBuilder point = AtlasSeriesPoint.builder().date(d);
                if (v != null && Double.isFinite(v)) {
                    point.value(BigDecimal.valueOf(v).setScale(2, RoundingMode.HALF_UP));
                    if (minDay == null || v < data.get(minDay)) {
                        minDay = d;
                    }
                    if (maxDay == null || v > data.get(maxDay)) {
                        maxDay = d;
                    }
                }
                points.add(point.build());
            }
            if (i == 0) {
                Baseline b = AtlasStats.baseline(data, period.from(), baselineDays);
                baseline = b.mean().isPresent() && b.n() >= 7
                    ? BigDecimal.valueOf(b.mean().getAsDouble()).setScale(2, RoundingMode.HALF_UP) : null;
            }
            series.add(AtlasSeries.builder().metric(info.key().name()).label(info.label(lang))
                .unit(info.unit().isBlank() ? null : info.unit()).points(points).build());
            evidence.add(kit.evidence(info, period, lang));
            uncertainties.add(kit.uncertainty(stat));
            digests.add(info.label(lang) + ", " + period.from() + ".." + period.to() + ": " + stat.n() + "/" + stat.days()
                + ViewFormat.pick(lang, " napon van adat", " days have data")
                + (stat.n() == 0 ? "." : ", " + ViewFormat.pick(lang, "átlag ", "average ") + ViewFormat.text(info, stat.mean(), lang)
                + ", " + ViewFormat.pick(lang, "legkisebb ", "lowest ") + ViewFormat.text(info, data.get(minDay), lang) + " (" + minDay + ")"
                + ", " + ViewFormat.pick(lang, "legnagyobb ", "highest ") + ViewFormat.text(info, data.get(maxDay), lang) + " (" + maxDay + ")"
                + ", " + ViewFormat.pick(lang, "legutóbbi ", "latest ") + ViewFormat.text(info, stat.latest(), lang) + "."));
        }
        AtlasTimeSeriesPayload payload = AtlasTimeSeriesPayload.builder().from(period.from()).to(period.to())
            .series(series).baseline(baseline).build();
        String plain = String.join(" ", digests);
        AtlasUncertainty uncertainty = kit.rules().worst(uncertainties);
        String title = String.join(" / ", infos.stream().map(i -> i.label(lang)).toList());
        return AtlasBlockResult.of(AtlasBlocks.of(StandardBlockPayloads.TIME_SERIES, title, clip(plain, 1100), payload,
            evidence, uncertainty), evidence, String.join(" | ", digests));
    }

    private AtlasBlockResult distribution(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        String lang = lang(context);
        var periods = kit.props().periods();
        ViewPeriod period = kit.period(request, context, periods.defaultDistributionDays(), periods.maxDistributionDays());
        if (period == null) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "A időszak kezdete a vége után van.", "The period starts after it ends."));
        }
        ViewToolkit.Ask ask = kit.ask(owner, request.text("metric").orElse(null), lang);
        if (!ask.ok()) {
            return AtlasBlockResult.refused(ask.refusal());
        }
        MetricInfo info = ask.info();
        ViewToolkit.Stat stat = kit.stat(kit.read(owner, info, period.from(), period.to()), period);
        List<AtlasDistributionPayloadBucketsInner> buckets = new ArrayList<>();
        AtlasDistributionPayload.AtlasDistributionPayloadBuilder payload = AtlasDistributionPayload.builder()
            .metric(info.key().name()).label(info.label(lang)).unit(info.unit().isBlank() ? null : info.unit()).sampleSize(stat.n());
        String range = "";
        if (stat.n() > 0) {
            double min = stat.values().stream().mapToDouble(Double::doubleValue).min().orElse(0);
            double max = stat.values().stream().mapToDouble(Double::doubleValue).max().orElse(0);
            int count = max == min ? 1 : BUCKETS;
            double width = (max - min) / count;
            int[] counts = new int[count];
            for (double v : stat.values()) {
                int idx = width == 0 ? 0 : Math.min(count - 1, (int) ((v - min) / width));
                counts[idx]++;
            }
            for (int i = 0; i < count; i++) {
                double lo = min + i * width;
                double hi = i == count - 1 ? max : min + (i + 1) * width;
                buckets.add(AtlasDistributionPayloadBucketsInner.builder()
                    .label(ViewFormat.bare(info, lo, lang) + (width == 0 ? "" : "–" + ViewFormat.bare(info, hi, lang)))
                    .from(BigDecimal.valueOf(lo).setScale(2, RoundingMode.HALF_UP))
                    .to(BigDecimal.valueOf(hi).setScale(2, RoundingMode.HALF_UP)).count(counts[i]).build());
            }
            double median = AtlasStats.median(stat.values()).orElse(min);
            payload.median(ViewFormat.value(info, median, lang));
            range = ViewFormat.pick(lang, "középérték (medián) ", "median ") + ViewFormat.text(info, median, lang) + ", "
                + ViewFormat.pick(lang, "legkisebb ", "lowest ") + ViewFormat.text(info, min, lang) + ", "
                + ViewFormat.pick(lang, "legnagyobb ", "highest ") + ViewFormat.text(info, max, lang) + ". ";
        }
        AtlasDistributionPayload body = payload.buckets(buckets).build();
        AtlasEvidenceRef ref = kit.evidence(info, period, lang);
        String digest = info.label(lang) + ", " + period.from() + ".." + period.to() + ": " + stat.n() + "/" + stat.days()
            + ViewFormat.pick(lang, " napon van adat. ", " days have data. ") + range;
        return AtlasBlockResult.of(AtlasBlocks.of(StandardBlockPayloads.DISTRIBUTION, info.label(lang), clip(digest, 1100), body,
            List.of(ref), kit.uncertainty(stat)), List.of(ref), digest);
    }

    static String clip(String s, int max) {
        return s.length() <= max ? s : s.substring(0, max);
    }
}
