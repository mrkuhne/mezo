package io.mrkuhne.mezo.feature.atlas.view.resolver;

import io.mrkuhne.mezo.api.dto.AtlasComparisonPayload;
import io.mrkuhne.mezo.api.dto.AtlasComparisonSide;
import io.mrkuhne.mezo.api.dto.AtlasDelta;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasSeries;
import io.mrkuhne.mezo.api.dto.AtlasSeriesPoint;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResult;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlocks;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasResolveContext;
import io.mrkuhne.mezo.feature.atlas.core.block.StandardBlockPayloads;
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

/** {@code comparison}: one metric in two periods. */
@Component
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_VIEW_SWITCH, havingValue = "true")
public class ComparisonResolver extends ScopedResolver {

    public ComparisonResolver(ViewToolkit kit) {
        super(kit);
    }

    @Override
    public Set<String> kinds() {
        return Set.of("comparison");
    }

    @Override
    protected AtlasBlockResult doResolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        String lang = lang(context);
        int max = kit.props().periods().maxComparisonDays();
        ViewToolkit.Ask ask = kit.ask(owner, request.text("metric").orElse(null), lang);
        if (!ask.ok()) {
            return AtlasBlockResult.refused(ask.refusal());
        }
        MetricInfo info = ask.info();
        ViewPeriod a;
        ViewPeriod b;
        String labelA;
        String labelB;
        boolean explicit = request.date("aFrom").isPresent() && request.date("aTo").isPresent()
            && request.date("bFrom").isPresent() && request.date("bTo").isPresent();
        if (explicit) {
            a = clamp(request.date("aFrom").get(), request.date("aTo").get(), max);
            b = clamp(request.date("bFrom").get(), request.date("bTo").get(), max);
            if (a == null || b == null) {
                return AtlasBlockResult.refused(ViewFormat.pick(lang, "Az egyik időszak kezdete a vége után van.",
                    "One period starts after it ends."));
            }
            labelA = a.from() + ".." + a.to();
            labelB = b.from() + ".." + b.to();
        } else {
            int days = Math.min(max, Math.max(1, request.integer("days").orElse(kit.props().periods().defaultMetricDays())));
            int compare = Math.min(max, Math.max(1, request.integer("compareDays").orElse(days)));
            a = new ViewPeriod(context.today().minusDays(days - 1L), context.today());
            b = new ViewPeriod(a.from().minusDays(compare), a.from().minusDays(1));
            labelA = ViewFormat.pick(lang, "Az elmúlt " + days + " nap", "The last " + days + " days");
            labelB = ViewFormat.pick(lang, "Előtte " + compare + " nap", "The " + compare + " days before");
        }
        LocalDate from = a.from().isBefore(b.from()) ? a.from() : b.from();
        LocalDate to = a.to().isAfter(b.to()) ? a.to() : b.to();
        Map<LocalDate, Double> data = kit.read(owner, info, from, to);
        ViewToolkit.Stat sa = kit.stat(data, a);
        ViewToolkit.Stat sb = kit.stat(data, b);

        AtlasDelta difference = null;
        String diffText = null;
        if (sa.mean() != null && sb.mean() != null) {
            double diff = sa.mean() - sb.mean();
            boolean flat = Math.abs(diff) < Math.max(1e-9, Math.abs(sb.mean()) * 0.01);
            Double pct = sb.mean() == 0 ? null : diff / Math.abs(sb.mean()) * 100.0;
            String body = switch (info.form()) {
                case DURATION_HOURS, CLOCK -> ViewFormat.duration(Math.abs(diff), lang);
                default -> ViewFormat.text(info, Math.abs(diff), lang);
            };
            String formatted = (flat ? "±" : diff > 0 ? "+" : "−") + body;
            diffText = formatted + (pct == null ? "" : " (" + (pct >= 0 ? "+" : "−") + ViewFormat.fixed(Math.abs(pct), 1, lang) + "%)");
            difference = AtlasDelta.builder().value(BigDecimal.valueOf(diff).setScale(2, RoundingMode.HALF_UP))
                .percent(pct == null ? null : BigDecimal.valueOf(pct).setScale(1, RoundingMode.HALF_UP))
                .formatted(formatted).direction(flat ? "flat" : diff > 0 ? "up" : "down").comparedTo(labelB).build();
        }
        AtlasComparisonPayload payload = AtlasComparisonPayload.builder().metric(info.key().name()).label(info.label(lang))
            .a(side(info, labelA, a, sa, lang)).b(side(info, labelB, b, sb, lang)).difference(difference)
            .series(List.of(series(info, labelA, a, data, lang), series(info, labelB, b, data, lang))).build();
        AtlasEvidenceRef refA = kit.evidence(info, a, lang);
        AtlasEvidenceRef refB = kit.evidence(info, b, lang);
        ViewToolkit.Stat weaker = sa.n() <= sb.n() ? sa : sb;
        String digest = info.label(lang) + ": " + labelA + " (" + a.from() + ".." + a.to() + ") "
            + ViewFormat.pick(lang, "átlag ", "average ") + (sa.mean() == null ? ViewFormat.DASH : ViewFormat.text(info, sa.mean(), lang))
            + " [" + sa.n() + "/" + sa.days() + "], " + labelB + " (" + b.from() + ".." + b.to() + ") "
            + ViewFormat.pick(lang, "átlag ", "average ") + (sb.mean() == null ? ViewFormat.DASH : ViewFormat.text(info, sb.mean(), lang))
            + " [" + sb.n() + "/" + sb.days() + "]" + (diffText == null ? "." : ", " + ViewFormat.pick(lang, "különbség ", "difference ") + diffText + ".");
        return AtlasBlockResult.of(AtlasBlocks.of(StandardBlockPayloads.COMPARISON, info.label(lang),
            SeriesResolver.clip(digest, 1100), payload, List.of(refA, refB), kit.uncertainty(weaker)), List.of(refA, refB), digest);
    }

    private static ViewPeriod clamp(LocalDate from, LocalDate to, int max) {
        if (from.isAfter(to)) {
            return null;
        }
        ViewPeriod p = new ViewPeriod(from, to);
        return p.days() > max ? new ViewPeriod(to.minusDays(max - 1L), to) : p;
    }

    private AtlasComparisonSide side(MetricInfo info, String label, ViewPeriod p, ViewToolkit.Stat s, String lang) {
        return AtlasComparisonSide.builder().label(label).from(p.from()).to(p.to())
            .value(ViewFormat.value(info, s.mean(), lang)).sampleSize(s.n()).build();
    }

    private AtlasSeries series(MetricInfo info, String label, ViewPeriod p, Map<LocalDate, Double> data, String lang) {
        List<AtlasSeriesPoint> points = new ArrayList<>();
        for (LocalDate d = p.from(); !d.isAfter(p.to()); d = d.plusDays(1)) {
            Double v = data.get(d);
            AtlasSeriesPoint.AtlasSeriesPointBuilder pt = AtlasSeriesPoint.builder().date(d);
            if (v != null && Double.isFinite(v)) {
                pt.value(BigDecimal.valueOf(v).setScale(2, RoundingMode.HALF_UP));
            }
            points.add(pt.build());
        }
        return AtlasSeries.builder().metric(info.key().name()).label(label.length() > 80 ? label.substring(0, 80) : label)
            .unit(info.unit().isBlank() ? null : info.unit()).points(points).build();
    }
}
