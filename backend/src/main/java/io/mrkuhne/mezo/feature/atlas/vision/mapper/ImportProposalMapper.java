package io.mrkuhne.mezo.feature.atlas.vision.mapper;

import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasImportDuplicate;
import io.mrkuhne.mezo.api.dto.AtlasImportField;
import io.mrkuhne.mezo.api.dto.AtlasImportProposal;
import io.mrkuhne.mezo.api.dto.AtlasImportSource;
import io.mrkuhne.mezo.api.dto.AtlasImportWarning;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceBag;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.core.stats.UncertaintyRules;
import io.mrkuhne.mezo.feature.atlas.vision.entity.ImportProposalEntity;
import io.mrkuhne.mezo.feature.atlas.vision.model.ProposalCodec;
import io.mrkuhne.mezo.feature.atlas.vision.model.ProposalDuplicate;
import io.mrkuhne.mezo.feature.atlas.vision.model.ProposalField;
import io.mrkuhne.mezo.feature.atlas.vision.model.ProposalSource;
import io.mrkuhne.mezo.feature.atlas.vision.model.ProposalWarning;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/** Entity to the wire type. {@code importable} and the uncertainty are computed here, from the stored fields. */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_IMPORT_SWITCH, havingValue = "true")
public class ImportProposalMapper {

    public static final String DRAFT = "draft";

    private final ProposalCodec codec;
    private final UncertaintyRules uncertaintyRules;

    public AtlasImportProposal toDto(ImportProposalEntity e, Instant now) {
        List<ProposalField> fields = codec.readList(e.getFields(), ProposalField.class);
        ProposalSource source = codec.read(e.getSource(), ProposalSource.class);
        EvidenceBag evidence = new EvidenceBag();
        evidence.add(EvidenceRefs.importRef(e.getId(), source.fileName()));
        List<AtlasImportField> dtoFields = new ArrayList<>();
        for (ProposalField f : fields) {
            dtoFields.add(toDto(f, evidence));
        }
        List<AtlasImportDuplicate> duplicates = codec.readList(e.getDuplicates(), ProposalDuplicate.class).stream()
            .map(d -> AtlasImportDuplicate.builder().kind(d.kind()).fieldId(d.fieldId()).evidenceId(d.evidenceId())
                .message(d.message()).build()).toList();
        List<AtlasImportWarning> warnings = codec.readList(e.getWarnings(), ProposalWarning.class).stream()
            .map(w -> AtlasImportWarning.builder().code(w.code()).message(w.message()).screen(w.screen()).build()).toList();
        boolean expired = !now.isBefore(e.getExpiresAt());
        boolean importable = DRAFT.equals(e.getStatus()) && !expired && fields.stream().anyMatch(ProposalField::writableNow);
        return AtlasImportProposal.builder()
            .id(e.getId()).schemaVersion(1).kind(e.getKind()).status(e.getStatus())
            .source(AtlasImportSource.builder().fileName(source.fileName()).mimeType(source.mimeType())
                .sizeBytes(source.sizeBytes()).sha256(source.sha256()).uploadedAt(utc(source.uploadedAt())).build())
            .target(e.getTarget())
            .fields(dtoFields).duplicates(new ArrayList<>(duplicates)).warnings(new ArrayList<>(warnings))
            .uncertainty(uncertainty(fields))
            .importable(importable).expiresAt(utc(e.getExpiresAt()))
            .evidenceRefs(new ArrayList<>(evidence.all()))
            .build();
    }

    private io.mrkuhne.mezo.api.dto.AtlasUncertainty uncertainty(List<ProposalField> fields) {
        long dated = fields.stream().filter(f -> f.problem() == null).count();
        double coverage = fields.isEmpty() ? 0.0 : dated / (double) fields.size();
        List<String> reasons = new ArrayList<>();
        if (fields.stream().anyMatch(f -> ProposalField.PATH_MODEL.equals(f.path()))) {
            reasons.add("model_text");
        }
        if (fields.stream().anyMatch(ProposalField::needsReview)) {
            reasons.add("noisy_signal");
        }
        return uncertaintyRules.of(fields.size(), coverage, reasons.toArray(String[]::new));
    }

    private AtlasImportField toDto(ProposalField f, EvidenceBag evidence) {
        AtlasEvidenceRef duplicate = null;
        if (f.duplicateOfId() != null) {
            duplicate = EvidenceRefs.measurement("weight", UUID.fromString(f.duplicateOfId()),
                f.duplicateOfLabel() == null ? "weight" : f.duplicateOfLabel());
            evidence.add(duplicate);
        }
        return AtlasImportField.builder()
            .id(f.id()).key(f.key()).label(f.label()).row(f.row()).originalValue(f.originalValue())
            .originalUnit(blankToNull(f.originalUnit())).normalizedValue(f.normalizedValue())
            .normalizedUnit(blankToNull(f.normalizedUnit())).measuredOn(f.measuredOn())
            .confidence(f.confidence()).confidenceSource(f.confidenceSource()).needsReview(f.needsReview())
            .duplicateOf(duplicate).include(f.include()).edited(f.edited()).writable(f.writable()).problem(f.problem())
            .build();
    }

    private static String blankToNull(String s) {
        return s == null || s.isBlank() ? null : s;
    }

    private static OffsetDateTime utc(Instant instant) {
        return OffsetDateTime.ofInstant(instant, ZoneOffset.UTC);
    }
}
