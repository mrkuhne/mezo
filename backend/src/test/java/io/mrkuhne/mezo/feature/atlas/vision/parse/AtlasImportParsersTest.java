package io.mrkuhne.mezo.feature.atlas.vision.parse;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.atlas.vision.model.ProposalField;
import java.time.LocalDate;
import java.util.List;
import org.junit.jupiter.api.Test;

/** Numbers, dates, the unit table, the table parser and the field normaliser: pure code, no Spring. */
class AtlasImportParsersTest {

    private static final LocalDate TODAY = LocalDate.of(2026, 12, 13);

    // ---- numbers ----

    @Test
    void testParse_shouldReadDecimalCommaAndThousandsSeparators() {
        assertThat(ImportNumbers.parse("82,4").getAsDouble()).isEqualTo(82.4);
        assertThat(ImportNumbers.parse("82.4").getAsDouble()).isEqualTo(82.4);
        assertThat(ImportNumbers.parse("1 234,5").getAsDouble()).isEqualTo(1234.5);
        assertThat(ImportNumbers.parse("1.234,5").getAsDouble()).isEqualTo(1234.5);
        assertThat(ImportNumbers.parse("1,234.5").getAsDouble()).isEqualTo(1234.5);
        assertThat(ImportNumbers.parse("12,345").getAsDouble()).isEqualTo(12345.0);
        assertThat(ImportNumbers.parse("0,500").getAsDouble()).isEqualTo(0.5);
        assertThat(ImportNumbers.parse("1.234.567").getAsDouble()).isEqualTo(1234567.0);
        assertThat(ImportNumbers.parse("-3,5").getAsDouble()).isEqualTo(-3.5);
    }

    @Test
    void testParse_shouldBeEmpty_whenNotANumber() {
        assertThat(ImportNumbers.parse("abc")).isEmpty();
        assertThat(ImportNumbers.parse("")).isEmpty();
        assertThat(ImportNumbers.parse("1,2,3")).isEmpty();
        assertThat(ImportNumbers.parse(null)).isEmpty();
    }

    @Test
    void testSplit_shouldSeparateTheUnitFromTheNumber() {
        assertThat(ImportNumbers.split("82,4 kg").orElseThrow().unit()).isEqualTo("kg");
        assertThat(ImportNumbers.split("1 234,5kcal").orElseThrow().numberText()).isEqualTo("1 234,5");
        assertThat(ImportNumbers.split("68 %").orElseThrow().unit()).isEqualTo("%");
        assertThat(ImportNumbers.split("12.5").orElseThrow().unit()).isEmpty();
        assertThat(ImportNumbers.split("n/a")).isEmpty();
    }

    // ---- dates ----

    @Test
    void testParse_shouldReadTheSupportedDateFormats() {
        assertThat(date("2026-12-01")).isEqualTo(LocalDate.of(2026, 12, 1));
        assertThat(date("2026.12.01.")).isEqualTo(LocalDate.of(2026, 12, 1));
        assertThat(date("2026. 12. 1.")).isEqualTo(LocalDate.of(2026, 12, 1));
        assertThat(date("13/12/2026")).isEqualTo(LocalDate.of(2026, 12, 13));
        assertThat(date("12/13/2026")).isEqualTo(LocalDate.of(2026, 12, 13));
        assertThat(date("01.12.2026")).isEqualTo(LocalDate.of(2026, 12, 1));
        assertThat(date("2026. december 3.")).isEqualTo(LocalDate.of(2026, 12, 3));
        assertThat(date("3 December 2026")).isEqualTo(LocalDate.of(2026, 12, 3));
        assertThat(date("Dec 3, 2026")).isEqualTo(LocalDate.of(2026, 12, 3));
        assertThat(date("2026. márc. 7.")).isEqualTo(LocalDate.of(2026, 3, 7));
        assertThat(date("7. okt 2026")).isEqualTo(LocalDate.of(2026, 10, 7));
    }

    @Test
    void testParse_shouldFlagAnAmbiguousSlashDate_andReadItDayFirst() {
        ImportDates.Parsed p = ImportDates.parse("03/04/2026").orElseThrow();
        assertThat(p.date()).isEqualTo(LocalDate.of(2026, 4, 3));
        assertThat(p.ambiguous()).isTrue();
        assertThat(ImportDates.parse("05/05/2026").orElseThrow().ambiguous()).isFalse();
        assertThat(ImportDates.parse("13/04/2026").orElseThrow().ambiguous()).isFalse();
    }

    @Test
    void testParse_shouldBeEmpty_whenTheDateDoesNotExist() {
        assertThat(ImportDates.parse("2026-02-30")).isEmpty();
        assertThat(ImportDates.parse("not a date")).isEmpty();
        assertThat(ImportDates.parse("")).isEmpty();
    }

    private static LocalDate date(String text) {
        return ImportDates.parse(text).orElseThrow().date();
    }

    // ---- units ----

    @Test
    void testConvert_shouldConvertEveryPairOfADimension_andRound() {
        var kg = UnitTable.canonical("kg");
        assertThat(conv(180.0, "lb", kg)).isEqualTo(81.65);
        assertThat(conv(12.0, "st", kg)).isEqualTo(76.2);
        assertThat(conv(2500.0, "g", kg)).isEqualTo(2.5);
        assertThat(conv(16.0, "oz", kg)).isEqualTo(0.45);
        var cm = UnitTable.canonical("cm");
        assertThat(conv(30.0, "in", cm)).isEqualTo(76.2);
        assertThat(conv(1.8, "m", cm)).isEqualTo(180.0);
        var kcal = UnitTable.canonical("kcal");
        assertThat(conv(4184.0, "kJ", kcal)).isEqualTo(1000.0);
        var ml = UnitTable.canonical("ml");
        assertThat(conv(1.5, "l", ml)).isEqualTo(1500.0);
        assertThat(conv(10.0, "fl oz", ml)).isEqualTo(295.74);
        var hours = UnitTable.canonical("hours");
        assertThat(conv(90.0, "minutes", hours)).isEqualTo(1.5);
        assertThat(conv(7.5, "óra", hours)).isEqualTo(7.5);
        assertThat(conv(61.0, "bpm", UnitTable.canonical("bpm"))).isEqualTo(61.0);
        assertThat(conv(12000.0, "steps", UnitTable.canonical("steps"))).isEqualTo(12000.0);
        assertThat(conv(18.5, "%", UnitTable.canonical("%"))).isEqualTo(18.5);
    }

    @Test
    void testConvert_shouldRefuse_whenTheDimensionsDiffer_orTheUnitIsUnknown() {
        assertThat(UnitTable.convert(1, UnitTable.canonical("kg"), UnitTable.canonical("cm"), 2)).isEmpty();
        assertThat(UnitTable.find("furlong")).isEmpty();
        assertThat(UnitTable.find("KG")).isPresent();
        assertThat(UnitTable.find("lbs.")).isPresent();
    }

    private static double conv(double v, String from, UnitTable.Unit target) {
        return UnitTable.convert(v, UnitTable.find(from).orElseThrow(), target, 2).orElseThrow();
    }

    // ---- the table parser ----

    @Test
    void testParse_shouldReadAHungarianSemicolonTable_withUnitInTheHeaderAndDecimalComma() {
        String csv = "Dátum;Súly (kg);Pulzus\n2026.12.01.;82,4;58\n2026.12.02.;82,1;\n2026.12.03.;n/a;57\n";
        TableParser.Result r = TableParser.parse(csv);
        List<TableParser.RawCell> weights = r.cells().stream().filter(c -> c.label().equals("Súly")).toList();
        assertThat(weights).hasSize(2);
        assertThat(weights.get(0).valueText()).isEqualTo("82,4");
        assertThat(weights.get(0).unit()).isEqualTo("kg");
        assertThat(weights.get(0).unitFromHeader()).isTrue();
        assertThat(weights.get(0).date().date()).isEqualTo(LocalDate.of(2026, 12, 1));
        assertThat(r.cells().stream().filter(c -> c.label().equals("Pulzus"))).hasSize(2); // the empty and n/a cells are skipped
    }

    @Test
    void testParse_shouldReadAnEnglishCommaTable_withUnitInTheCell() {
        String csv = "Date,Weight\n\"2026-12-01\",\"181.5 lb\"\n2026-12-02,\"1,002.5 lb\"\n";
        TableParser.Result r = TableParser.parse(csv);
        assertThat(r.cells()).hasSize(2);
        assertThat(r.cells().get(0).unit()).isEqualTo("lb");
        assertThat(r.cells().get(0).unitFromHeader()).isFalse();
        assertThat(ImportNumbers.parse(r.cells().get(1).valueText()).getAsDouble()).isEqualTo(1002.5);
    }

    @Test
    void testParse_shouldReadATabTable_asAnXlsxExportLooks_andLeaveAMergedDateCellUndated() {
        String tsv = "Date\tWeight (kg)\n2026-12-01\t80.2\n\t80.0\n2026-12-03\t79.8\n";
        TableParser.Result r = TableParser.parse(tsv);
        assertThat(r.cells()).hasSize(3);
        assertThat(r.cells().get(1).date()).isNull();
    }

    @Test
    void testParse_shouldKeepAnUnreadableValueAsAMarkedCell_andSkipFreeText() {
        String csv = "Date;Weight (kg);Note\n2026-12-01;1,2,3;felt great\n";
        TableParser.Result r = TableParser.parse(csv);
        assertThat(r.cells()).hasSize(1);
        assertThat(r.cells().get(0).readable()).isFalse();
    }

    @Test
    void testParse_shouldReadAHeaderlessTwoColumnTable() {
        TableParser.Result r = TableParser.parse("2026-12-01;82,4 kg\n2026-12-02;82,0 kg\n");
        assertThat(r.cells()).hasSize(2);
        assertThat(r.cells().get(0).label()).isEqualTo("value");
    }

    @Test
    void testParse_shouldReadALabListLineByLine_withTheReportDate() {
        String text = "Laboratory report\nDate: 2026-12-01\nGlucose 5.4 mmol/L (3.9-5.6)\nTotal cholesterol 4,8 mmol/L\nLDL 3.1 mmol/L\n";
        TableParser.Result r = TableParser.parse(text);
        assertThat(r.cells()).extracting(TableParser.RawCell::label).contains("Glucose", "Total cholesterol", "LDL");
        assertThat(r.cells().get(0).unit()).isEqualTo("mmol/L");
        assertThat(r.documentDate().date()).isEqualTo(LocalDate.of(2026, 12, 1));
        assertThat(r.cells().get(0).date().date()).isEqualTo(LocalDate.of(2026, 12, 1));
    }

    @Test
    void testParse_shouldReturnNothing_forTextWithoutValues() {
        assertThat(TableParser.parse("Hello there,\nthis is a letter.").cells()).isEmpty();
        assertThat(TableParser.parse("").cells()).isEmpty();
    }

    // ---- normalisation and confidence ----

    private static ProposalField raw(String key, String value, String unit, LocalDate on, String path, double base, boolean verified) {
        return new ProposalField("f1", key, key, 1, value, unit, null, null, on, false, false, verified, path, base, base, path,
            false, null, null, true, false, MetricCatalog.byKey(key).map(MetricCatalog.Metric::writable).orElse(false), null);
    }

    @Test
    void testNormalize_shouldConvertPoundsToKilograms_andKeepTheOriginal() {
        ProposalField f = FieldNormalizer.normalize(raw("weight", "181,5", "lb", LocalDate.of(2026, 12, 1), "parsed_table", 0.9, true), TODAY);
        assertThat(f.normalizedValue()).isEqualTo(82.33);
        assertThat(f.normalizedUnit()).isEqualTo("kg");
        assertThat(f.originalValue()).isEqualTo("181,5");
        assertThat(f.originalUnit()).isEqualTo("lb");
        assertThat(f.confidence()).isEqualTo(0.9);
        assertThat(f.needsReview()).isFalse();
        assertThat(f.problem()).isNull();
    }

    @Test
    void testNormalize_shouldMarkAnUnknownUnitAMismatchAFutureAndAnUndatedRow() {
        LocalDate d = LocalDate.of(2026, 12, 1);
        assertThat(FieldNormalizer.normalize(raw("weight", "80", "furlong", d, "parsed_table", 0.9, true), TODAY).problem())
            .isEqualTo("unknown_unit");
        assertThat(FieldNormalizer.normalize(raw("weight", "80", "cm", d, "parsed_table", 0.9, true), TODAY).problem())
            .isEqualTo("unit_mismatch");
        assertThat(FieldNormalizer.normalize(raw("weight", "80", "kg", TODAY.plusDays(1), "parsed_table", 0.9, true), TODAY).problem())
            .isEqualTo("future_date");
        assertThat(FieldNormalizer.normalize(raw("weight", "80", "kg", null, "parsed_table", 0.9, true), TODAY).problem())
            .isEqualTo("undated");
        assertThat(FieldNormalizer.normalize(raw("weight", "eighty", "kg", d, "parsed_table", 0.9, true), TODAY).problem())
            .isEqualTo("unreadable_value");
        assertThat(FieldNormalizer.normalize(raw("weight", "-4", "kg", d, "parsed_table", 0.9, true), TODAY).problem())
            .isEqualTo("out_of_range");
    }

    @Test
    void testNormalize_shouldLowerTheConfidence_forRangeInferredUnitAndAmbiguousDate() {
        LocalDate d = LocalDate.of(2026, 12, 1);
        ProposalField outOfRange = FieldNormalizer.normalize(raw("weight", "25", "kg", d, "parsed_table", 0.9, true), TODAY);
        assertThat(outOfRange.confidence()).isEqualTo(0.6);
        assertThat(outOfRange.needsReview()).isTrue();
        ProposalField inferred = FieldNormalizer.normalize(raw("weight", "80", "", d, "parsed_table", 0.9, true), TODAY);
        assertThat(inferred.unitInferred()).isTrue();
        assertThat(inferred.confidence()).isEqualTo(0.75);
        ProposalField base = raw("weight", "80", "kg", d, "parsed_table", 0.9, true);
        ProposalField ambiguous = FieldNormalizer.normalize(new ProposalField(base.id(), base.key(), base.label(), 1, "80", "kg",
            null, null, d, true, false, true, "parsed_table", 0.9, 0.9, "parsed_table", false, null, null, true, false, true, null), TODAY);
        assertThat(ambiguous.confidence()).isEqualTo(0.65);
    }

    @Test
    void testNormalize_shouldGiveAModelReadValueSixtyPercent_unlessItsQuoteHoldsTheValue() {
        LocalDate d = LocalDate.of(2026, 12, 1);
        ProposalField unverified = FieldNormalizer.normalize(raw("weight", "81.5", "kg", d, "model_read", 0.6, false), TODAY);
        assertThat(unverified.confidence()).isEqualTo(0.6);
        assertThat(unverified.needsReview()).isTrue();
        ProposalField verified = FieldNormalizer.normalize(raw("weight", "81.5", "kg", d, "model_read", 0.6, true), TODAY);
        assertThat(verified.confidence()).isEqualTo(0.75);
        assertThat(verified.needsReview()).isFalse();
    }

    @Test
    void testNormalize_shouldMakeTheOwnerTheConfidenceSource_whenEdited() {
        ProposalField base = raw("weight", "81.5", "kg", LocalDate.of(2026, 12, 1), "model_read", 0.6, false);
        ProposalField edited = FieldNormalizer.normalize(base.withEdit("81.7", "kg", base.measuredOn()), TODAY);
        assertThat(edited.edited()).isTrue();
        assertThat(edited.confidenceSource()).isEqualTo("owner");
        assertThat(edited.confidence()).isEqualTo(1.0);
        assertThat(edited.needsReview()).isFalse();
    }

    @Test
    void testNormalize_shouldKeepAnUnknownMetricPreviewOnly_withItsOwnUnit() {
        ProposalField f = FieldNormalizer.normalize(raw("other:glucose", "5,4", "mmol/L", LocalDate.of(2026, 12, 1), "parsed_table", 0.9, true), TODAY);
        assertThat(f.writable()).isFalse();
        assertThat(f.normalizedValue()).isEqualTo(5.4);
        assertThat(f.normalizedUnit()).isEqualTo("mmol/L");
        assertThat(f.problem()).isNull();
        assertThat(f.writableNow()).isFalse();
    }
}
