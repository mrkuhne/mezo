package io.mrkuhne.mezo.feature.atlas.view.resolver;

import io.mrkuhne.mezo.api.dto.AtlasDataTablePayload;
import io.mrkuhne.mezo.api.dto.AtlasDataTablePayloadColumnsInner;
import io.mrkuhne.mezo.api.dto.AtlasDataTablePayloadRowsInner;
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
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/** {@code data_table}: one row per day, one column per metric. */
@Component
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_VIEW_SWITCH, havingValue = "true")
public class TableResolver extends ScopedResolver {

    public TableResolver(ViewToolkit kit) {
        super(kit);
    }

    @Override
    public Set<String> kinds() {
        return Set.of("data_table");
    }

    @Override
    protected AtlasBlockResult doResolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        String lang = lang(context);
        var periods = kit.props().periods();
        ViewPeriod period = kit.period(request, context, Math.min(7, periods.maxTableDays()), periods.maxTableDays());
        if (period == null) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "A időszak kezdete a vége után van.", "The period starts after it ends."));
        }
        List<String> keys = request.texts("metrics");
        if (keys.isEmpty()) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "Nincs megadva mutató.", "No metric given."));
        }
        List<MetricInfo> infos = new ArrayList<>();
        List<String> refused = new ArrayList<>();
        for (String key : keys.stream().limit(kit.props().maxMetricsPerBlock()).toList()) {
            ViewToolkit.Ask ask = kit.ask(owner, key, lang);
            if (ask.ok()) {
                infos.add(ask.info());
            } else {
                refused.add(ask.refusal());
            }
        }
        if (infos.isEmpty()) {
            return AtlasBlockResult.refused(String.join(" ", refused));
        }
        List<AtlasDataTablePayloadColumnsInner> columns = new ArrayList<>();
        columns.add(AtlasDataTablePayloadColumnsInner.builder().key("date").label(ViewFormat.pick(lang, "Nap", "Day")).numeric(false).build());
        List<Map<LocalDate, Double>> data = new ArrayList<>();
        List<AtlasEvidenceRef> evidence = new ArrayList<>();
        List<AtlasUncertainty> uncertainties = new ArrayList<>();
        List<String> digests = new ArrayList<>();
        for (MetricInfo info : infos) {
            columns.add(AtlasDataTablePayloadColumnsInner.builder().key(info.key().name()).label(info.label(lang))
                .unit(info.unit().isBlank() ? null : info.unit()).numeric(true).build());
            Map<LocalDate, Double> series = kit.read(owner, info, period.from(), period.to());
            data.add(series);
            ViewToolkit.Stat stat = kit.stat(series, period);
            evidence.add(kit.evidence(info, period, lang));
            uncertainties.add(kit.uncertainty(stat));
            digests.add(info.label(lang) + ": " + stat.n() + "/" + stat.days() + ViewFormat.pick(lang, " napon van adat", " days have data")
                + (stat.mean() == null ? "" : ", " + ViewFormat.pick(lang, "átlag ", "average ") + ViewFormat.text(info, stat.mean(), lang)));
        }
        List<AtlasDataTablePayloadRowsInner> rows = new ArrayList<>();
        for (LocalDate d = period.from(); !d.isAfter(period.to()); d = d.plusDays(1)) {
            Map<String, String> cells = new LinkedHashMap<>();
            cells.put("date", d.toString());
            for (int i = 0; i < infos.size(); i++) {
                Double v = data.get(i).get(d);
                cells.put(infos.get(i).key().name(), v == null || !Double.isFinite(v) ? ViewFormat.DASH : ViewFormat.text(infos.get(i), v, lang));
            }
            rows.add(AtlasDataTablePayloadRowsInner.builder().cells(cells).build());
        }
        String digest = period.from() + ".." + period.to() + ": " + String.join("; ", digests)
            + (refused.isEmpty() ? "" : ". " + String.join(" ", refused));
        AtlasDataTablePayload payload = AtlasDataTablePayload.builder().columns(columns).rows(rows).build();
        return AtlasBlockResult.of(AtlasBlocks.of(StandardBlockPayloads.DATA_TABLE, null, SeriesResolver.clip(digest, 1100), payload,
            evidence, kit.rules().worst(uncertainties)), evidence, digest);
    }
}
