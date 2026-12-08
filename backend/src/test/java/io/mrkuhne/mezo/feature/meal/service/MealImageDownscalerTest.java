package io.mrkuhne.mezo.feature.meal.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import javax.imageio.ImageIO;
import org.junit.jupiter.api.Test;

class MealImageDownscalerTest {

    private static byte[] jpeg(int w, int h) throws Exception {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        ImageIO.write(new BufferedImage(w, h, BufferedImage.TYPE_INT_RGB), "jpeg", out);
        return out.toByteArray();
    }

    @Test
    void downscale_capsLongSide() throws Exception {
        BufferedImage out = ImageIO.read(new ByteArrayInputStream(MealImageDownscaler.downscale(jpeg(3000, 2000), 1024)));

        assertThat(out.getWidth()).isEqualTo(1024);
        assertThat(out.getHeight()).isEqualTo(683);
    }

    @Test
    void downscale_leavesSmallImageUnchanged() throws Exception {
        byte[] small = jpeg(800, 600);

        assertThat(MealImageDownscaler.downscale(small, 1024)).isEqualTo(small);
        assertThat(MealImageDownscaler.downscale(new byte[] {1, 2, 3}, 1024)).containsExactly(1, 2, 3);
    }
}
