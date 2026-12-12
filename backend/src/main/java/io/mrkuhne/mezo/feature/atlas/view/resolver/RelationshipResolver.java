package io.mrkuhne.mezo.feature.atlas.view.resolver;

import io.mrkuhne.mezo.api.dto.AtlasEvidencePayload;
import io.mrkuhne.mezo.api.dto.AtlasEvidencePayloadPointsInner;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasUncertainty;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResult;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlocks;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasResolveContext;
import io.mrkuhne.mezo.feature.atlas.core.block.StandardBlockPayloads;
import io.mrkuhne.mezo.feature.atlas.view.metric.MetricInfo;
import io.mrkuhne.mezo.feature.atlas.view.metric.ViewFormat;
import io.mrkuhne.mezo.feature.atlas.view.metric.ViewPeriod;
import io.mrkuhne.mezo.feature.atlas.view.service.ViewToolkit;
import io.mrkuhne.mezo.feature.companion.service.PearsonCorrelation;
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

/** {@code relationship}: two metrics on the days both have a value — the strength of the co-movement, never a cause. */
@Component
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_VIEW_SWITCH, havingValue = "true")
public class RelationshipResolver extends ScopedResolver {

    private static final int MAX_POINTS = 200;

    public RelationshipResolver(ViewToolkit kit) {
        super(kit);
    }

    @Override
    public Set<String> kinds() {
        return Set.of("relationship");
    }

    @Override
    protected AtlasBlockResult doResolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        String lang = lang(context);
        var periods = kit.props().periods();
        ViewPeriod period = kit.period(request, context, periods.defaultRelationshipDays(), periods.maxRelationshipDays());
        if (period == null) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "A időszak kezdete a vége után van.", "The period starts after it ends."));
        }
        ViewToolkit.Ask askX = kit.ask(owner, request.text("metricX").orElse(null), lang);
        if (!askX.ok()) {
            return AtlasBlockResult.refused(askX.refusal());
        }
        ViewToolkit.Ask askY = kit.ask(owner, request.text("metricY").orElse(null), lang);
        if (!askY.ok()) {
            return AtlasBlockResult.refused(askY.refusal());
        }
        MetricInfo x = askX.info();
        MetricInfo y = askY.info();
        if (x.key() == y.key()) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "Két különböző mutató kell.", "Two different metrics are needed."));
        }
        Map<LocalDate, Double> sx = kit.read(owner, x, period.from(), period.to());
        Map<LocalDate, Double> sy = kit.read(owner, y, period.from(), period.to());
        List<LocalDate> days = new ArrayList<>();
        for (LocalDate d = period.from(); !d.isAfter(period.to()); d = d.plusDays(1)) {
            if (sx.get(d) != null && sy.get(d) != null && Double.isFinite(sx.get(d)) && Double.isFinite(sy.get(d))) {
                days.add(d);
            }
        }
        double[] a = days.stream().mapToDouble(sx::get).toArray();
        double[] b = days.stream().mapToDouble(sy::get).toArray();
        int n = days.size();
        double coverage = n / (double) period.days();
        var result = PearsonCorrelation.correlate(a, b);

        List<LocalDate> shown = n > MAX_POINTS ? days.subList(n - MAX_POINTS, n) : days;
        List<AtlasEvidencePayloadPointsInner> points = new ArrayList<>();
        for (LocalDate d : shown) {
            points.add(AtlasEvidencePayloadPointsInner.builder().date(d)
                .x(BigDecimal.valueOf(sx.get(d)).setScale(2, RoundingMode.HALF_UP))
                .y(BigDecimal.valueOf(sy.get(d)).setScale(2, RoundingMode.HALF_UP)).build());
        }
        String xl = x.label(lang);
        String yl = y.label(lang);
        String effect = null;
        String statement;
        if (result.isEmpty()) {
            statement = ViewFormat.pick(lang,
                "A(z) " + xl + " és a(z) " + yl + " között nincs elég közös nap az összevetéshez (" + n + " nap).",
                "There are not enough shared days between " + xl + " and " + yl + " to compare (" + n + " days).");
        } else {
            double r = result.get().r();
            String strength = strength(Math.abs(r), lang);
            String direction = r >= 0 ? ViewFormat.pick(lang, "pozitív", "positive") : ViewFormat.pick(lang, "negatív", "negative");
            effect = strength + " " + direction + ViewFormat.pick(lang, " együttjárás", " association")
                + " (r = " + ViewFormat.fixed(r, 2, lang) + ")";
            statement = ViewFormat.pick(lang,
                "A(z) " + xl + " és a(z) " + yl + " " + n + " közös napon: " + effect + ". Ez csak együttjárás, nem magyarázat.",
                xl + " and " + yl + " over " + n + " shared days: " + effect + ". This is only a co-movement, not an explanation.");
        }
        AtlasEvidencePayload payload = AtlasEvidencePayload.builder().statement(statement).sampleSize(n)
            .coverage(BigDecimal.valueOf(coverage).setScale(2, RoundingMode.HALF_UP)).x(xl).y(yl).points(points).effect(effect).build();
        List<String> extra = new ArrayList<>(List.of("confounded"));
        if (result.isPresent() && result.get().p() > 0.05) {
            extra.add("noisy_signal");
        }
        AtlasUncertainty uncertainty = kit.rules().of(n, coverage, extra.toArray(String[]::new));
        List<AtlasEvidenceRef> evidence = List.of(kit.evidence(x, period, lang), kit.evidence(y, period, lang));
        String digest = statement + " (" + period.from() + ".." + period.to() + ", " + period.days()
            + ViewFormat.pick(lang, " nap).", " days).");
        return AtlasBlockResult.of(AtlasBlocks.of(StandardBlockPayloads.EVIDENCE, xl + " – " + yl, digest, payload, evidence, uncertainty),
            evidence, digest);
    }

    private static String strength(double absR, String lang) {
        if (absR < 0.2) {
            return ViewFormat.pick(lang, "nagyon gyenge", "very weak");
        }
        if (absR < 0.4) {
            return ViewFormat.pick(lang, "gyenge", "weak");
        }
        if (absR < 0.6) {
            return ViewFormat.pick(lang, "közepes", "moderate");
        }
        return ViewFormat.pick(lang, "erős", "strong");
    }
}
