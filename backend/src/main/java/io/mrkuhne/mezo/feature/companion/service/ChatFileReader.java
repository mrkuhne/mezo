package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.entity.ChatFileReadMode;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Locale;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.text.PDFTextStripper;
import org.apache.poi.ss.usermodel.DataFormatter;
import org.apache.poi.xwpf.extractor.XWPFWordExtractor;
import org.apache.poi.xwpf.usermodel.XWPFDocument;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/**
 * Decides once, at upload, how Boop reads a chat file and extracts what it needs (mezo-r36n9.314, spec §4):
 * a PDF of at most {@value #FILE_MODE_MAX_PAGES} pages goes to the model as the PDF itself (tables, scans); a longer
 * PDF with a real text layer goes as text; a longer scanned PDF goes as its first {@value #FILE_MODE_MAX_PAGES} pages;
 * Word / Excel / CSV / text always go as text, capped at {@value #TEXT_CAP} characters.
 */
@Component
public class ChatFileReader {

    public static final int FILE_MODE_MAX_PAGES = 30;
    public static final int TEXT_CAP = 120_000;
    /** A long PDF averaging fewer characters per page than this is treated as scanned. */
    static final int SCANNED_CHARS_PER_PAGE = 200;

    public enum Kind { PDF, DOCX, XLSX, CSV, TXT, MD }

    /** What Boop gets from a file. {@code modelBytes} is the PDF for FILE mode, null for TEXT mode. */
    public record ReadResult(ChatFileReadMode mode, Integer pages, String text, String unreadNote, byte[] modelBytes) {}

    /** The file cannot be read (corrupt, encrypted, empty) → 400 COMPANION_FILE_UNREADABLE. */
    public static SystemRuntimeErrorException unreadable() {
        return new SystemRuntimeErrorException(SystemMessage.error("COMPANION_FILE_UNREADABLE").build(), HttpStatus.BAD_REQUEST);
    }

    /** The kind from the MIME type, falling back to the name's extension (pickers often send octet-stream); null = unsupported. */
    public static Kind kindOf(String mimeType, String name) {
        String mime = mimeType == null ? "" : mimeType.toLowerCase(Locale.ROOT);
        String ext = name == null || !name.contains(".") ? "" : name.substring(name.lastIndexOf('.') + 1).toLowerCase(Locale.ROOT);
        if (mime.equals("application/pdf") || ext.equals("pdf")) return Kind.PDF;
        if (mime.equals("application/vnd.openxmlformats-officedocument.wordprocessingml.document") || ext.equals("docx")) return Kind.DOCX;
        if (mime.equals("application/vnd.openxmlformats-officedocument.spreadsheetml.sheet") || ext.equals("xlsx")) return Kind.XLSX;
        if (mime.equals("text/csv") || ext.equals("csv")) return Kind.CSV;
        if (mime.equals("text/markdown") || ext.equals("md")) return Kind.MD;
        if (mime.equals("text/plain") || ext.equals("txt")) return Kind.TXT;
        return null;
    }

    public static boolean isOffice(Kind kind) {
        return kind == Kind.DOCX || kind == Kind.XLSX;
    }

    public ReadResult read(byte[] bytes, Kind kind) {
        try {
            return switch (kind) {
                case PDF -> readPdf(bytes);
                case DOCX -> text(docx(bytes), null);
                case XLSX -> text(xlsx(bytes), null);
                case CSV, TXT, MD -> text(decode(bytes), null);
            };
        } catch (SystemRuntimeErrorException e) {
            throw e;
        } catch (IOException | RuntimeException e) {
            throw unreadable();
        }
    }

    private ReadResult readPdf(byte[] bytes) throws IOException {
        // a password-protected PDF fails to load; one with only permission flags (empty user password, common for
        // lab results) loads and is read with its restrictions removed
        try (PDDocument doc = Loader.loadPDF(bytes)) {
            boolean encrypted = doc.isEncrypted();
            if (encrypted) doc.setAllSecurityToBeRemoved(true);
            int pages = doc.getNumberOfPages();
            if (pages == 0) throw unreadable();
            if (pages <= FILE_MODE_MAX_PAGES) {
                return new ReadResult(ChatFileReadMode.FILE, pages, null, null, encrypted ? save(doc) : bytes);
            }
            if (hasText(doc, pages)) return textByPages(doc, pages);
            // scanned: the first FILE_MODE_MAX_PAGES pages as a PDF of their own
            try (PDDocument head = new PDDocument()) {
                for (int i = 0; i < FILE_MODE_MAX_PAGES; i++) head.importPage(doc.getPage(i));
                return new ReadResult(ChatFileReadMode.FILE, pages, null,
                        "Csak az első " + FILE_MODE_MAX_PAGES + " oldalt láttam; a " + (FILE_MODE_MAX_PAGES + 1)
                                + "–" + pages + ". oldalt nem olvastam el.", save(head));
            }
        }
    }

    private static byte[] save(PDDocument doc) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        doc.save(out);
        return out.toByteArray();
    }

    /** A sample of up to ten pages spread through the file decides text vs scanned (not a full extraction). */
    private static boolean hasText(PDDocument doc, int pages) throws IOException {
        PDFTextStripper stripper = new PDFTextStripper();
        int samples = Math.min(10, pages);
        long chars = 0;
        for (int s = 0; s < samples; s++) {
            int p = 1 + (int) ((long) s * pages / samples);
            stripper.setStartPage(p);
            stripper.setEndPage(p);
            chars += stripper.getText(doc).strip().length();
        }
        return chars >= (long) SCANNED_CHARS_PER_PAGE * samples;
    }

    /** UTF-8 unless a UTF-16 byte-order mark (or NUL-heavy bytes) says otherwise — Excel's "Unicode text" is UTF-16. */
    static String decode(byte[] bytes) {
        if (bytes.length >= 2 && (bytes[0] & 0xFF) == 0xFF && (bytes[1] & 0xFF) == 0xFE) {
            return new String(bytes, 2, bytes.length - 2, StandardCharsets.UTF_16LE);
        }
        if (bytes.length >= 2 && (bytes[0] & 0xFF) == 0xFE && (bytes[1] & 0xFF) == 0xFF) {
            return new String(bytes, 2, bytes.length - 2, StandardCharsets.UTF_16BE);
        }
        if (bytes.length >= 3 && (bytes[0] & 0xFF) == 0xEF && (bytes[1] & 0xFF) == 0xBB && (bytes[2] & 0xFF) == 0xBF) {
            return new String(bytes, 3, bytes.length - 3, StandardCharsets.UTF_8);
        }
        int sample = Math.min(bytes.length, 4096), evenNul = 0, oddNul = 0;
        for (int i = 0; i < sample; i++) if (bytes[i] == 0) { if (i % 2 == 0) evenNul++; else oddNul++; }
        if (sample < 16) return new String(bytes, StandardCharsets.UTF_8);
        if (oddNul > sample / 4) return new String(bytes, StandardCharsets.UTF_16LE);
        if (evenNul > sample / 4) return new String(bytes, StandardCharsets.UTF_16BE);
        return new String(bytes, StandardCharsets.UTF_8);
    }

    /** Postgres text rejects NUL; extracted text never carries it. */
    static String clean(String text) {
        return text == null ? null : text.replace("\u0000", "");
    }

    /** Page by page up to the cap, so the cut point can be named. */
    private ReadResult textByPages(PDDocument doc, int pages) throws IOException {
        PDFTextStripper stripper = new PDFTextStripper();
        StringBuilder sb = new StringBuilder();
        for (int p = 1; p <= pages; p++) {
            stripper.setStartPage(p);
            stripper.setEndPage(p);
            String page = "[" + p + ". oldal]\n" + clean(stripper.getText(doc)).strip() + "\n";
            if (sb.length() + page.length() > TEXT_CAP) {
                return new ReadResult(ChatFileReadMode.TEXT, pages, sb.toString(),
                        "A szöveget a " + (p - 1) + ". oldalig olvastam; a " + p + "–" + pages + ". oldal kimaradt.", null);
            }
            sb.append(page);
        }
        return new ReadResult(ChatFileReadMode.TEXT, pages, sb.toString(), null, null);
    }

    private static ReadResult text(String raw, Integer pages) {
        String text = clean(raw);
        if (text == null || text.isBlank()) throw unreadable();
        if (text.length() <= TEXT_CAP) return new ReadResult(ChatFileReadMode.TEXT, pages, text, null, null);
        return new ReadResult(ChatFileReadMode.TEXT, pages, text.substring(0, TEXT_CAP),
                "A szövegnek csak az első részét olvastam (kb. " + Math.round(100.0 * TEXT_CAP / text.length()) + "%-át).", null);
    }

    private static String docx(byte[] bytes) throws IOException {
        try (XWPFDocument doc = new XWPFDocument(new ByteArrayInputStream(bytes));
             XWPFWordExtractor extractor = new XWPFWordExtractor(doc)) {
            return extractor.getText();
        }
    }

    /**
     * One block per non-empty sheet, rows as tab-separated cached values (formulas show their stored result, never
     * recalculated). Streamed (SAX), and stops once past the text cap, so a big sheet never sits in memory whole.
     */
    private static String xlsx(byte[] bytes) throws IOException {
        try (org.apache.poi.openxml4j.opc.OPCPackage pkg = org.apache.poi.openxml4j.opc.OPCPackage.open(new ByteArrayInputStream(bytes))) {
            var reader = new org.apache.poi.xssf.eventusermodel.XSSFReader(pkg);
            var strings = new org.apache.poi.xssf.eventusermodel.ReadOnlySharedStringsTable(pkg);
            var styles = reader.getStylesTable();
            DataFormatter fmt = new DataFormatter(new Locale("hu", "HU"));
            StringBuilder sb = new StringBuilder();
            var sheets = (org.apache.poi.xssf.eventusermodel.XSSFReader.SheetIterator) reader.getSheetsData();
            while (sheets.hasNext() && sb.length() <= TEXT_CAP) {
                try (java.io.InputStream in = sheets.next()) {
                    StringBuilder rows = new StringBuilder();
                    var handler = new org.apache.poi.xssf.eventusermodel.XSSFSheetXMLHandler.SheetContentsHandler() {
                        final java.util.List<String> cells = new java.util.ArrayList<>();
                        @Override public void startRow(int rowNum) { cells.clear(); }
                        @Override public void endRow(int rowNum) {
                            String line = String.join("\t", cells).stripTrailing();
                            if (!line.isBlank() && sb.length() + rows.length() <= TEXT_CAP) rows.append(line).append('\n');
                        }
                        @Override public void cell(String ref, String value, org.apache.poi.xssf.usermodel.XSSFComment c) {
                            int col = ref == null ? cells.size() : new org.apache.poi.ss.util.CellReference(ref).getCol();
                            while (cells.size() < col) cells.add("");
                            cells.add(value == null ? "" : value);
                        }
                    };
                    var parser = org.apache.poi.util.XMLHelper.newXMLReader();
                    parser.setContentHandler(new org.apache.poi.xssf.eventusermodel.XSSFSheetXMLHandler(styles, null, strings, handler, fmt, false));
                    parser.parse(new org.xml.sax.InputSource(in));
                    if (!rows.isEmpty()) sb.append("[Munkalap: ").append(sheets.getSheetName()).append("]\n").append(rows);
                }
            }
            return sb.toString();
        } catch (org.apache.poi.openxml4j.exceptions.OpenXML4JException | org.xml.sax.SAXException
                 | javax.xml.parsers.ParserConfigurationException e) {
            throw unreadable();
        }
    }
}
