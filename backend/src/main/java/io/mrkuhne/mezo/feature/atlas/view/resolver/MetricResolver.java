package io.mrkuhne.mezo.feature.atlas.view.resolver;

import io.mrkuhne.mezo.api.dto.AtlasDelta;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasMetricGroupPayload;
import io.mrkuhne.mezo.api.dto.AtlasMetricPayload;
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

/** {@code metric} and {@code metric_group}: a period average (or the day's value), the change and the owner's own normal. */
@Component
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_VIEW_SWITCH, havingValue = "true")
public class MetricResolver extends ScopedResolver {

    public MetricResolver(ViewToolkit kit) {
        super(kit);
    }

    @Override
    public Set<String> kinds() {
        return Set.of("metric", "metric_group");
    }

    /** One computed metric: its payload, evidence, uncertainty and the line the answering model reads. */
    record Computed(AtlasMetricPayload payload, AtlasEvidenceRef evidence, AtlasUncertainty uncertainty, String digest, String plain) {
    }

    @Override
    protected AtlasBlockResult doResolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        String lang = lang(context);
        var periods = kit.props().periods();
        ViewPeriod period = kit.period(request, context, periods.defaultMetricDays(), periods.maxMetricDays());
        if (period == null) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "A időszak kezdete a vége után van.", "The period starts after it ends."));
        }
        if ("metric".equals(request.kind())) {
            ViewToolkit.Ask ask = kit.ask(owner, request.text("metric").orElse(null), lang);
            if (!ask.ok()) {
                return AtlasBlockResult.refused(ask.refusal());
            }
            Computed c = compute(owner, ask.info(), period, lang);
            return AtlasBlockResult.of(AtlasBlocks.of(StandardBlockPayloads.METRIC, c.payload().getLabel(), c.plain(),
                c.payload(), List.of(c.evidence()), c.uncertainty()), List.of(c.evidence()), c.digest());
        }
        List<String> keys = request.texts("metrics");
        if (keys.isEmpty()) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "Nincs megadva mutató.", "No metric given."));
        }
        List<AtlasMetricPayload> payloads = new ArrayList<>();
        List<AtlasEvidenceRef> evidence = new ArrayList<>();
        List<AtlasUncertainty> uncertainties = new ArrayList<>();
        List<String> digests = new ArrayList<>();
        List<String> plains = new ArrayList<>();
        List<String> refused = new ArrayList<>();
        for (String key : keys.stream().limit(kit.props().maxMetricsPerBlock()).toList()) {
            ViewToolkit.Ask ask = kit.ask(owner, key, lang);
            if (!ask.ok()) {
                refused.add(ask.refusal());
                continue;
            }
            Computed c = compute(owner, ask.info(), period, lang);
            payloads.add(c.payload());
            evidence.add(c.evidence());
            uncertainties.add(c.uncertainty());
            digests.add(c.digest());
            plains.add(c.plain());
        }
        if (payloads.isEmpty()) {
            return AtlasBlockResult.refused(String.join(" ", refused));
        }
        AtlasMetricGroupPayload group = AtlasMetricGroupPayload.builder().metrics(payloads).build();
        String digest = String.join(" | ", digests) + (refused.isEmpty() ? "" : " | " + String.join(" ", refused));
        return AtlasBlockResult.of(AtlasBlocks.of(StandardBlockPayloads.METRIC_GROUP, null, String.join("; ", plains), group,
            evidence, kit.rules().worst(uncertainties)), evidence, digest);
    }

    Computed compute(UUID owner, MetricInfo info, ViewPeriod period, String lang) {
        int days = period.days();
        int baselineDays = kit.props().baselineDays();
        LocalDate seriesFrom = period.from().minusDays(Math.max(days, baselineDays));
        Map<LocalDate, Double> series = kit.read(owner, info, seriesFrom, period.to());
        ViewToolkit.Stat cur = kit.stat(series, period);
        ViewToolkit.Stat prev = kit.stat(series, period.previous(days));
        Baseline baseline = AtlasStats.baseline(series, period.from(), baselineDays);
        Double shown = days == 1 ? cur.latest() : cur.mean();
        String label = info.label(lang);
        String periodText = period.from() + ".." + period.to();
        String comparedTo = ViewFormat.pick(lang, "az előző " + days + " nap", "the previous " + days + " days");

        AtlasDelta delta = null;
        String deltaText = null;
        if (shown != null && prev.mean() != null && prev.n() > 0) {
            double diff = shown - prev.mean();
            boolean flat = Math.abs(diff) < Math.max(1e-9, Math.abs(prev.mean()) * 0.01);
            String dir = flat ? "flat" : diff > 0 ? "up" : "down";
            Double pct = prev.mean() == 0 ? null : diff / Math.abs(prev.mean()) * 100.0;
            String body = deltaBody(info, Math.abs(diff), lang);
            String formatted = (flat ? "±" : diff > 0 ? "+" : "−") + body;
            deltaText = formatted + (pct == null ? "" : " (" + (pct >= 0 ? "+" : "−") + ViewFormat.fixed(Math.abs(pct), 1, lang) + "%)");
            delta = AtlasDelta.builder()
                .value(BigDecimal.valueOf(diff).setScale(2, RoundingMode.HALF_UP))
                .percent(pct == null ? null : BigDecimal.valueOf(pct).setScale(1, RoundingMode.HALF_UP))
                .formatted(formatted).direction(dir).comparedTo(comparedTo).build();
        }
        String standing = "unknown";
        if (shown != null && baseline.mean().isPresent() && baseline.sd().isPresent() && baseline.n() >= 7) {
            double sdOfMean = baseline.sd().getAsDouble() / Math.sqrt(Math.max(1, days == 1 ? 1 : cur.n()));
            double mean = baseline.mean().getAsDouble();
            var z = AtlasStats.zScore(shown, mean, sdOfMean);
            if (z.isPresent()) {
                standing = z.getAsDouble() >= 1 ? "above" : z.getAsDouble() <= -1 ? "below" : "within";
            } else if (baseline.sd().getAsDouble() == 0) {
                // a perfectly steady history: any real change stands out, none is "within"
                standing = Math.abs(shown - mean) < Math.max(1e-9, Math.abs(mean) * 0.01) ? "within" : shown > mean ? "above" : "below";
            }
        }
        AtlasMetricPayload payload = AtlasMetricPayload.builder()
            .metric(info.key().name()).label(label)
            .value(ViewFormat.value(info, shown, lang))
            .delta(delta)
            .baseline(baseline.mean().isPresent() ? ViewFormat.value(info, baseline.mean().getAsDouble(), lang) : null)
            .standing(standing).from(period.from()).to(period.to()).sampleSize(cur.n()).build();
        AtlasUncertainty uncertainty = kit.uncertainty(cur);
        AtlasEvidenceRef evidence = kit.evidence(info, period, lang);

        String valueText = shown == null ? ViewFormat.DASH : ViewFormat.text(info, shown, lang);
        String dec = shown == null ? "" : " (" + ViewFormat.number(shown, lang) + ")";
        String standingText = switch (standing) {
            case "above" -> ViewFormat.pick(lang, "a saját átlagod felett", "above your own average");
            case "below" -> ViewFormat.pick(lang, "a saját átlagod alatt", "below your own average");
            case "within" -> ViewFormat.pick(lang, "a saját megszokott sávodban", "within your usual range");
            default -> ViewFormat.pick(lang, "a saját átlaghoz nincs elég adat", "not enough data for your own average");
        };
        String basis = days == 1 ? ViewFormat.pick(lang, "napi érték", "the day's value")
            : ViewFormat.pick(lang, "átlag", "average");
        String digest = label + ", " + periodText + " (" + days + ViewFormat.pick(lang, " nap", " days") + "): " + basis + " "
            + valueText + (info.form() == MetricInfo.Form.DURATION_HOURS ? dec : "")
            + (deltaText == null ? "" : ", " + ViewFormat.pick(lang, "változás ", "change ") + deltaText + " " + comparedTo)
            + ", " + cur.n() + "/" + days + ViewFormat.pick(lang, " napon van adat; ", " days have data; ") + standingText + ".";
        String plain = label + " (" + periodText + "): " + valueText + (deltaText == null ? "" : ", " + deltaText + " " + comparedTo)
            + ". " + cur.n() + "/" + days + ViewFormat.pick(lang, " nap adata.", " days of data.");
        return new Computed(payload, evidence, uncertainty, digest, plain);
    }

    private static String deltaBody(MetricInfo info, double absDiff, String lang) {
        return switch (info.form()) {
            case DURATION_HOURS, CLOCK -> ViewFormat.duration(absDiff, lang);
            case COUNT -> Math.round(absDiff) + (info.unit().isBlank() ? "" : (info.unit().startsWith("/") || info.unit().startsWith("%") ? "" : " ") + info.unit());
            case NUMBER -> ViewFormat.number(absDiff, lang) + (info.unit().isBlank() ? "" : (info.unit().startsWith("/") || info.unit().startsWith("%") ? "" : " ") + info.unit());
        };
    }
}
