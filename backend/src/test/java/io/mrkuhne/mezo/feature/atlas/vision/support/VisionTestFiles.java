package io.mrkuhne.mezo.feature.atlas.vision.support;

import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import javax.imageio.ImageIO;

/**
 * Tiny synthetic test inputs. An "image" is a real 2x2 PNG or JPEG with the scripted model answer appended after the
 * image data: decoders ignore trailing bytes, the fake model reads the whole byte string as text (README §5).
 */
public final class VisionTestFiles {

    private VisionTestFiles() {
    }

    public static byte[] png(String trailingText) {
        return image("png", trailingText);
    }

    public static byte[] jpeg(String trailingText) {
        return image("jpg", trailingText);
    }

    private static byte[] image(String format, String trailingText) {
        try {
            BufferedImage img = new BufferedImage(2, 2, BufferedImage.TYPE_INT_RGB);
            img.setRGB(0, 0, 0x336699);
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            ImageIO.write(img, format, out);
            if (trailingText != null) {
                out.write(trailingText.getBytes(StandardCharsets.UTF_8));
            }
            return out.toByteArray();
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    public static byte[] resource(String name) {
        try {
            return Files.readAllBytes(Path.of("src/test/resources/atlas/vision/" + name));
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }
}
