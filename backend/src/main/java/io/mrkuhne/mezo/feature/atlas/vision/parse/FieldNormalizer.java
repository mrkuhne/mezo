package io.mrkuhne.mezo.feature.atlas.vision.parse;

import io.mrkuhne.mezo.feature.atlas.vision.model.ProposalField;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.util.Optional;
import java.util.OptionalDouble;

/**
 * Normalisation and confidence of one field, in code. The confidence starts from the extraction path (parsed table 0.9,
 * model-read 0.6, a draft service's own score) and is lowered for an out-of-range value, an inferred unit and an
 * ambiguous date; a model-read value gains 0.15 only when it literally occurs in the quote it was read from. A field the
 * owner corrected has the owner as its confidence source. {@code needsReview} when confidence is at most 0.6.
 */
public final class FieldNormalizer {

    public static final double REVIEW_AT_OR_BELOW = 0.6;

    private FieldNormalizer() {
    }

    public static ProposalField normalize(ProposalField in, LocalDate today) {
        Optional<MetricCatalog.Metric> metric = MetricCatalog.byKey(in.key());
        OptionalDouble number = ImportNumbers.parse(in.originalValue());
        String problem = null;
        Double normalized = null;
        String normalizedUnit = in.normalizedUnit();
        boolean inferred = false;
        boolean outOfPlausibleRange = false;
        if (PATH_DRAFT.equals(in.path())) {
            // a draft service's value is already in its own units; show it as it is
            normalized = number.isPresent() ? number.getAsDouble() : in.normalizedValue();
            normalizedUnit = in.originalUnit();
        } else if (number.isEmpty()) {
            problem = "unreadable_value";
        } else if (metric.isPresent()) {
            MetricCatalog.Metric m = metric.get();
            String written = in.originalUnit() == null ? "" : in.originalUnit().strip();
            Optional<UnitTable.Unit> from = written.isEmpty() ? Optional.of(UnitTable.canonical(m.unit())) : UnitTable.find(written);
            inferred = written.isEmpty();
            if (from.isEmpty()) {
                problem = "unknown_unit";
            } else if (from.get().dimension() != m.dimension()) {
                problem = "unit_mismatch";
            } else {
                normalized = UnitTable.convert(number.getAsDouble(), from.get(), UnitTable.canonical(m.unit()), 2).orElse(null);
                normalizedUnit = m.unit();
                if (normalized == null || normalized < m.hardMin() || normalized > m.hardMax()
                    || (m.key().equals(MetricCatalog.WEIGHT) && normalized <= 0)) {
                    problem = "out_of_range";
                } else if (normalized < m.plausibleMin() || normalized > m.plausibleMax()) {
                    outOfPlausibleRange = true;
                }
            }
        } else {
            normalized = number.getAsDouble();
            normalizedUnit = in.originalUnit();
        }
        if (problem == null && in.measuredOn() != null && in.measuredOn().isAfter(today)) {
            problem = "future_date";
        }
        if (problem == null && in.measuredOn() == null && in.writable()) {
            problem = "undated";
        }
        double confidence = in.baseConfidence();
        if (ProposalField.PATH_MODEL.equals(in.path()) && in.verified()) {
            confidence += 0.15;
        }
        if (outOfPlausibleRange) {
            confidence -= 0.3;
        }
        if (inferred && metric.isPresent() && !PATH_DRAFT.equals(in.path())) {
            confidence -= 0.15;
        }
        if (in.dateAmbiguous()) {
            confidence -= 0.25;
        }
        String source = in.path();
        if (in.edited()) {
            confidence = 1.0;
            source = ProposalField.OWNER;
        }
        confidence = BigDecimal.valueOf(Math.max(0.0, Math.min(1.0, confidence))).setScale(2, RoundingMode.HALF_UP).doubleValue();
        boolean needsReview = confidence <= REVIEW_AT_OR_BELOW || problem != null;
        return new ProposalField(in.id(), in.key(), in.label(), in.row(), in.originalValue(), in.originalUnit(),
            normalized, normalizedUnit, in.measuredOn(), in.dateAmbiguous(), inferred, in.verified(), in.path(),
            in.baseConfidence(), confidence, source, needsReview, in.duplicateOfId(), in.duplicateOfLabel(),
            in.include(), in.edited(), in.writable(), problem);
    }

    private static final String PATH_DRAFT = ProposalField.PATH_DRAFT;
}
