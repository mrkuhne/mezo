package io.mrkuhne.mezo.feature.atlas.view.service;

import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasUncertainty;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasResolveContext;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.atlas.core.stats.UncertaintyRules;
import io.mrkuhne.mezo.feature.atlas.view.config.ViewProperties;
import io.mrkuhne.mezo.feature.atlas.view.metric.MetricInfo;
import io.mrkuhne.mezo.feature.atlas.view.metric.MetricInfos;
import io.mrkuhne.mezo.feature.atlas.view.metric.ViewFormat;
import io.mrkuhne.mezo.feature.atlas.view.metric.ViewPeriod;
import io.mrkuhne.mezo.feature.companion.service.MetricSeriesService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/** What every data resolver needs: a metric lookup that honours data use, series reads, period statistics. */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_VIEW_SWITCH, havingValue = "true")
public class ViewToolkit {

    private final ViewScope scope;
    private final ObjectProvider<MetricSeriesService> series;
    private final AtlasDataUseService dataUse;
    private final UncertaintyRules uncertaintyRules;
    private final ViewProperties properties;

    public ViewScope scope() {
        return scope;
    }

    public ViewProperties props() {
        return properties;
    }

    /** A metric the owner may ask for, or the reason it cannot be shown. */
    public record Ask(MetricInfo info, String refusal) {
        public boolean ok() {
            return info != null;
        }
    }

    public Ask ask(UUID owner, String key, String language) {
        if (key == null || key.isBlank()) {
            return new Ask(null, ViewFormat.pick(language, "Hiányzik a mutató neve.", "The metric name is missing."));
        }
        MetricInfo info = MetricInfos.parse(key).orElse(null);
        if (info == null) {
            return new Ask(null, ViewFormat.pick(language, "Ismeretlen mutató: " + clip(key) + ".",
                "Unknown metric: " + clip(key) + "."));
        }
        if (!dataUse.allowed(owner, info.domain())) {
            return new Ask(null, ViewFormat.pick(language,
                "A(z) " + domainHu(info.domain()) + " adatai ki vannak kapcsolva, ezért ez nem mutatható.",
                "The " + info.domain() + " data is switched off, so this cannot be shown."));
        }
        if (series.getIfAvailable() == null) {
            return new Ask(null, ViewFormat.pick(language, "Az adatok most nem érhetők el.", "The data is not available right now."));
        }
        return new Ask(info, null);
    }

    /** False when the series source is not on this server (the companion is switched off). */
    public boolean seriesAvailable() {
        return series.getIfAvailable() != null;
    }

    public Map<LocalDate, Double> read(UUID owner, MetricInfo info, LocalDate from, LocalDate to) {
        MetricSeriesService service = series.getIfAvailable();
        return service == null ? Map.of() : service.series(owner, info.key(), from, to);
    }

    /** Readings of one period: how many days had a value, the share, the mean and the latest value. */
    public record Stat(int n, int days, double coverage, Double mean, Double latest, List<Double> values) {
    }

    public Stat stat(Map<LocalDate, Double> series, ViewPeriod period) {
        List<Double> values = new ArrayList<>();
        Double latest = null;
        for (LocalDate d = period.from(); !d.isAfter(period.to()); d = d.plusDays(1)) {
            Double v = series.get(d);
            if (v != null && Double.isFinite(v)) {
                values.add(v);
                latest = v;
            }
        }
        int days = period.days();
        Double mean = values.isEmpty() ? null : values.stream().mapToDouble(Double::doubleValue).average().orElse(0);
        return new Stat(values.size(), days, days == 0 ? 0 : values.size() / (double) days, mean, latest, values);
    }

    public AtlasUncertainty uncertainty(Stat stat, String... extra) {
        return uncertaintyRules.of(stat.n(), stat.coverage(), extra);
    }

    public UncertaintyRules rules() {
        return uncertaintyRules;
    }

    public AtlasEvidenceRef evidence(MetricInfo info, ViewPeriod period, String language) {
        return EvidenceRefs.metric(info.key(), period.from(), period.to(), info.label(language));
    }

    public ViewPeriod period(AtlasBlockRequest request, AtlasResolveContext ctx, int defaultDays, int max) {
        return ViewPeriod.of(request, ctx, defaultDays, max).orElse(null);
    }

    public static String domainHu(String domain) {
        return switch (domain) {
            case "sleep" -> "alvás";
            case "recovery" -> "regeneráció";
            case "training" -> "edzés";
            case "nutrition" -> "táplálkozás";
            case "body" -> "test";
            case "mood" -> "hangulat";
            case "habits" -> "szokás";
            case "journal" -> "napló";
            case "people" -> "emberek";
            default -> domain;
        };
    }

    private static String clip(String s) {
        String t = s.strip().replaceAll("[\\r\\n\\t]", " ");
        return t.length() > 40 ? t.substring(0, 40) : t;
    }
}
