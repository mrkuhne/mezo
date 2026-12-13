package io.mrkuhne.mezo.feature.atlas.vision.service;

import io.mrkuhne.mezo.api.dto.AtlasImportFieldPatch;
import io.mrkuhne.mezo.api.dto.AtlasImportOutcome;
import io.mrkuhne.mezo.api.dto.AtlasImportProposal;
import io.mrkuhne.mezo.api.dto.AtlasImportResult;
import io.mrkuhne.mezo.api.dto.LogWeightRequest;
import io.mrkuhne.mezo.api.dto.WeightLogResponse;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasLanguage;
import io.mrkuhne.mezo.feature.atlas.vision.config.VisionProperties;
import io.mrkuhne.mezo.feature.atlas.vision.entity.ImportProposalEntity;
import io.mrkuhne.mezo.feature.atlas.vision.mapper.ImportProposalMapper;
import io.mrkuhne.mezo.feature.atlas.vision.model.HistoryEntry;
import io.mrkuhne.mezo.feature.atlas.vision.model.ProposalCodec;
import io.mrkuhne.mezo.feature.atlas.vision.model.ProposalDuplicate;
import io.mrkuhne.mezo.feature.atlas.vision.model.ProposalField;
import io.mrkuhne.mezo.feature.atlas.vision.model.ProposalSource;
import io.mrkuhne.mezo.feature.atlas.vision.model.ProposalWarning;
import io.mrkuhne.mezo.feature.atlas.vision.model.WriteLedgerEntry;
import io.mrkuhne.mezo.feature.atlas.vision.parse.FieldNormalizer;
import io.mrkuhne.mezo.feature.atlas.vision.parse.MetricCatalog;
import io.mrkuhne.mezo.feature.atlas.vision.repository.ImportProposalRepository;
import io.mrkuhne.mezo.feature.atlas.vision.service.ImportExtractionService.Extraction;
import io.mrkuhne.mezo.feature.atlas.vision.service.ImportIntake.Intake;
import io.mrkuhne.mezo.feature.biometrics.weight.entity.WeightLogEntity;
import io.mrkuhne.mezo.feature.biometrics.weight.repository.WeightLogRepository;
import io.mrkuhne.mezo.feature.biometrics.weight.service.WeightLogService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.goal.engine.service.GoalEngineService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

/**
 * The life of an import proposal (mezo-r36n9.420, W6): create from an upload, correct, confirm (the only write, through
 * the weight domain's own service), undo, discard. The file bytes are dropped after the request; nothing is written to
 * the owner's data before {@link #confirm}.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_IMPORT_SWITCH, havingValue = "true")
public class ImportProposalService {

    public static final String DRAFT = "draft";
    public static final String CONFIRMED = "confirmed";
    public static final String UNDONE = "undone";
    public static final String DISCARDED = "discarded";
    public static final String FAILED = "failed";
    private static final List<String> STATUSES = List.of(DRAFT, CONFIRMED, UNDONE, DISCARDED, FAILED);

    private final ImportProposalRepository repository;
    private final ImportIntake intake;
    private final ImportExtractionService extraction;
    private final ImportProposalMapper mapper;
    private final ProposalCodec codec;
    private final VisionProperties properties;
    private final AtlasDataUseService dataUse;
    private final AtlasLanguage language;
    private final AtlasEventService events;
    private final OwnerToday ownerToday;
    private final WeightLogService weights;
    private final WeightLogRepository weightRepository;
    private final GoalEngineService goals;

    // ---- create ----

    public AtlasImportProposal create(UUID owner, MultipartFile file, String hint, String note) {
        requireDocuments(owner);
        String lang = language.of(owner);
        Instant now = ownerToday.now();
        Intake in = intake.read(file);
        String kind = extraction.classify(owner, in, hint, lang);
        Extraction x = extraction.extract(owner, kind, in, note == null ? null : note.strip(), lang,
            properties.importConfig().maxFields());

        LocalDate today = ownerToday.today();
        List<ProposalField> fields = new ArrayList<>();
        for (ProposalField f : x.fields()) {
            fields.add(FieldNormalizer.normalize(f, today));
        }
        List<ProposalWarning> warnings = new ArrayList<>(x.warnings());
        List<ProposalDuplicate> duplicates = new ArrayList<>();
        fields = flagDuplicates(owner, fields, duplicates, lang, false);
        if (repository.existsByCreatedByAndSourceSha256AndStatusAndDeletedFalse(owner, in.sha256(), CONFIRMED)) {
            duplicates.add(new ProposalDuplicate("same_source", null, null, Texts.pick(lang,
                "Ezt a fájlt már jóváhagytad egyszer, ezért alapból nem írok be belőle semmit.",
                "You already confirmed this file once, so nothing from it is written by default.")));
            fields = fields.stream().map(f -> f.withInclude(false)).toList();
        }
        if (fields.stream().anyMatch(ProposalField::dateAmbiguous)) {
            warnings.add(new ProposalWarning("ambiguous_date", Texts.pick(lang,
                "Néhány dátumnál nem egyértelmű, melyik a nap és melyik a hónap; napot-hónapot sorrendben olvastam. Nézd át őket.",
                "Some dates could be day-first or month-first; I read them day first. Please check them."), null));
        }
        if (fields.stream().anyMatch(f -> f.writable() && f.measuredOn() == null)) {
            warnings.add(new ProposalWarning("no_date_found", Texts.pick(lang,
                "Néhány sorhoz nem találtam dátumot. Add meg, mielőtt jóváhagyod.",
                "Some rows have no date. Set it before you confirm."), null));
        }

        ImportProposalEntity e = new ImportProposalEntity();
        e.setCreatedBy(owner);
        e.setKind(x.kind());
        e.setStatus(x.failed() ? FAILED : DRAFT);
        e.setSource(codec.write(new ProposalSource(in.fileName(), in.mimeType(), in.sizeBytes(), in.sha256(), now)));
        e.setSourceSha256(in.sha256());
        e.setFields(codec.write(fields));
        e.setDuplicates(codec.write(duplicates));
        e.setWarnings(codec.write(warnings));
        e.setTarget(fields.stream().anyMatch(ProposalField::writable) ? "weight_log" : "preview_only");
        e.setHistory(codec.write(List.of(new HistoryEntry(e.getStatus(), now))));
        e.setExpiresAt(now.plus(properties.importConfig().ttlDays(), ChronoUnit.DAYS));
        e.setUpdatedAt(now);
        return mapper.toDto(repository.save(e), now);
    }

    // ---- read ----

    @Transactional(readOnly = true)
    public AtlasImportProposal get(UUID owner, UUID id) {
        requireDocuments(owner);
        return mapper.toDto(owned(owner, id), ownerToday.now());
    }

    @Transactional(readOnly = true)
    public List<AtlasImportProposal> list(UUID owner, String status) {
        requireDocuments(owner);
        if (status != null && !STATUSES.contains(status)) {
            throw error("VALIDATION_INVALID_VALUE", HttpStatus.BAD_REQUEST);
        }
        Instant now = ownerToday.now();
        List<ImportProposalEntity> rows = status == null
            ? repository.findByCreatedByAndDeletedFalseOrderByCreatedAtDesc(owner)
            : repository.findByCreatedByAndStatusAndDeletedFalseOrderByCreatedAtDesc(owner, status);
        return rows.stream().map(r -> mapper.toDto(r, now)).toList();
    }

    // ---- correct ----

    @Transactional
    public AtlasImportProposal correct(UUID owner, UUID id, List<AtlasImportFieldPatch> patches) {
        requireDocuments(owner);
        ImportProposalEntity e = locked(owner, id);
        Instant now = ownerToday.now();
        requireEditable(e, now);
        String lang = language.of(owner);
        List<ProposalField> fields = new ArrayList<>(codec.readList(e.getFields(), ProposalField.class));
        LocalDate today = ownerToday.today();
        for (AtlasImportFieldPatch patch : patches) {
            int idx = indexOf(fields, patch.getId());
            ProposalField f = fields.get(idx);
            boolean changed = patch.getOriginalValue() != null || patch.getOriginalUnit() != null || patch.getMeasuredOn() != null;
            if (changed) {
                f = f.withEdit(patch.getOriginalValue() != null ? patch.getOriginalValue().strip() : f.originalValue(),
                    patch.getOriginalUnit() != null ? patch.getOriginalUnit().strip() : f.originalUnit(),
                    patch.getMeasuredOn() != null ? patch.getMeasuredOn() : f.measuredOn());
            }
            if (patch.getInclude() != null) {
                f = f.withInclude(patch.getInclude());
            }
            fields.set(idx, FieldNormalizer.normalize(f, today));
        }
        List<ProposalDuplicate> duplicates = new ArrayList<>(
            codec.readList(e.getDuplicates(), ProposalDuplicate.class).stream().filter(d -> "same_source".equals(d.kind())).toList());
        fields = flagDuplicates(owner, fields, duplicates, lang, true);
        e.setFields(codec.write(fields));
        e.setDuplicates(codec.write(duplicates));
        e.setUpdatedAt(now);
        return mapper.toDto(repository.save(e), now);
    }

    // ---- confirm ----

    @Transactional
    public AtlasImportResult confirm(UUID owner, UUID id) {
        requireDocuments(owner);
        ImportProposalEntity e = locked(owner, id);
        Instant now = ownerToday.now();
        List<ProposalField> fields = codec.readList(e.getFields(), ProposalField.class);
        if (CONFIRMED.equals(e.getStatus())) {
            return result(e, fields, ledger(e), "already_written", now);
        }
        if (!DRAFT.equals(e.getStatus())) {
            throw error("ATLAS_IMPORT_NOT_CONFIRMABLE", HttpStatus.CONFLICT);
        }
        if (!now.isBefore(e.getExpiresAt())) {
            throw error("ATLAS_IMPORT_EXPIRED", HttpStatus.CONFLICT);
        }
        String lang = language.of(owner);
        List<WriteLedgerEntry> ledger = new ArrayList<>();
        for (ProposalField f : fields) {
            if (!f.writableNow() || !MetricCatalog.WEIGHT.equals(f.key())) {
                continue;
            }
            BigDecimal kg = BigDecimal.valueOf(f.normalizedValue()).setScale(2, RoundingMode.HALF_UP);
            WeightLogResponse written = weights.log(owner, LogWeightRequest.builder().date(f.measuredOn()).weightKg(kg)
                .note(Texts.pick(lang, "Importált mérés", "Imported entry")).build());
            ledger.add(new WriteLedgerEntry(f.id(), written.getId(), f.measuredOn(), kg.doubleValue(), "written"));
        }
        if (ledger.isEmpty()) {
            throw error("ATLAS_IMPORT_NOTHING_TO_WRITE", HttpStatus.CONFLICT);
        }
        e.setResult(codec.write(ledger));
        setStatus(e, CONFIRMED, now);
        repository.save(e);
        events.record(owner, AtlasEventService.IMPORT_CONFIRMED, "import", e.getId(), now,
            Map.of("kind", e.getKind(), "written", ledger.size()), "import_confirmed:" + e.getId());
        return result(e, fields, ledger, "written", now);
    }

    // ---- undo ----

    @Transactional
    public AtlasImportResult undo(UUID owner, UUID id) {
        requireDocuments(owner);
        ImportProposalEntity e = locked(owner, id);
        Instant now = ownerToday.now();
        List<ProposalField> fields = codec.readList(e.getFields(), ProposalField.class);
        if (UNDONE.equals(e.getStatus())) {
            return result(e, fields, ledger(e), null, now);
        }
        if (!CONFIRMED.equals(e.getStatus())) {
            throw error("ATLAS_IMPORT_NOT_UNDOABLE", HttpStatus.CONFLICT);
        }
        List<WriteLedgerEntry> after = new ArrayList<>();
        boolean removedAny = false;
        for (WriteLedgerEntry entry : ledger(e)) {
            String outcome = undoOne(owner, entry);
            removedAny |= "removed".equals(outcome);
            after.add(new WriteLedgerEntry(entry.fieldId(), entry.recordId(), entry.date(), entry.value(), outcome));
        }
        if (removedAny) {
            goals.recomputeActiveGoal(owner); // the goal's trend moves back with the weigh-ins
        }
        e.setResult(codec.write(after));
        setStatus(e, UNDONE, now);
        repository.save(e);
        return result(e, fields, after, null, now);
    }

    /** Takes back one row only when it is still exactly what this import wrote; anything else is kept and reported. */
    private String undoOne(UUID owner, WriteLedgerEntry entry) {
        var live = weights.find(owner, entry.recordId());
        if (live.isEmpty()) {
            return "already_removed";
        }
        WeightLogEntity row = live.get();
        boolean unchanged = "manual".equals(row.getSource()) && row.getDate().equals(entry.date())
            && row.getWeightKg().compareTo(BigDecimal.valueOf(entry.value())) == 0;
        if (!unchanged) {
            return "kept_changed";
        }
        weights.delete(owner, entry.recordId());
        return "removed";
    }

    // ---- discard ----

    @Transactional
    public AtlasImportProposal discard(UUID owner, UUID id) {
        requireDocuments(owner);
        ImportProposalEntity e = locked(owner, id);
        if (!DRAFT.equals(e.getStatus()) && !FAILED.equals(e.getStatus())) {
            throw error("ATLAS_IMPORT_NOT_DISCARDABLE", HttpStatus.CONFLICT);
        }
        Instant now = ownerToday.now();
        setStatus(e, DISCARDED, now);
        return mapper.toDto(repository.save(e), now);
    }

    // ---- helpers ----

    /** The documents gate: with the owner's documents data use off, every import call is refused. */
    public void requireDocuments(UUID owner) {
        if (!dataUse.allowed(owner, "documents")) {
            throw error("ATLAS_IMPORT_DATA_USE_OFF", HttpStatus.FORBIDDEN);
        }
    }

    /** One proposal of this owner as the wire type (for the block resolver); empty for a foreign or missing row. */
    @Transactional(readOnly = true)
    public java.util.Optional<AtlasImportProposal> find(UUID owner, UUID id) {
        return repository.findByIdAndCreatedByAndDeletedFalse(id, owner).map(e -> mapper.toDto(e, ownerToday.now()));
    }

    private ImportProposalEntity owned(UUID owner, UUID id) {
        return repository.findByIdAndCreatedByAndDeletedFalse(id, owner)
            .orElseThrow(() -> error("ATLAS_IMPORT_NOT_FOUND", HttpStatus.NOT_FOUND));
    }

    private ImportProposalEntity locked(UUID owner, UUID id) {
        return repository.findWithLockByIdAndCreatedByAndDeletedFalse(id, owner)
            .orElseThrow(() -> error("ATLAS_IMPORT_NOT_FOUND", HttpStatus.NOT_FOUND));
    }

    private void requireEditable(ImportProposalEntity e, Instant now) {
        if (!DRAFT.equals(e.getStatus())) {
            throw error("ATLAS_IMPORT_NOT_EDITABLE", HttpStatus.CONFLICT);
        }
        if (!now.isBefore(e.getExpiresAt())) {
            throw error("ATLAS_IMPORT_EXPIRED", HttpStatus.CONFLICT);
        }
    }

    private void setStatus(ImportProposalEntity e, String status, Instant now) {
        List<HistoryEntry> history = new ArrayList<>(codec.readList(e.getHistory(), HistoryEntry.class));
        history.add(new HistoryEntry(status, now));
        e.setStatus(status);
        e.setHistory(codec.write(history));
        e.setUpdatedAt(now);
    }

    private List<WriteLedgerEntry> ledger(ImportProposalEntity e) {
        return e.getResult() == null ? List.of() : codec.readList(e.getResult(), WriteLedgerEntry.class);
    }

    private AtlasImportResult result(ImportProposalEntity e, List<ProposalField> fields, List<WriteLedgerEntry> ledger,
                                     String writtenOutcome, Instant now) {
        Map<String, WriteLedgerEntry> byField = new LinkedHashMap<>();
        ledger.forEach(l -> byField.put(l.fieldId(), l));
        List<AtlasImportOutcome> outcomes = new ArrayList<>();
        for (ProposalField f : fields) {
            WriteLedgerEntry l = byField.get(f.id());
            if (l != null) {
                outcomes.add(AtlasImportOutcome.builder().fieldId(f.id())
                    .outcome(writtenOutcome != null && "written".equals(l.outcome()) ? writtenOutcome : l.outcome())
                    .recordId(l.recordId()).build());
            } else {
                outcomes.add(AtlasImportOutcome.builder().fieldId(f.id()).outcome("skipped")
                    .message(f.problem() != null ? f.problem() : f.include() ? "preview_only" : "not_included").build());
            }
        }
        return AtlasImportResult.builder().proposal(mapper.toDto(e, now)).outcomes(outcomes).build();
    }

    private static int indexOf(List<ProposalField> fields, String id) {
        for (int i = 0; i < fields.size(); i++) {
            if (fields.get(i).id().equals(id)) {
                return i;
            }
        }
        throw error("ATLAS_IMPORT_FIELD_UNKNOWN", HttpStatus.BAD_REQUEST);
    }

    /**
     * Per weight field: a live weigh-in of the owner on the same day within the tolerance is a duplicate: it is linked
     * and, when it is newly found, excluded by default. {@code keepChoice} keeps a field that was already flagged as the
     * owner left it.
     */
    private List<ProposalField> flagDuplicates(UUID owner, List<ProposalField> fields, List<ProposalDuplicate> duplicates,
                                               String lang, boolean keepChoice) {
        List<LocalDate> days = fields.stream().filter(f -> MetricCatalog.WEIGHT.equals(f.key()) && f.measuredOn() != null)
            .map(ProposalField::measuredOn).toList();
        if (days.isEmpty()) {
            return fields;
        }
        LocalDate from = days.stream().min(LocalDate::compareTo).orElseThrow();
        LocalDate to = days.stream().max(LocalDate::compareTo).orElseThrow();
        List<WeightLogEntity> existing = weightRepository
            .findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateAscCreatedAtAsc(owner, from, to);
        double tolerance = properties.importConfig().duplicateToleranceKg();
        List<ProposalField> out = new ArrayList<>();
        for (ProposalField f : fields) {
            ProposalField next = f;
            if (MetricCatalog.WEIGHT.equals(f.key()) && f.measuredOn() != null && f.normalizedValue() != null && f.problem() == null) {
                WeightLogEntity match = existing.stream().filter(w -> w.getDate().equals(f.measuredOn())
                    && Math.abs(w.getWeightKg().doubleValue() - f.normalizedValue()) <= tolerance + 1e-9).findFirst().orElse(null);
                if (match != null) {
                    boolean already = f.duplicateOfId() != null;
                    next = f.withDuplicate(match.getId().toString(), "weight " + match.getDate());
                    if (!(keepChoice && already)) {
                        next = next.withInclude(false);
                    }
                    duplicates.add(new ProposalDuplicate("same_value", f.id(),
                        EvidenceRefs.measurement("weight", match.getId(), "weight").getId(), Texts.pick(lang,
                            "Erre a napra már van ilyen súlyod, ezért alapból kihagyom.",
                            "You already have this weight for that day, so it is skipped by default.")));
                } else if (f.duplicateOfId() != null) {
                    next = f.withDuplicate(null, null);
                }
            }
            out.add(next);
        }
        return out;
    }

    private static SystemRuntimeErrorException error(String code, HttpStatus status) {
        return new SystemRuntimeErrorException(SystemMessage.error(code).build(), status);
    }
}
