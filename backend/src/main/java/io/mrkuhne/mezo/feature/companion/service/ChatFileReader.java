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
import org.apache.poi.ss.usermodel.Cell;
import org.apache.poi.ss.usermodel.DataFormatter;
import org.apache.poi.ss.usermodel.FormulaEvaluator;
import org.apache.poi.ss.usermodel.Row;
import org.apache.poi.ss.usermodel.Sheet;
import org.apache.poi.xssf.usermodel.XSSFWorkbook;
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

    public ReadResult read(byte[] bytes, Kind kind) {
        try {
            return switch (kind) {
                case PDF -> readPdf(bytes);
                case DOCX -> text(docx(bytes), null);
                case XLSX -> text(xlsx(bytes), null);
                case CSV, TXT, MD -> text(new String(bytes, StandardCharsets.UTF_8), null);
            };
        } catch (SystemRuntimeErrorException e) {
            throw e;
        } catch (IOException | RuntimeException e) {
            throw unreadable();
        }
    }

    private ReadResult readPdf(byte[] bytes) throws IOException {
        try (PDDocument doc = Loader.loadPDF(bytes)) {
            if (doc.isEncrypted()) throw unreadable();
            int pages = doc.getNumberOfPages();
            if (pages == 0) throw unreadable();
            if (pages <= FILE_MODE_MAX_PAGES) return new ReadResult(ChatFileReadMode.FILE, pages, null, null, bytes);
            PDFTextStripper stripper = new PDFTextStripper();
            String all = stripper.getText(doc);
            if (all.strip().length() >= (long) SCANNED_CHARS_PER_PAGE * pages) {
                return textByPages(doc, pages);
            }
            // scanned: the first FILE_MODE_MAX_PAGES pages as a PDF of their own
            try (PDDocument head = new PDDocument()) {
                for (int i = 0; i < FILE_MODE_MAX_PAGES; i++) head.importPage(doc.getPage(i));
                ByteArrayOutputStream out = new ByteArrayOutputStream();
                head.save(out);
                return new ReadResult(ChatFileReadMode.FILE, pages, null,
                        "Csak az első " + FILE_MODE_MAX_PAGES + " oldalt láttam; a " + (FILE_MODE_MAX_PAGES + 1)
                                + "–" + pages + ". oldalt nem olvastam el.", out.toByteArray());
            }
        }
    }

    /** Page by page up to the cap, so the cut point can be named. */
    private ReadResult textByPages(PDDocument doc, int pages) throws IOException {
        PDFTextStripper stripper = new PDFTextStripper();
        StringBuilder sb = new StringBuilder();
        for (int p = 1; p <= pages; p++) {
            stripper.setStartPage(p);
            stripper.setEndPage(p);
            String page = "[" + p + ". oldal]\n" + stripper.getText(doc).strip() + "\n";
            if (sb.length() + page.length() > TEXT_CAP) {
                return new ReadResult(ChatFileReadMode.TEXT, pages, sb.toString(),
                        "A szöveget a " + (p - 1) + ". oldalig olvastam; a " + p + "–" + pages + ". oldal kimaradt.", null);
            }
            sb.append(page);
        }
        return new ReadResult(ChatFileReadMode.TEXT, pages, sb.toString(), null, null);
    }

    private static ReadResult text(String text, Integer pages) {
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

    /** One block per non-empty sheet, rows as tab-separated cached values (formulas show their result). */
    private static String xlsx(byte[] bytes) throws IOException {
        try (XSSFWorkbook book = new XSSFWorkbook(new ByteArrayInputStream(bytes))) {
            DataFormatter fmt = new DataFormatter(new Locale("hu", "HU"));
            FormulaEvaluator eval = book.getCreationHelper().createFormulaEvaluator();
            StringBuilder sb = new StringBuilder();
            for (Sheet sheet : book) {
                StringBuilder rows = new StringBuilder();
                for (Row row : sheet) {
                    StringBuilder line = new StringBuilder();
                    for (int c = 0; c < row.getLastCellNum(); c++) {
                        Cell cell = row.getCell(c);
                        if (c > 0) line.append('\t');
                        if (cell != null) line.append(fmt.formatCellValue(cell, eval));
                    }
                    if (!line.toString().isBlank()) rows.append(line.toString().stripTrailing()).append('\n');
                }
                if (!rows.isEmpty()) sb.append("[Munkalap: ").append(sheet.getSheetName()).append("]\n").append(rows);
            }
            return sb.toString();
        }
    }
}
