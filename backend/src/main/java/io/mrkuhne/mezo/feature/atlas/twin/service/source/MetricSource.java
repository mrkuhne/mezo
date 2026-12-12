package io.mrkuhne.mezo.feature.atlas.twin.service.source;

import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasTwinEvidenceItem;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.core.stats.AtlasStats;
import io.mrkuhne.mezo.feature.atlas.core.stats.Baseline;
import io.mrkuhne.mezo.feature.atlas.core.stats.UncertaintyRules;
import io.mrkuhne.mezo.feature.atlas.twin.TwinCategory;
import io.mrkuhne.mezo.feature.atlas.twin.TwinContext;
import io.mrkuhne.mezo.feature.atlas.twin.TwinDetailParts;
import io.mrkuhne.mezo.feature.atlas.twin.TwinDomains;
import io.mrkuhne.mezo.feature.atlas.twin.TwinEvidence;
import io.mrkuhne.mezo.feature.atlas.twin.TwinItem;
import io.mrkuhne.mezo.feature.atlas.twin.TwinNodes;
import io.mrkuhne.mezo.feature.atlas.twin.TwinSource;
import io.mrkuhne.mezo.feature.atlas.twin.config.TwinProperties;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.feature.companion.service.MetricSeriesService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * The owner's own normal: a compact set of measured metrics with the baseline of his last days
 * ({@link AtlasStats#baseline}) — nothing a model said, nothing invented; a metric without data is not listed.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_TWIN_SWITCH, FeaturesConfiguration.COMPANION_SWITCH}, havingValue = "true")
public class MetricSource implements TwinSource {

    public static final String STORE = "metric_series";
    private static final Locale HU = Locale.forLanguageTag("hu");

    private final MetricSeriesService series;
    private final UncertaintyRules uncertaintyRules;
    private final TwinProperties properties;

    @Override
    public String kind() {
        return "metric";
    }

    private List<MetricKey> keys() {
        List<MetricKey> out = new ArrayList<>();
        for (String name : properties.baselineMetrics()) {
            try {
                out.add(MetricKey.valueOf(name));
            } catch (IllegalArgumentException ignored) {
                // a name that is not a MetricKey is ignored (documented in application.yml)
            }
        }
        return out;
    }

    @Override
    public List<TwinItem> items(TwinContext ctx) {
        return keys().stream().map(k -> build(ctx, k)).flatMap(Optional::stream).toList();
    }

    @Override
    public Optional<TwinItem> item(TwinContext ctx, String localId) {
        return keys().stream().filter(k -> k.name().equals(localId)).findFirst().flatMap(k -> build(ctx, k));
    }

    private Baseline baseline(TwinContext ctx, MetricKey key) {
        LocalDate from = ctx.today().minusDays(properties.baselineDays());
        return AtlasStats.baseline(series.series(ctx.owner(), key, from, ctx.today().minusDays(1)), ctx.today(), properties.baselineDays());
    }

    private Optional<TwinItem> build(TwinContext ctx, MetricKey key) {
        Baseline b = baseline(ctx, key);
        if (b.n() == 0 || b.mean().isEmpty()) {
            return Optional.empty();
        }
        String name = ctx.hu() ? key.labelHu() : key.name().toLowerCase(Locale.ROOT).replace('_', ' ');
        Locale locale = ctx.hu() ? HU : Locale.ROOT;
        String label = ctx.t("Szokásos ", "Usual ") + name + ": " + String.format(locale, "%.1f", b.mean().getAsDouble());
        String spread = b.sd().isPresent() ? ctx.t(", szórás ", ", spread ") + String.format(locale, "%.1f", b.sd().getAsDouble()) : "";
        String detail = ctx.t("Az elmúlt " + properties.baselineDays() + " nap átlaga, " + b.n() + " nap adatából" + spread
                + " (lefedettség " + Math.round(b.coverage() * 100) + "%).",
            "Average of the last " + properties.baselineDays() + " days, from " + b.n() + " days of data" + spread
                + " (coverage " + Math.round(b.coverage() * 100) + "%).");
        AtlasEvidenceRef ref = EvidenceRefs.metric(key, b.from(), b.to(), name);
        return Optional.of(TwinNodes.node(kind(), key.name(), TwinCategory.MEASURED, label, STORE).detail(detail)
            .provenance(TwinNodes.provenance("measured", STORE + ":" + key.name(), ctx.now(), null, null, "unconfirmed", null))
            .uncertainty(uncertaintyRules.of(b.n(), b.coverage())).evidence(List.of(ref)).domains(TwinDomains.ofMetric(key)).build());
    }

    @Override
    public TwinDetailParts detail(TwinContext ctx, TwinItem item) {
        MetricKey key = MetricKey.valueOf(item.node().getId().substring("metric:".length()));
        Baseline b = baseline(ctx, key);
        Map<String, String> numbers = new LinkedHashMap<>();
        b.mean().ifPresent(m -> numbers.put("mean", String.format(Locale.ROOT, "%.2f", m)));
        b.sd().ifPresent(s -> numbers.put("sd", String.format(Locale.ROOT, "%.2f", s)));
        numbers.put("n", String.valueOf(b.n()));
        numbers.put("coverage", String.format(Locale.ROOT, "%.2f", b.coverage()));
        numbers.put("from", String.valueOf(b.from()));
        numbers.put("to", String.valueOf(b.to()));
        AtlasEvidenceRef ref = item.node().getEvidenceRefs().getFirst();
        AtlasTwinEvidenceItem stat = TwinEvidence.statistic(ref.getId() + ":baseline", ctx.t("A saját alapvonalad", "Your own baseline"), numbers);
        stat.setEvidenceRef(ref);
        return new TwinDetailParts(List.of(stat), null, List.of(), List.of());
    }
}
