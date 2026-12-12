package io.mrkuhne.mezo.feature.atlas.vision.model;

import java.time.LocalDate;

/**
 * One read value as it is stored in the proposal's {@code fields} column. The original text and unit are always kept;
 * everything else is recomputed by {@code FieldNormalizer} whenever the owner corrects a field.
 */
public record ProposalField(
    String id,
    String key,
    String label,
    Integer row,
    String originalValue,
    String originalUnit,
    Double normalizedValue,
    String normalizedUnit,
    LocalDate measuredOn,
    boolean dateAmbiguous,
    boolean unitInferred,
    boolean verified,
    String path,
    double baseConfidence,
    double confidence,
    String confidenceSource,
    boolean needsReview,
    String duplicateOfId,
    String duplicateOfLabel,
    boolean include,
    boolean edited,
    boolean writable,
    String problem
) {

    public static final String PATH_TABLE = "parsed_table";
    public static final String PATH_MODEL = "model_read";
    public static final String PATH_DRAFT = "draft_service";
    public static final String OWNER = "owner";

    /** Confirm may write this field right now. */
    public boolean writableNow() {
        return include && writable && problem == null && measuredOn != null && normalizedValue != null;
    }

    public ProposalField withInclude(boolean value) {
        return new ProposalField(id, key, label, row, originalValue, originalUnit, normalizedValue, normalizedUnit,
            measuredOn, dateAmbiguous, unitInferred, verified, path, baseConfidence, confidence, confidenceSource,
            needsReview, duplicateOfId, duplicateOfLabel, value, edited, writable, problem);
    }

    public ProposalField withDuplicate(String refId, String refLabel) {
        return new ProposalField(id, key, label, row, originalValue, originalUnit, normalizedValue, normalizedUnit,
            measuredOn, dateAmbiguous, unitInferred, verified, path, baseConfidence, confidence, confidenceSource,
            needsReview, refId, refLabel, include, edited, writable, problem);
    }

    public ProposalField withEdit(String value, String unit, LocalDate date) {
        return new ProposalField(id, key, label, row, value, unit, normalizedValue, normalizedUnit,
            date, false, false, verified, path, baseConfidence, confidence, confidenceSource,
            needsReview, duplicateOfId, duplicateOfLabel, include, true, writable, problem);
    }
}
