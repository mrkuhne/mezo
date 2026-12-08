package io.mrkuhne.mezo.feature.meal.service;

import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import javax.imageio.ImageIO;

/**
 * Shrinks the photo before the recognition call (mezo-r36n9.303): fewer image tokens, faster answer. JPEG out.
 * An image this JVM cannot decode (HEIC has no reader) or one already small enough goes through untouched —
 * the model gets what the phone sent rather than nothing.
 */
public final class MealImageDownscaler {

    public static final int DEFAULT_MAX_LONG_SIDE = 1024;

    private MealImageDownscaler() {
    }

    public static byte[] downscale(byte[] image) {
        return downscale(image, DEFAULT_MAX_LONG_SIDE);
    }

    public static byte[] downscale(byte[] image, int maxLongSide) {
        try {
            BufferedImage src = ImageIO.read(new ByteArrayInputStream(image));
            if (src == null) {
                return image;
            }
            int longSide = Math.max(src.getWidth(), src.getHeight());
            if (longSide <= maxLongSide) {
                return image;
            }
            double scale = (double) maxLongSide / longSide;
            int w = Math.max(1, (int) Math.round(src.getWidth() * scale));
            int h = Math.max(1, (int) Math.round(src.getHeight() * scale));
            BufferedImage out = new BufferedImage(w, h, BufferedImage.TYPE_INT_RGB); // JPEG has no alpha
            var g = out.createGraphics();
            g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BILINEAR);
            g.drawImage(src, 0, 0, w, h, null);
            g.dispose();
            ByteArrayOutputStream bytes = new ByteArrayOutputStream();
            return ImageIO.write(out, "jpeg", bytes) ? bytes.toByteArray() : image;
        } catch (IOException | RuntimeException e) {
            return image;
        }
    }
}
