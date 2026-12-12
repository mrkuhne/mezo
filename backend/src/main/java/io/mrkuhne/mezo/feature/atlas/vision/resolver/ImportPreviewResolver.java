package io.mrkuhne.mezo.feature.atlas.vision.resolver;

import io.mrkuhne.mezo.api.dto.AtlasDataTablePayload;
import io.mrkuhne.mezo.api.dto.AtlasDataTablePayloadColumnsInner;
import io.mrkuhne.mezo.api.dto.AtlasDataTablePayloadRowsInner;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasImportField;
import io.mrkuhne.mezo.api.dto.AtlasImportProposal;
import io.mrkuhne.mezo.api.dto.AtlasSourceListPayload;
import io.mrkuhne.mezo.api.dto.AtlasSourceListPayloadSourcesInner;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResolver;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResult;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlocks;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasResolveContext;
import io.mrkuhne.mezo.feature.atlas.core.block.StandardBlockPayloads;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.atlas.vision.service.ImportProposalService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * Block request kinds {@code import_preview} (the fields of a proposal as a {@code data_table}) and
 * {@code import_preview_sources} (the {@code source_list} of where they come from). Read-only; nothing is written.
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_IMPORT_SWITCH, havingValue = "true")
public class ImportPreviewResolver implements AtlasBlockResolver {

    public static final String PREVIEW = "import_preview";
    public static final String SOURCES = "import_preview_sources";
    private static final int MAX_ROWS = 60;

    private final ImportProposalService proposals;
    private final AtlasDataUseService dataUse;

    @Override
    public Set<String> kinds() {
        return Set.of(PREVIEW, SOURCES);
    }

    @Override
    public AtlasBlockResult resolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        if (!dataUse.allowed(owner, "documents")) {
            return AtlasBlockResult.refused("documents data use is off");
        }
        Optional<UUID> id = request.uuid("id");
        Optional<AtlasImportProposal> proposal = id.flatMap(i -> proposals.find(owner, i));
        if (proposal.isEmpty()) {
            return AtlasBlockResult.refused("no such import proposal");
        }
        return PREVIEW.equals(request.kind()) ? table(proposal.get(), context.language()) : sources(proposal.get(), context.language());
    }

    private AtlasBlockResult table(AtlasImportProposal p, String lang) {
        boolean en = "en".equals(lang);
        List<AtlasDataTablePayloadColumnsInner> columns = List.of(
            col("label", en ? "Value" : "Érték", false), col("original", en ? "As read" : "Ahogy olvastam", false),
            col("normalized", en ? "Normalised" : "Átváltva", true), col("date", en ? "Date" : "Dátum", false),
            col("state", en ? "State" : "Állapot", false));
        List<AtlasDataTablePayloadRowsInner> rows = new ArrayList<>();
        StringBuilder fallback = new StringBuilder();
        for (AtlasImportField f : p.getFields()) {
            if (rows.size() >= MAX_ROWS) {
                break;
            }
            Map<String, String> cells = new LinkedHashMap<>();
            cells.put("label", cut(f.getLabel(), 80));
            cells.put("original", cut(f.getOriginalValue() + (f.getOriginalUnit() == null ? "" : " " + f.getOriginalUnit()), 80));
            cells.put("normalized", f.getNormalizedValue() == null ? "-"
                : cut(plain(f.getNormalizedValue()) + (f.getNormalizedUnit() == null ? "" : " " + f.getNormalizedUnit()), 80));
            cells.put("date", f.getMeasuredOn() == null ? "-" : f.getMeasuredOn().toString());
            cells.put("state", state(f, en));
            rows.add(AtlasDataTablePayloadRowsInner.builder().cells(cells).build());
            if (fallback.length() < 900) {
                fallback.append(f.getLabel()).append(' ').append(cells.get("original")).append("; ");
            }
        }
        String text = rows.isEmpty() ? (en ? "Nothing was read from the file." : "A fájlból nem olvastam ki semmit.") : fallback.toString();
        AtlasDataTablePayload payload = AtlasDataTablePayload.builder().columns(new ArrayList<>(columns)).rows(rows).build();
        var block = AtlasBlocks.of(StandardBlockPayloads.DATA_TABLE, en ? "Import preview" : "Import előnézet", text, payload,
            p.getEvidenceRefs(), p.getUncertainty());
        return AtlasBlockResult.of(block, p.getEvidenceRefs(), "import " + p.getId() + " fields=" + rows.size());
    }

    private AtlasBlockResult sources(AtlasImportProposal p, String lang) {
        boolean en = "en".equals(lang);
        List<AtlasSourceListPayloadSourcesInner> sources = new ArrayList<>();
        for (AtlasEvidenceRef ref : p.getEvidenceRefs()) {
            sources.add(AtlasSourceListPayloadSourcesInner.builder().evidenceId(ref.getId()).label(ref.getLabel())
                .detail("import".equals(ref.getKind()) ? p.getSource().getMimeType() : null).build());
        }
        var block = AtlasBlocks.of(StandardBlockPayloads.SOURCE_LIST, en ? "Sources" : "Források",
            en ? "The values come from the uploaded file." : "Az értékek a feltöltött fájlból származnak.",
            AtlasSourceListPayload.builder().sources(sources).build(), p.getEvidenceRefs(), null);
        return AtlasBlockResult.of(block, p.getEvidenceRefs(), "import " + p.getId() + " sources=" + sources.size());
    }

    private static String state(AtlasImportField f, boolean en) {
        if (f.getProblem() != null) {
            return f.getProblem();
        }
        if (!Boolean.TRUE.equals(f.getWritable())) {
            return en ? "preview only" : "csak előnézet";
        }
        if (f.getDuplicateOf() != null) {
            return en ? "already logged" : "már rögzítve";
        }
        return Boolean.TRUE.equals(f.getNeedsReview()) ? (en ? "check" : "nézd át") : "ok";
    }

    private static AtlasDataTablePayloadColumnsInner col(String key, String label, boolean numeric) {
        return AtlasDataTablePayloadColumnsInner.builder().key(key).label(label).numeric(numeric).build();
    }

    private static String plain(double v) {
        return new java.math.BigDecimal(Double.toString(v)).stripTrailingZeros().toPlainString();
    }

    private static String cut(String s, int max) {
        return s == null ? "" : s.length() <= max ? s : s.substring(0, max);
    }
}
