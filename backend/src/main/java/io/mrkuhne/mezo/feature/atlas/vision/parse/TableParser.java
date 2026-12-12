package io.mrkuhne.mezo.feature.atlas.vision.parse;

import java.text.Normalizer;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Tolerant, deterministic reader of tabular text (CSV, TSV, the tab-separated text of an XLSX, the text layer of a PDF).
 * It finds the delimiter, the header, the date column and the value columns, reads units from the header or the cell,
 * and falls back to line-by-line "label value unit" reading for documents that are lists rather than tables. It never
 * uses a model and never interprets a sentence: a cell is a label, a number, a unit and a date, or it is skipped.
 */
public final class TableParser {

    /** One value found in the text, before normalisation. {@code row} counts data rows / lines from 1. */
    public record RawCell(int row, String label, String valueText, String unit, boolean unitFromHeader,
                          String dateText, ImportDates.Parsed date, boolean readable) {
    }

    /** What was found; {@code documentDate} is a date mentioned outside the rows (a report header), if any. */
    public record Result(List<RawCell> cells, ImportDates.Parsed documentDate) {
    }

    private static final Pattern DATE_HEADER = Pattern.compile(
        "(?i)^(date|datum|nap|day|idopont|time|when|measured|measured on|mikor)$");
    private static final Pattern NAME_HEADER = Pattern.compile(
        "(?i)^(name|test|analyte|parameter|vizsgalat|megnevezes|mero|meres|metric|label|item)$");
    private static final Pattern RESULT_HEADER = Pattern.compile("(?i)^(value|result|eredmeny|ertek|amount|mennyiseg)$");
    private static final Pattern UNIT_HEADER = Pattern.compile("(?i)^(unit|units|mertekegyseg|egyseg)$");
    private static final Pattern HEADER_UNIT = Pattern.compile("^(.*?)\\s*[(\\[]\\s*([^)\\]]+?)\\s*[)\\]]\\s*$");
    private static final Pattern PLACEHOLDER = Pattern.compile("(?i)^(|-|--|—|–|n/?a|none|null|nan|nincs|\\?)$");
    private static final Pattern LINE = Pattern.compile(
        "^\\s*(\\p{L}[\\p{L}\\p{N} ().%/-]*?)\\s*[:=]?\\s+([-+]?\\d[\\d.,]*)\\s*([\\p{L}%µ/][\\p{L}\\p{N}%µ/^.*-]*(?: ?oz)?)?(?:\\s.*)?$");
    private static final Pattern DATE_LINE = Pattern.compile("(?i)^\\s*(date|datum|dátum|collected|measured|vizsgálat ideje|mintavétel)\\b[^\\n]*$");

    private TableParser() {
    }

    public static Result parse(String text) {
        if (text == null || text.isBlank()) {
            return new Result(List.of(), null);
        }
        List<String> lines = text.replace("﻿", "").replace("\r", "").lines()
            .filter(l -> !l.isBlank()).toList();
        ImportDates.Parsed documentDate = documentDate(lines);
        Character delimiter = delimiter(lines);
        if (delimiter != null) {
            List<List<String>> rows = lines.stream().map(l -> split(l, delimiter)).toList();
            List<RawCell> cells = tableCells(rows, documentDate);
            if (!cells.isEmpty()) {
                return new Result(cells, documentDate);
            }
        }
        return new Result(lineCells(lines), documentDate);
    }

    private static ImportDates.Parsed documentDate(List<String> lines) {
        for (String line : lines) {
            if (DATE_LINE.matcher(line).matches()) {
                Optional<ImportDates.Parsed> d = ImportDates.parse(line);
                if (d.isPresent()) {
                    return d.get();
                }
            }
        }
        return null;
    }

    private static Character delimiter(List<String> lines) {
        List<String> head = lines.subList(0, Math.min(10, lines.size()));
        char[] candidates = {'\t', ';', '|', ','};
        for (char c : candidates) {
            int withIt = 0;
            int first = -1;
            int consistent = 0;
            for (String l : head) {
                int n = count(l, c);
                if (n > 0) {
                    withIt++;
                    if (first < 0) {
                        first = n;
                    }
                    if (n == first) {
                        consistent++;
                    }
                }
            }
            double share = withIt / (double) head.size();
            if (share >= 0.6 && (c != ',' || consistent >= withIt * 0.8)) {
                return c;
            }
        }
        return null;
    }

    private static int count(String s, char c) {
        boolean quoted = false;
        int n = 0;
        for (int i = 0; i < s.length(); i++) {
            char ch = s.charAt(i);
            if (ch == '"') {
                quoted = !quoted;
            } else if (ch == c && !quoted) {
                n++;
            }
        }
        return n;
    }

    static List<String> split(String line, char delimiter) {
        List<String> out = new ArrayList<>();
        StringBuilder cur = new StringBuilder();
        boolean quoted = false;
        for (int i = 0; i < line.length(); i++) {
            char ch = line.charAt(i);
            if (ch == '"') {
                if (quoted && i + 1 < line.length() && line.charAt(i + 1) == '"') {
                    cur.append('"');
                    i++;
                } else {
                    quoted = !quoted;
                }
            } else if (ch == delimiter && !quoted) {
                out.add(cur.toString().strip());
                cur.setLength(0);
            } else {
                cur.append(ch);
            }
        }
        out.add(cur.toString().strip());
        return out;
    }

    private static String fold(String s) {
        String f = Normalizer.normalize(s == null ? "" : s, Normalizer.Form.NFD).replaceAll("\\p{M}+", "");
        return f.toLowerCase(Locale.ROOT).strip();
    }

    private static boolean isData(String cell) {
        return ImportDates.parse(cell).isPresent() || ImportNumbers.split(cell).isPresent();
    }

    private static List<RawCell> tableCells(List<List<String>> rows, ImportDates.Parsed documentDate) {
        int headerIdx = -1;
        for (int i = 0; i < Math.min(5, rows.size()); i++) {
            List<String> r = rows.get(i);
            long data = r.stream().filter(c -> !PLACEHOLDER.matcher(c).matches() && isData(c)).count();
            long text = r.stream().filter(c -> !c.isBlank() && !isData(c)).count();
            if (data == 0 && text >= 2) {
                headerIdx = i;
                break;
            }
            if (data > 0) {
                break;
            }
        }
        List<String> header = headerIdx >= 0 ? rows.get(headerIdx) : null;
        List<List<String>> data = rows.subList(headerIdx + 1, rows.size());
        if (data.isEmpty()) {
            return List.of();
        }
        int width = data.stream().mapToInt(List::size).max().orElse(0);
        if (header != null) {
            width = Math.max(width, header.size());
        }
        int dateCol = -1;
        int nameCol = -1;
        int resultCol = -1;
        int unitCol = -1;
        if (header != null) {
            for (int c = 0; c < header.size(); c++) {
                String h = fold(header.get(c));
                if (dateCol < 0 && DATE_HEADER.matcher(h).matches()) {
                    dateCol = c;
                } else if (nameCol < 0 && NAME_HEADER.matcher(h).matches()) {
                    nameCol = c;
                } else if (resultCol < 0 && RESULT_HEADER.matcher(h).matches()) {
                    resultCol = c;
                } else if (unitCol < 0 && UNIT_HEADER.matcher(h).matches()) {
                    unitCol = c;
                }
            }
        }
        if (dateCol < 0) {
            dateCol = guessDateColumn(data, width);
        }
        List<RawCell> cells = new ArrayList<>();
        boolean listShape = nameCol >= 0 && resultCol >= 0;
        for (int r = 0; r < data.size(); r++) {
            List<String> row = data.get(r);
            int rowNo = r + 1;
            String dateText = dateCol >= 0 && dateCol < row.size() ? row.get(dateCol) : "";
            Optional<ImportDates.Parsed> date = ImportDates.parse(dateText);
            if (listShape) {
                String label = cell(row, nameCol);
                String value = cell(row, resultCol);
                if (label.isBlank() || PLACEHOLDER.matcher(value).matches()) {
                    continue;
                }
                String unit = unitCol >= 0 ? cell(row, unitCol) : "";
                Optional<ImportNumbers.ValueUnit> vu = ImportNumbers.split(value);
                if (vu.isPresent() && !vu.get().unit().isBlank() && unit.isBlank()) {
                    unit = vu.get().unit();
                    value = vu.get().numberText();
                }
                cells.add(rawCell(rowNo, label, value, unit, unitCol >= 0, dateText, date, documentDate));
                continue;
            }
            for (int c = 0; c < row.size(); c++) {
                if (c == dateCol) {
                    continue;
                }
                String value = row.get(c);
                if (PLACEHOLDER.matcher(value).matches()) {
                    continue;
                }
                String label = header != null && c < header.size() && !header.get(c).isBlank() ? header.get(c) : "value";
                String headerUnit = "";
                Matcher hu = HEADER_UNIT.matcher(label);
                if (hu.matches()) {
                    label = hu.group(1).isBlank() ? label : hu.group(1);
                    headerUnit = hu.group(2);
                } else {
                    // "Weight kg": a trailing known unit word in the header
                    int sp = label.lastIndexOf(' ');
                    if (sp > 0 && UnitTable.find(label.substring(sp + 1)).isPresent()) {
                        headerUnit = label.substring(sp + 1);
                        label = label.substring(0, sp);
                    }
                }
                Optional<ImportNumbers.ValueUnit> vu = ImportNumbers.split(value);
                if (vu.isEmpty()) {
                    if (header == null || value.chars().noneMatch(Character::isDigit)) {
                        continue;
                    }
                    cells.add(new RawCell(rowNo, label.strip(), value, headerUnit, !headerUnit.isBlank(),
                        dateText, date.orElse(null), false));
                    continue;
                }
                String unit = vu.get().unit();
                boolean fromHeader = false;
                if (unit.isBlank() && !headerUnit.isBlank()) {
                    unit = headerUnit;
                    fromHeader = true;
                }
                cells.add(new RawCell(rowNo, label.strip(), vu.get().numberText(), unit, fromHeader,
                    dateText, date.orElse(documentDate), ImportNumbers.parse(vu.get().numberText()).isPresent()));
            }
        }
        return cells;
    }

    private static RawCell rawCell(int row, String label, String value, String unit, boolean unitFromHeader,
                                   String dateText, Optional<ImportDates.Parsed> date, ImportDates.Parsed documentDate) {
        boolean readable = ImportNumbers.parse(value).isPresent();
        return new RawCell(row, label.strip(), value, unit, unitFromHeader, dateText, date.orElse(documentDate), readable);
    }

    private static String cell(List<String> row, int idx) {
        return idx >= 0 && idx < row.size() ? row.get(idx) : "";
    }

    private static int guessDateColumn(List<List<String>> data, int width) {
        for (int c = 0; c < width; c++) {
            int dated = 0;
            int filled = 0;
            for (List<String> row : data) {
                String v = cell(row, c);
                if (!v.isBlank()) {
                    filled++;
                    if (ImportDates.parse(v).isPresent()) {
                        dated++;
                    }
                }
            }
            if (filled > 0 && dated >= filled * 0.6) {
                return c;
            }
        }
        return -1;
    }

    private static List<RawCell> lineCells(List<String> lines) {
        List<RawCell> cells = new ArrayList<>();
        ImportDates.Parsed documentDate = documentDate(lines);
        int row = 0;
        for (String line : lines) {
            if (DATE_LINE.matcher(line).matches()) {
                continue;
            }
            Matcher m = LINE.matcher(line);
            if (!m.matches()) {
                continue;
            }
            row++;
            String unit = m.group(3) == null ? "" : m.group(3);
            cells.add(new RawCell(row, m.group(1).strip(), m.group(2), unit, false, "", documentDate,
                ImportNumbers.parse(m.group(2)).isPresent()));
        }
        return cells;
    }
}
