package io.mrkuhne.mezo.feature.atlas.vision.service;

import io.mrkuhne.mezo.feature.atlas.vision.config.VisionProperties;
import io.mrkuhne.mezo.feature.companion.service.ChatFileReader;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.io.IOException;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.HexFormat;
import java.util.Locale;
import java.util.Map;
import lombok.RequiredArgsConstructor;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.text.PDFTextStripper;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

/**
 * Step 1 of the import: size and type validation, the SHA-256, and the readable form of the file. Text files and the
 * text layer of a PDF become text (read deterministically); images and scanned PDFs stay bytes for the model. The
 * bytes live only for the duration of the request.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_IMPORT_SWITCH, havingValue = "true")
public class ImportIntake {

    /** Below this many characters a PDF text layer counts as empty (a scan). */
    static final int MIN_PDF_TEXT_CHARS = 40;

    private static final Map<String, String> BY_EXTENSION = Map.of(
        "jpg", "image/jpeg", "jpeg", "image/jpeg", "png", "image/png", "heic", "image/heic", "heif", "image/heif",
        "pdf", "application/pdf", "csv", "text/csv", "txt", "text/plain",
        "xlsx", "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet");

    private final VisionProperties properties;
    private final ChatFileReader fileReader;

    /** The file as the pipeline needs it. {@code text} is null when the model must read {@code bytes}. */
    public record Intake(byte[] bytes, String fileName, String mimeType, long sizeBytes, String sha256, String text,
                         boolean truncated) {
        public boolean modelRead() {
            return text == null;
        }

        public boolean image() {
            return mimeType.startsWith("image/");
        }
    }

    public Intake read(MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw error("ATLAS_IMPORT_FILE_EMPTY", HttpStatus.BAD_REQUEST);
        }
        String name = file.getOriginalFilename() == null ? "upload" : file.getOriginalFilename();
        String mime = effectiveMime(file.getContentType(), name);
        if (!properties.importConfig().allowedMimeTypes().contains(mime)) {
            throw error("ATLAS_IMPORT_TYPE_NOT_ALLOWED", HttpStatus.UNSUPPORTED_MEDIA_TYPE);
        }
        long limit = mime.startsWith("image/") ? properties.importConfig().maxImageBytes()
            : mime.equals("application/pdf") ? properties.importConfig().maxPdfBytes()
            : properties.importConfig().maxSheetBytes();
        if (file.getSize() > limit) {
            throw error("ATLAS_IMPORT_FILE_TOO_LARGE", HttpStatus.PAYLOAD_TOO_LARGE);
        }
        byte[] bytes;
        try {
            bytes = file.getBytes();
        } catch (IOException e) {
            throw error("ATLAS_IMPORT_FILE_EMPTY", HttpStatus.BAD_REQUEST);
        }
        String sha = sha256(bytes);
        String safeName = name.length() > 200 ? name.substring(0, 200) : name;
        if (mime.startsWith("image/")) {
            return new Intake(bytes, safeName, mime, bytes.length, sha, null, false);
        }
        if (mime.equals("application/pdf")) {
            String text = pdfText(bytes);
            return new Intake(bytes, safeName, mime, bytes.length, sha,
                text.strip().length() >= MIN_PDF_TEXT_CHARS ? text : null, text.length() >= ChatFileReader.TEXT_CAP);
        }
        ChatFileReader.Kind kind = ChatFileReader.kindOf(mime, name);
        if (kind == null) {
            throw error("ATLAS_IMPORT_TYPE_NOT_ALLOWED", HttpStatus.UNSUPPORTED_MEDIA_TYPE);
        }
        ChatFileReader.ReadResult read = fileReader.read(bytes, kind);
        String text = read.text() == null ? "" : read.text();
        return new Intake(bytes, safeName, mime, bytes.length, sha, text, read.unreadNote() != null);
    }

    static String effectiveMime(String declared, String fileName) {
        String mime = declared == null ? "" : declared.toLowerCase(Locale.ROOT).split(";")[0].strip();
        if (mime.isEmpty() || mime.equals("application/octet-stream")) {
            int dot = fileName.lastIndexOf('.');
            String ext = dot < 0 ? "" : fileName.substring(dot + 1).toLowerCase(Locale.ROOT);
            return BY_EXTENSION.getOrDefault(ext, mime);
        }
        return mime;
    }

    private static String pdfText(byte[] bytes) {
        try (PDDocument doc = Loader.loadPDF(bytes)) {
            if (doc.isEncrypted()) {
                doc.setAllSecurityToBeRemoved(true);
            }
            String text = new PDFTextStripper().getText(doc);
            text = text == null ? "" : text.replace("\u0000", "");
            return text.length() > ChatFileReader.TEXT_CAP ? text.substring(0, ChatFileReader.TEXT_CAP) : text;
        } catch (IOException | RuntimeException e) {
            throw ChatFileReader.unreadable();
        }
    }

    static String sha256(byte[] bytes) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes));
        } catch (NoSuchAlgorithmException e) {
            throw error("INTERNAL_ERROR", HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }

    private static SystemRuntimeErrorException error(String code, HttpStatus status) {
        return new SystemRuntimeErrorException(SystemMessage.error(code).build(), status);
    }
}
