package io.mrkuhne.mezo.feature.companion.service;

import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import javax.imageio.ImageIO;
import org.springframework.mock.web.MockMultipartFile;

/** A tiny PNG for chat photo / file ITs. */
final class BoopChatPhotosITSupport {
    private BoopChatPhotosITSupport() {}

    static byte[] png() throws Exception {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        ImageIO.write(new BufferedImage(16, 12, BufferedImage.TYPE_INT_RGB), "png", out);
        return out.toByteArray();
    }

    static MockMultipartFile multipartPng() throws Exception {
        return new MockMultipartFile("photo", "photo.png", "image/png", png());
    }
}
